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
//         Bug fixes (15 Dec, Claude-written): underwater, the smog fog is off
//         and a short water-coloured fog is laid over everything instead.
//         30 Dec 2026, Claude-written: rain and snow get their own layer
//         (colortex5, filled by gbuffers_weather), laid on top of the glass.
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
#define FOG_EDGE_MARGIN 32.0    // Blocks before the render distance where the edge fog is solid [0.0 8.0 16.0 24.0 32.0 48.0 64.0]
// [Claude, 15 Dec] Korulein's proposal: an exponent on the edge fog, so it
// stays thin through the middle of its range and closes in fast at the end.
#define FOG_EDGE_CURVE 1.0     // How sharply the edge fog closes in at the end: 1 = even, higher = stays thin longer, then solid at the end [1.0 1.5 2.0 2.5 3.0 4.0]
#define HAZE_STRENGTH 0.3        // Light haze close by that never goes solid: 0 = off [0.0 0.1 0.2 0.3 0.4 0.5 0.6]
#define HAZE_DISTANCE 24.0       // Blocks over which the haze builds up [8.0 12.0 16.0 24.0 32.0 48.0]
// [Claude, 15 Dec, bug fixes] Default 16 -> 32. With render distance 8 the
// world can end at ~112 blocks (Likely: the server sends 8 chunks and Sodium
// only draws a chunk whose neighbours are loaded), so 16 put the solid point
// right on the edge. 32 makes it solid at 96 blocks, safely before.

#define SMOG                    // Grey smog sky day and night; fog takes the same colour
#define SMOG_DAY 0.7            // Smog brightness by day [0.4 0.5 0.6 0.65 0.7 0.8]
// [Claude, 15 Dec] Default 0.65 -> 0.7: the sky and fog no longer add 10% of
// Minecraft's (brighter) fog colour, so 0.7 keeps them about as bright as before.
#define SMOG_NIGHT 0.06         // Smog brightness at night [0.0 0.03 0.06 0.1 0.15]
#define SMOG_BLUE 0.05          // Blue hue of the smog sky and fog: 0 = neutral grey [0.0 0.02 0.04 0.05 0.06 0.08 0.10 0.15]
#define SMOG_SHOW_THROUGH 0.1   // How much of the sun, moon and stars shows through [0.0 0.05 0.1 0.2 0.3]
#define SMOG_LAYER              // Tall things fade into the smog
#define SMOG_LAYER_START 128.0  // Where the layer starts, in blocks above the bottom of the world (Y -64) [0.0 4.0 8.0 12.0 16.0 20.0 24.0 28.0 32.0 36.0 40.0 44.0 48.0 52.0 56.0 60.0 64.0 68.0 72.0 76.0 80.0 84.0 88.0 92.0 96.0 100.0 104.0 108.0 112.0 116.0 120.0 124.0 128.0 132.0 136.0 140.0 144.0 148.0 152.0 156.0 160.0 164.0 168.0 172.0 176.0 180.0 184.0 188.0 192.0 196.0 200.0 204.0 208.0 212.0 216.0 220.0 224.0 228.0 232.0 236.0 240.0 244.0 248.0 252.0 256.0 260.0 264.0 268.0 272.0 276.0 280.0 284.0 288.0 292.0 296.0 300.0 304.0 308.0 312.0 316.0 320.0]
#define SMOG_LAYER_THICKNESS 128.0 // Blocks from the start of the layer to full thickness [8.0 16.0 24.0 32.0 48.0 64.0 96.0 128.0 192.0 256.0]
#define SMOG_LAYER_MAX 1.0      // How thick the layer gets at most [0.25 0.5 0.6 0.7 0.8 0.9 1.0]

// [Claude, 15 Dec, bug fixes] Underwater fog. Before this, the smog fog also
// ran underwater, so murky water faded into bright grey ("white fog underwater").
#define UNDERWATER_FOG          // Murky fog in the water colour when your head is underwater
#define UNDERWATER_FOG_DISTANCE 24.0 // Blocks at which the water fog is (almost) solid [8.0 12.0 16.0 24.0 32.0 48.0 64.0 96.0]
#define UNDERWATER_FOG_BRIGHTNESS 1.0 // Water fog brightness, times the water colour [0.25 0.5 0.75 1.0 1.25 1.5 2.0]
// Exact copies of the water colour options in gbuffers_water.fsh (Iris only
// switches an option in files that define it; defaults must match exactly).
#define WATER_R 0.28            // Water colour, red [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_G 0.22            // Water colour, green [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_B 0.12            // Water colour, blue [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_BRIGHTNESS 1.0    // [0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6]


// [Claude, 16 Dec] Exposure and contrast (Korulein: noon far too bright, nights
// too bright for a fog-covered city). Applied to the final image, sky and fog
// included, so they still match each other.
#define EXPOSURE_DAY 0.85        // Overall brightness by day [0.5 0.6 0.7 0.8 0.85 0.9 1.0 1.1 1.2]
#define EXPOSURE_NIGHT 0.6       // Overall brightness at night [0.3 0.4 0.5 0.6 0.7 0.8 1.0]
#define CONTRAST 1.25            // Darks get darker faster than lights: lamps stand out more [1.0 1.1 1.2 1.25 1.3 1.4 1.5 1.75 2.0]
// [Claude, 16 Dec] Tilts the sun and moon's path away from straight overhead, so
// shadows fall at an angle all day, as at a northern latitude (Iris/OptiFine setting).
const float sunPathRotation = -30.0; // Sun path tilt in degrees [0.0 -10.0 -20.0 -30.0 -40.0 -50.0]

#define GREYSCALE               // Desaturation
#define SATURATION 0.6          // Saturation Scaling [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 ]

//#define DEBUG_MASKS           // Red = where FXAA may smooth, green = name tags, yellow = smog layer

uniform sampler2D colortex0;   // the image drawn so far, without glass and water (those are in colortex3)
uniform sampler2D colortex2;   // flags: g = name tag (written in gbuffers_entities_translucent)
uniform sampler2D colortex3;   // [Claude, 15 Dec] glass and water, from gbuffers_water: colour already multiplied by alpha, a = how much they cover
uniform sampler2D colortex4;   // [Claude, 15 Dec, bug fixes] r = raw depth of the nearest glass/water pane, from gbuffers_water
uniform sampler2D colortex5;   // [Claude, 30 Dec] rain and snow, from gbuffers_weather: already fogged, colour multiplied by alpha, a = how much they cover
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
uniform int isEyeInWater;      // [Claude, 15 Dec, bug fixes] 0 air, 1 water, 2 lava, 3 powder snow
uniform float kafka_tension;   // [Claude, 17 Dec] 0..1 from the KafkaUtils mod (/kafka tension); 0 when the mod is absent

in vec2 texcoord;

/* RENDERTARGETS: 0,1 */
layout(location = 0) out vec4 color;        // -> colortex0, the image
layout(location = 1) out vec4 outlineMask;  // -> colortex1, read by FXAA in final

// [Claude, 15 Dec] colortex3 starts every frame empty: black, no coverage.
// That is already the default for colortex3; written out so it's visible.
// (Clear colours may only be declared in composite or deferred programs.)
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
// [Claude, 15 Dec, bug fixes] colortex4 holds a depth, so one 32-bit float
// channel (8 bits would be far too coarse), cleared to 1.0 = "nothing, far away".
const vec4 colortex4ClearColor = vec4(1.0, 1.0, 1.0, 1.0);
// [Claude, 30 Dec] colortex5 (rain and snow) starts empty, like colortex3.
const vec4 colortex5ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
/*
const int colortex3Format = RGBA8;
const int colortex4Format = R32F;
const int colortex5Format = RGBA8;
*/

// [Claude, 15 Dec] Fog and smog maths, shared with gbuffers_water.
#include "/lib/kafka_fog.glsl"
// [Claude, 15 Dec, bug fixes] Water colour, for the underwater fog.
// (No comment after an #include: Iris reads the rest of the line as the path.)
#include "/lib/kafka_water.glsl"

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
// [Claude, 15 Dec, bug fixes] Two plain #ifdefs instead of
// "#if defined SMOG && defined SMOG_LAYER": Iris didn't pick SMOG_LAYER up
// as an option from that line, so its menu toggle did nothing.
#ifdef SMOG
#ifdef SMOG_LAYER
	layer = kafkaSmogLayer(worldPos);
	fogAmount = max(fogAmount, layer);
#endif
#endif
	// [Claude, 16 Dec] plus the light haze
	return kafkaAddHaze(fogAmount, dist);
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

	// [Claude, 15 Dec, bug fixes] Things drawn *after* the water that sit in
	// front of it (see-through particles, the Wakes mod's splashes) land in
	// colortex0, under the glass layer, so laying the water over them turned
	// white foam brown. They write depth, so depthtex0 (nearest of everything)
	// is then clearly nearer than the water's own depth (colortex4). In that
	// case, leave the water layer out at this pixel. Limit: where such a thing
	// is partly see-through, the bed behind it shows untinted by the water.
	// Things drawn *before* the water were already handled by the depth test.
	if (hasGlass) {
		float frontDist = linearDepthFrom(texcoord, glassRaw);
		float waterDist = linearDepthFrom(texcoord, texture(colortex4, texcoord).r);
		// Margin: 2 cm, or 0.2% of the distance far away, so the water surface
		// itself never counts as "in front of the water".
		if (frontDist < waterDist - max(0.02, 0.002 * waterDist)) hasGlass = false;
	}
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
		// [Claude, 15 Dec] gbuffers_skybasic now draws the dome black, so color is
		// only sun, moon and stars: add a little of them on top of the smog.
		color.rgb = hazeColor + SMOG_SHOW_THROUGH * color.rgb;
	}
#endif

	// [Claude, 13 Dec, updated 15 Dec] Colour that fully fogged terrain fades to.
	// With smog on it is exactly the sky colour (see below).
	vec3 farColor = hazeColor;
#ifdef SMOG
	// [Claude, 15 Dec] Exactly the sky colour now (sky = this + sun/moon/stars),
	// so fully fogged things vanish into the sky. No fogColor in either.
	farColor = hazeColor;
#endif

	// [Claude, 15 Dec, bug fixes] Underwater the smog fog is switched off:
	// the water fog further down replaces it.
	bool underwater = false;
#ifdef UNDERWATER_FOG
	underwater = isEyeInWater == 1;
#endif

	if (!isSky && !underwater) {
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

	// [Claude, 30 Dec] Rain and snow: laid over the finished scene, with their
	// own fog already in them (gbuffers_weather). They are depth-tested when
	// drawn, so what's in colortex5 is in front of everything drawn before it,
	// glass and water included. Only a see-through held item (a glass block) is
	// drawn later: Iris squeezes the hand's depth to 0.5 +- half MC_HAND_DEPTH,
	// nearer than any of the world, so the rain is left out there.
	vec4 rain = texture(colortex5, texcoord);
	if (glassRaw > 0.5 + 0.5 * MC_HAND_DEPTH) {
		color.rgb = color.rgb * (1.0 - rain.a) + rain.rgb;
	}

#ifdef UNDERWATER_FOG
	// [Claude, 15 Dec, bug fixes] Water fog. Runs after the glass layer, because
	// underwater the fog is the water between your eye and the *first* thing
	// you see, which may be the water surface itself: so the distance comes
	// from depthtex0 (nearest anything). Sky counts as infinitely far.
	// 1 - exp(-3 x d / D) is about 95% solid at D = UNDERWATER_FOG_DISTANCE.
	// Colour: the water colour, dimmed at night and in rain by the same amount
	// as the smog (smog colour / its daytime value), so it follows day/night.
	if (underwater) {
		float nearDist  = glassRaw >= 1.0 ? 1e6 : linearDepthFrom(texcoord, glassRaw);
		float waterFog  = 1.0 - exp(-3.0 * nearDist / UNDERWATER_FOG_DISTANCE);
		float daylight  = 1.0;
	#ifdef SMOG
		daylight = kafkaSmogColor().b / SMOG_DAY;   // [Claude, 15 Dec] .b: the untinted channel
	#endif
		vec3 waterFogColor = vec3(WATER_R, WATER_G, WATER_B) * WATER_BRIGHTNESS
		                   * UNDERWATER_FOG_BRIGHTNESS * daylight;
		color.rgb = mix(color.rgb, waterFogColor, waterFog);
	}
#endif

	// Desaturation now runs last, so the fog colour is desaturated too.
	// [Claude, 16 Dec] Exposure (day/night) then contrast. pow() with a power above 1
	// pulls dark values down much more than bright ones (0.2 -> 0.13, 0.9 -> 0.88 at 1.25).
	float dayAmount = smoothstep(-0.1, 0.15, sin(sunAngle * 6.2831853));
	color.rgb *= mix(EXPOSURE_NIGHT, EXPOSURE_DAY, dayAmount);
	color.rgb = pow(clamp(color.rgb, 0.0, 1.0), vec3(CONTRAST));

#ifdef GREYSCALE
	float grey = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = mix(vec3(grey), color.rgb, SATURATION);
#endif

	// [Claude, 17 Dec] kafka_tension (KafkaUtils): fades the screen to full grey.
	// Outside the GREYSCALE #ifdef so it still works with that option off.
	float kLuma = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = mix(color.rgb, vec3(kLuma), kafka_tension);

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
