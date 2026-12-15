#version 330 compatibility

// =====================================================================
// composite.fsh
// AUTHOR: Outline pass Claude-written (29 Oct 2026). Steep-angle fix,
//         smoothstep band and desaturation written by me (Nov 2026).
//         13 Dec 2026, Claude-written (Sprint 4 demo): distance fade
//         for outlines, distance fog, outline mask for FXAA, cloud and
//         name-tag flags, debug view. Fix (same day): name-tag flag only
//         on see-through pixels, so players keep their outlines; clouds
//         skip the distance fade when CLOUD_OUTLINES is on.
//         Smog (same day, Claude-written): grey sky day and night, fog in
//         the same colour, and a smog layer that swallows tall things.
//         Later the same day: clouds removed for good (cloud flags and
//         options gone); name tags also detected by their font texture;
//         smog layer runs on its own (not inside the fog) and its start
//         is measured from the bottom of the world, so no negative values.
//         Then: lines get thinner with distance (OUTLINE_THIN_START,
//         OUTLINE_MIN_THICKNESS); the strength fade is now optional.
//         15 Dec 2026, Claude-written: glass and water get their own layer
//         (colortex3, filled by gbuffers_water). Scene behind the glass
//         uses depthtex1, the glass uses depthtex0, then the glass is laid
//         on top. Fixes lines, fog and smog sky disappearing behind glass.
//         Outline and fog maths moved into functions, otherwise unchanged.
//         v2 (same day): fog maths moved to lib/kafka_fog.glsl; glass is now
//         fogged per pane in gbuffers_water instead of here.
// WHAT:   Depth-based outlines -> fog -> desaturation.
// REF:    LearnOpenGL "Depth testing" (linearising depth).
// =====================================================================

// ---- Options (Iris shows these in the shader options menu) ----------
#define OUTLINES                // Draw block outlines
#define OUTLINE_THICKNESS 3.0   // Line thickness up close, in pixels [1.0 1.5 2.0 2.5 3.0 4.0]
#define OUTLINE_THIN_START 16.0 // Distance in blocks where lines start getting thinner [4.0 8.0 12.0 16.0 24.0 32.0 48.0 64.0]
#define OUTLINE_MIN_THICKNESS 1.0 // Thinnest a line can get, in pixels [0.5 1.0 1.5 2.0]
#define OUTLINE_THRESHOLD 0.05  // Edge sensitivity: smaller = more lines [0.02 0.05 0.10 0.20]
#define OUTLINE_STRENGTH 0.65   // How dark the lines are [0.25 0.5 0.65 0.75 1.0]
//#define OUTLINE_FADE          // Also fade lines out with distance (off: they only get thinner)
#define OUTLINE_FADE_START 24.0 // Distance in blocks where lines start to fade [8.0 16.0 24.0 32.0 48.0 64.0]
#define OUTLINE_FADE_END 96.0   // Distance in blocks where lines are gone [48.0 64.0 96.0 128.0 192.0 256.0]

#define FOG                     // Distance fog
#define FOG_DENSITY 4.0         // How thick the fog gets towards the render distance [1.0 2.0 4.0 8.0 16.0]
#define FOG_EDGE                // Hide the edge of the loaded world
#define FOG_EDGE_START 0.5      // Where the edge fog starts, as a share of the render distance [0.3 0.4 0.5 0.6 0.7 0.8]
#define FOG_EDGE_MARGIN 16.0    // Blocks before the render distance where the edge fog is solid [0.0 8.0 16.0 24.0 32.0 48.0 64.0]

#define SMOG                    // Grey smog sky day and night; fog takes the same colour
#define SMOG_DAY 0.65           // Smog brightness by day [0.4 0.5 0.6 0.65 0.7 0.8]
#define SMOG_NIGHT 0.06         // Smog brightness at night [0.0 0.03 0.06 0.1 0.15]
#define SMOG_SHOW_THROUGH 0.1   // How much of the sun, moon and stars shows through [0.0 0.05 0.1 0.2 0.3]
#define SMOG_LAYER              // Tall things fade into the smog
#define SMOG_LAYER_START 128.0  // Where the layer starts, in blocks above the bottom of the world (Y -64) [0.0 4.0 8.0 12.0 16.0 20.0 24.0 28.0 32.0 36.0 40.0 44.0 48.0 52.0 56.0 60.0 64.0 68.0 72.0 76.0 80.0 84.0 88.0 92.0 96.0 100.0 104.0 108.0 112.0 116.0 120.0 124.0 128.0 132.0 136.0 140.0 144.0 148.0 152.0 156.0 160.0 164.0 168.0 172.0 176.0 180.0 184.0 188.0 192.0 196.0 200.0 204.0 208.0 212.0 216.0 220.0 224.0 228.0 232.0 236.0 240.0 244.0 248.0 252.0 256.0 260.0 264.0 268.0 272.0 276.0 280.0 284.0 288.0 292.0 296.0 300.0 304.0 308.0 312.0 316.0 320.0]
#define SMOG_LAYER_THICKNESS 128.0 // Blocks from the start of the layer to full thickness [8.0 16.0 24.0 32.0 48.0 64.0 96.0 128.0 192.0 256.0]
#define SMOG_LAYER_MAX 1.0      // How thick the layer gets at most [0.25 0.5 0.6 0.7 0.8 0.9 1.0]

#define GREYSCALE               // Desaturation
#define SATURATION 0.6          // Saturation Scaling [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 ]

//#define DEBUG_MASKS           // Red = where FXAA may smooth, green = name tags, yellow = smog layer

uniform sampler2D colortex0;   // the image drawn so far, without glass and water (those are in colortex3)
uniform sampler2D colortex2;   // flags: g = name tag (written in gbuffers_entities_translucent)
uniform sampler2D colortex3;   // [Claude, 15 Dec] glass and water, from gbuffers_water: colour already multiplied by alpha, a = how much they cover
uniform sampler2D depthtex0;   // depth of everything, translucents included (so: the nearest glass)
uniform sampler2D depthtex1;   // [Claude, 15 Dec] depth without translucents (so: what's behind the glass)
uniform sampler2D depthtex2;   // [Claude, 15 Dec] like depthtex1 but also without the held item
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float sunAngle;        // 0..1 through the day; sun is up for 0..0.5
uniform float rainStrength;    // 0 dry, 1 full rain
uniform float viewWidth;
uniform float viewHeight;
uniform float far;             // render distance in blocks
uniform vec3 fogColor;         // Minecraft's own fog colour (biome, time, underwater)

in vec2 texcoord;

/* RENDERTARGETS: 0,1 */
layout(location = 0) out vec4 color;        // -> colortex0, the image
layout(location = 1) out vec4 outlineMask;  // -> colortex1, read by FXAA in final

// [Claude, 15 Dec] colortex3 starts every frame empty: black, no coverage.
// That is already the default for colortex3; written out so it's visible.
// (Clear colours may only be declared in composite or deferred programs.)
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
/*
const int colortex3Format = RGBA8;
*/

// [Claude, 15 Dec] Fog and smog maths, shared with gbuffers_water.
#include "/lib/kafka_fog.glsl"

// Raw depth (0..1, non-linear) -> distance from the camera in blocks.
// Undoes the projection with its inverse matrix instead of the
// near/far formula, so it doesn't depend on which "far" value is right.
// [Claude, 15 Dec] Now takes the raw depth, so the same maths works for
// any of the depth textures.
float linearDepthFrom(vec2 uv, float depth) {
	vec4 ndc  = vec4(uv, depth, 1.0) * 2.0 - 1.0; // 0..1 -> -1..1
	vec4 view = gbufferProjectionInverse * ndc;
	return -view.z / view.w;  // view space looks down -z, so flip sign
}

// [Claude, 15 Dec] Same as before, but you pick which depth texture to read.
float linearDepth(sampler2D depthTex, vec2 uv) {
	return linearDepthFrom(uv, texture(depthTex, uv).r);
}

// [Claude, 13 Dec] Pixel -> position in the world (blocks), for the smog layer.
vec3 worldPosition(vec2 uv, float depth) {
	vec4 ndc  = vec4(uv, depth, 1.0) * 2.0 - 1.0;
	vec4 view = gbufferProjectionInverse * ndc;
	vec3 viewPos = view.xyz / view.w;
	return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
}

// [Claude, 15 Dec] The outline steps from before, unchanged, moved into a
// function so they can run on two depth textures: once for the scene and once
// for the glass. Returns the line strength 0..1 (before name-tag handling).
float outlineEdge(sampler2D depthTex, vec2 uv, float centre) {
	// [Claude, 13 Dec] Thickness shrinks with distance: full thickness up to
	// THIN_START, then thickness x (THIN_START / distance), never below
	// MIN_THICKNESS. Every pixel works this out from its own distance, so a
	// line that runs away from you tapers smoothly rather than jumping.
	float thickness = OUTLINE_THICKNESS * clamp(OUTLINE_THIN_START / max(centre, 0.001), 0.0, 1.0);
	thickness = max(thickness, OUTLINE_MIN_THICKNESS);
	vec2 px = thickness / vec2(viewWidth, viewHeight);

	// Neighbours up, down, left, right.
	float n0 = linearDepth(depthTex, uv + vec2( px.x, 0.0));
	float n1 = linearDepth(depthTex, uv + vec2(-px.x, 0.0));
	float n2 = linearDepth(depthTex, uv + vec2(0.0,  px.y));
	float n3 = linearDepth(depthTex, uv + vec2(0.0, -px.y));

	// 1. Turn each depth into 1/depth ("r" for reciprocal)
	float rc = 1.0 / centre;
	float r0 = 1.0 / n3;
	float r1 = 1.0 / n2;
	float r2 = 1.0 / n0;
	float r3 = 1.0 / n1;

	// 2. pair + pair - 2 x centre, divided by rc to keep it relative
	float bendX = (r0 + r1 - 2.0 * rc) / rc;
	float bendY = (r2 + r3 - 2.0 * rc) / rc;

	// 3. Near side of an edge = strongly negative
	float bend = min(bendX, bendY);
	float edge = smoothstep(OUTLINE_THRESHOLD * 0.5, OUTLINE_THRESHOLD * 1.5, -bend);

	// [Claude, 13 Dec] 4. Fade lines out with distance, so far-away and thin
	//    things are not buried under lines. 1 up close, 0 past FADE_END.
	float fade = 1.0;
	#ifdef OUTLINE_FADE
	fade = 1.0 - smoothstep(OUTLINE_FADE_START, OUTLINE_FADE_END, centre);
	#endif

	return edge * fade;
}

// [Claude, 15 Dec] How much of a pixel turns into the far colour (0..1),
// built from the shared fog parts in lib/kafka_fog.glsl (same maths as
// before). Runs for the scene behind the glass, and for the nearest glass
// (only to fade its lines). 'layer' gets the smog-layer part, for the debug view.
float fogAmountAt(vec2 uv, float rawDepth, float dist, out float layer) {
	float fogAmount = 0.0;
	layer = 0.0;
	vec3  worldPos  = worldPosition(uv, rawDepth);
#ifdef FOG
	fogAmount = kafkaDistanceFog(dist);
#endif
#ifdef FOG_EDGE
	fogAmount = max(fogAmount, kafkaEdgeFog(worldPos));
#endif
#if defined SMOG && defined SMOG_LAYER
	layer = kafkaSmogLayer(worldPos);
	fogAmount = max(fogAmount, layer);
#endif
	return fogAmount;
}

void main() {
	// [Claude, 15 Dec] Two layers. Glass and water are no longer drawn into the
	// image (colortex0) but into their own buffer (colortex3). Each layer gets
	// lines and fog from its own depth, then the glass is laid on top:
	//   scene behind the glass -> depthtex1
	//   the glass itself       -> depthtex0
	// Before, everything used depthtex0, so anything seen through glass got the
	// glass's distance: no lines, no fog, and the blue vanilla sky instead of
	// smog. Pixels without glass still use depthtex0 exactly as before, so
	// particles, name tags and other late see-through things look unchanged.
	color = texture(colortex0, texcoord);

	vec4  glass    = texture(colortex3, texcoord);  // rgb already multiplied by a
	float glassRaw = texture(depthtex0, texcoord).r;

	// The held item is drawn after the glass but sits in front of it. Where the
	// hand is, depthtex1 (with hand) is nearer than depthtex2 (without), so
	// leave the glass layer out there.
	bool  isHand   = texture(depthtex1, texcoord).r < texture(depthtex2, texcoord).r;
	bool  hasGlass = glass.a > 0.001 && !isHand;
	float cover    = hasGlass ? glass.a : 0.0;

	float rawDepth = hasGlass ? texture(depthtex1, texcoord).r : glassRaw;
	bool  isSky    = rawDepth >= 1.0;
	float centre   = linearDepthFrom(texcoord, rawDepth);   // distance to this pixel in blocks
	float edge     = 0.0;   // lines on the scene
	float glassEdge = 0.0;  // [Claude, 15 Dec] lines on the glass
	float tagFlag  = texture(colortex2, texcoord).g;
	bool  isTag    = tagFlag > 0.5;
	float layer    = 0.0;

#ifdef OUTLINES
	// Samplers can't go through ?:, hence the if.
	if (hasGlass) {
		edge = outlineEdge(depthtex1, texcoord, centre);
	} else {
		edge = outlineEdge(depthtex0, texcoord, centre);
	}

	// [Claude, 13 Dec] 5. Name tags never get lines.
	if (isTag) edge = 0.0;

	color.rgb = mix(color.rgb, vec3(0.0), edge * OUTLINE_STRENGTH);
#endif

	// [Claude, 13 Dec] Smog colour: one grey, bright by day, dark at night,
	// a little darker in rain. sin(sunAngle) is the sun's height.
	vec3 hazeColor = fogColor;
#ifdef SMOG
	hazeColor = kafkaSmogColor();   // [Claude, 15 Dec] now in lib/kafka_fog.glsl
	if (isSky) {
		// Replace the sky with smog; let a hint of sun, moon and stars through.
		color.rgb = mix(hazeColor, color.rgb, SMOG_SHOW_THROUGH);
	}
#endif

	// [Claude, 13 Dec] Colour that fully fogged terrain fades to. With smog on,
	// the sky at the horizon is haze plus a little of the vanilla sky, and the
	// vanilla sky at the horizon is exactly fogColor (gbuffers_skybasic). Using
	// the same mix here makes far terrain melt into the sky with no seam.
	vec3 farColor = hazeColor;
#ifdef SMOG
	farColor = mix(hazeColor, fogColor, SMOG_SHOW_THROUGH);
#endif

	if (!isSky) {
		float fogAmount = fogAmountAt(texcoord, rawDepth, centre, layer);
		color.rgb = mix(color.rgb, farColor, fogAmount);
	}

	// [Claude, 15 Dec] The glass layer: lay it over the scene, then add its own
	// lines (window frames, pane edges). Each pane was already fogged at its own
	// distance in gbuffers_water (v2), so glass behind other glass is right too.
	// Fogging the whole layer here used the nearest pane's distance for all of
	// them, which left far see-through models unfogged behind a near window.
	if (hasGlass) {
		float glassDist  = linearDepthFrom(texcoord, glassRaw);
		float glassLayer = 0.0;
		float glassFog   = fogAmountAt(texcoord, glassRaw, glassDist, glassLayer);  // for the lines only

		// The colour is already multiplied by coverage: result = scene x (1 - a) + glass.
		color.rgb = color.rgb * (1.0 - glass.a) + glass.rgb;

	#ifdef OUTLINES
		// Lines found on the glass's own depth, like before this change. They
		// fade with the glass's fog, so far-away windows don't get black lines.
		glassEdge = outlineEdge(depthtex0, texcoord, glassDist) * (1.0 - glassFog);
		if (isTag) glassEdge = 0.0;
		color.rgb = mix(color.rgb, vec3(0.0), glassEdge * OUTLINE_STRENGTH);
	#endif

		layer = max(layer * (1.0 - glass.a), glassLayer);  // debug view only
	}

	// Desaturation now runs last, so the fog colour is desaturated too.
#ifdef GREYSCALE
	float grey = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = mix(vec3(grey), color.rgb, SATURATION);
#endif

	// Tell FXAA (in final) where the lines are.
	// [Claude, 15 Dec] Scene lines count where the glass doesn't cover them.
	float lineMask = max(edge * (1.0 - cover), glassEdge);
	outlineMask = vec4(lineMask, 0.0, 0.0, 1.0);

#ifdef DEBUG_MASKS
	color.rgb = mix(color.rgb, vec3(1.0, 0.0, 0.0), lineMask);
	color.rgb = mix(color.rgb, vec3(0.0, 1.0, 0.2), 0.5 * tagFlag);
	color.rgb = mix(color.rgb, vec3(1.0, 0.9, 0.0), 0.5 * layer);
#endif
}
