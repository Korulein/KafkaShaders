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

uniform sampler2D colortex0;   // the image drawn so far
uniform sampler2D colortex2;   // flags: g = name tag (written in gbuffers_entities_translucent)
uniform sampler2D depthtex0;   // depth of everything, translucents included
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

// Raw depth (0..1, non-linear) -> distance from the camera in blocks.
// Undoes the projection with its inverse matrix instead of the
// near/far formula, so it doesn't depend on which "far" value is right.
float linearDepth(vec2 uv) {
	float depth = texture(depthtex0, uv).r;
	vec4 ndc  = vec4(uv, depth, 1.0) * 2.0 - 1.0; // 0..1 -> -1..1
	vec4 view = gbufferProjectionInverse * ndc;
	return -view.z / view.w;  // view space looks down -z, so flip sign
}

// [Claude, 13 Dec] Pixel -> position in the world (blocks), for the smog layer.
vec3 worldPosition(vec2 uv, float depth) {
	vec4 ndc  = vec4(uv, depth, 1.0) * 2.0 - 1.0;
	vec4 view = gbufferProjectionInverse * ndc;
	vec3 viewPos = view.xyz / view.w;
	return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
}

void main() {
	color = texture(colortex0, texcoord);

	float rawDepth = texture(depthtex0, texcoord).r;
	bool  isSky    = rawDepth >= 1.0;
	float centre   = linearDepth(texcoord);   // distance to this pixel in blocks
	float edge     = 0.0;
	float tagFlag  = texture(colortex2, texcoord).g;
	bool  isTag    = tagFlag > 0.5;
	float layer    = 0.0;

#ifdef OUTLINES
	// [Claude, 13 Dec] Thickness shrinks with distance: full thickness up to
	// THIN_START, then thickness x (THIN_START / distance), never below
	// MIN_THICKNESS. Every pixel works this out from its own distance, so a
	// line that runs away from you tapers smoothly rather than jumping.
	float thickness = OUTLINE_THICKNESS * clamp(OUTLINE_THIN_START / max(centre, 0.001), 0.0, 1.0);
	thickness = max(thickness, OUTLINE_MIN_THICKNESS);
	vec2 px = thickness / vec2(viewWidth, viewHeight);

	// Neighbours up, down, left, right.
	float n0 = linearDepth(texcoord + vec2( px.x, 0.0));
	float n1 = linearDepth(texcoord + vec2(-px.x, 0.0));
	float n2 = linearDepth(texcoord + vec2(0.0,  px.y));
	float n3 = linearDepth(texcoord + vec2(0.0, -px.y));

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
	edge = smoothstep(OUTLINE_THRESHOLD * 0.5, OUTLINE_THRESHOLD * 1.5, -bend);

	// [Claude, 13 Dec] 4. Fade lines out with distance, so far-away and thin
	//    things are not buried under lines. 1 up close, 0 past FADE_END.
	float fade = 1.0;
	#ifdef OUTLINE_FADE
	fade = 1.0 - smoothstep(OUTLINE_FADE_START, OUTLINE_FADE_END, centre);
	#endif

	// [Claude, 13 Dec] 5. Name tags never get lines.
	if (isTag) fade = 0.0;
	edge *= fade;

	color.rgb = mix(color.rgb, vec3(0.0), edge * OUTLINE_STRENGTH);
#endif

	// [Claude, 13 Dec] Distance fog. x is 0 at the camera and 1 at the
	// render distance; squaring it keeps the fog thin nearby and thick far
	// away (exponential falloff). The sky is left alone.
	// [Claude, 13 Dec] Smog colour: one grey, bright by day, dark at night,
	// a little darker in rain. sin(sunAngle) is the sun's height.
	vec3 hazeColor = fogColor;
#ifdef SMOG
	float sunHeight = sin(sunAngle * 6.2831853);
	float daylight  = smoothstep(-0.1, 0.15, sunHeight);
	hazeColor = vec3(mix(SMOG_NIGHT, SMOG_DAY, daylight)) * (1.0 - 0.3 * rainStrength);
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
		float fogAmount = 0.0;
		vec3  worldPos  = worldPosition(texcoord, rawDepth);
	#ifdef FOG
		float x = centre / far;
		fogAmount = 1.0 - exp(-FOG_DENSITY * x * x);
	#endif
	#ifdef FOG_EDGE
		// [Claude, 13 Dec] Edge-of-world fog. Chunks are loaded in columns
		// around the player, so the world ends at a set *horizontal* distance.
		// This fog reaches 100% a little before that, so cut-off buildings
		// and bridges vanish into smog instead of ending in a hard line.
		float horizontal = length(worldPos.xz - cameraPosition.xz);
		float edgeEnd    = max(far - FOG_EDGE_MARGIN, 1.0);
		float edgeFog    = smoothstep(edgeEnd * FOG_EDGE_START, edgeEnd, horizontal);
		fogAmount = max(fogAmount, edgeFog);
	#endif
	#if defined SMOG && defined SMOG_LAYER
		// Tall things disappear into the smog layer above them.
		// Height is measured from the bottom of the world (Y -64).
		float height = worldPos.y + 64.0;
		// START + THICKNESS is always above START, so the fade is well defined.
		layer = smoothstep(SMOG_LAYER_START, SMOG_LAYER_START + SMOG_LAYER_THICKNESS, height) * SMOG_LAYER_MAX;
		fogAmount = max(fogAmount, layer);
	#endif
		color.rgb = mix(color.rgb, farColor, fogAmount);
	}

	// Desaturation now runs last, so the fog colour is desaturated too.
#ifdef GREYSCALE
	float grey = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = mix(vec3(grey), color.rgb, SATURATION);
#endif

	// Tell FXAA (in final) where the lines are.
	outlineMask = vec4(edge, 0.0, 0.0, 1.0);

#ifdef DEBUG_MASKS
	color.rgb = mix(color.rgb, vec3(1.0, 0.0, 0.0), edge);
	color.rgb = mix(color.rgb, vec3(0.0, 1.0, 0.2), 0.5 * tagFlag);
	color.rgb = mix(color.rgb, vec3(1.0, 0.9, 0.0), 0.5 * layer);
#endif
}
