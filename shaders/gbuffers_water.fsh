#version 330 compatibility

// [Claude, 15 Dec] Banded lighting (lib/kafka_light.glsl). Exact copy of the
// option in every file that uses it.
#define LIGHT_BANDS 0           // Banded (toon) lighting: number of light steps, 0 = off (smooth, vanilla) [0 2 3 4 5 6 8]
#define LIGHT_BAND_SOFTNESS 0.3  // How soft the steps between light bands are: 0 = hard, 0.5 = almost smooth [0.0 0.1 0.2 0.3 0.4 0.5]
//#define PIXEL_LIGHTING         // Pixel-grid lighting: light changes in steps of one texture pixel

// [Claude, 13 Dec] Brackish water: murky brown-green and nearly opaque.
// Only blocks tagged as water in block.properties are changed; stained
// glass, ice etc. draw as before.
#define WATER_TINT              // Brackish, smoggy water
#define WATER_R 0.28            // Water colour, red [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_G 0.22            // Water colour, green [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_B 0.12            // Water colour, blue [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_BRIGHTNESS 1.0    // [0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6]
#define WATER_OPACITY 0.9       // 1.0 = can't see through at all [0.5 0.6 0.7 0.8 0.85 0.9 0.95 1.0]

// [Claude, 15 Dec, bug fixes] Exact copy of the option in composite.fsh.
// With it on, panes are not smog-fogged here while the camera is underwater:
// composite lays the water fog over everything instead.
#define UNDERWATER_FOG          // Murky fog in the water colour when your head is underwater

// [Claude, 15 Dec] Exact copies of the fog/smog options in composite.fsh.
// Iris switches an option in every file that defines it, but only if the
// defaults match exactly, so change these together with composite.fsh.
#define FOG                     // Distance fog
#define FOG_DENSITY 4.0         // How thick the fog gets towards the render distance [1.0 2.0 4.0 8.0 16.0]
#define FOG_EDGE                // Hide the edge of the loaded world
#define FOG_EDGE_START 0.5      // Where the edge fog starts, as a share of the render distance [0.3 0.4 0.5 0.6 0.7 0.8]
#define FOG_EDGE_MARGIN 32.0    // Blocks before the render distance where the edge fog is solid [0.0 8.0 16.0 24.0 32.0 48.0 64.0]
#define FOG_EDGE_CURVE 1.0     // How sharply the edge fog closes in at the end: 1 = even, higher = stays thin longer, then solid at the end [1.0 1.5 2.0 2.5 3.0 4.0]
#define HAZE_STRENGTH 0.3        // Light haze close by that never goes solid: 0 = off [0.0 0.1 0.2 0.3 0.4 0.5 0.6]
#define HAZE_DISTANCE 24.0       // Blocks over which the haze builds up [8.0 12.0 16.0 24.0 32.0 48.0]
#define SMOG                    // Grey smog sky day and night; fog takes the same colour
#define SMOG_DAY 0.7            // Smog brightness by day [0.4 0.5 0.6 0.65 0.7 0.8]
#define SMOG_NIGHT 0.06         // Smog brightness at night [0.0 0.03 0.06 0.1 0.15]
#define SMOG_BLUE 0.05          // Blue hue of the smog sky and fog: 0 = neutral grey [0.0 0.02 0.04 0.05 0.06 0.08 0.10 0.15]
#define SMOG_SHOW_THROUGH 0.1   // How much of the sun, moon and stars shows through [0.0 0.05 0.1 0.2 0.3]
#define SMOG_LAYER              // Tall things fade into the smog
#define SMOG_LAYER_START 128.0  // Where the layer starts, in blocks above the bottom of the world (Y -64) [0.0 4.0 8.0 12.0 16.0 20.0 24.0 28.0 32.0 36.0 40.0 44.0 48.0 52.0 56.0 60.0 64.0 68.0 72.0 76.0 80.0 84.0 88.0 92.0 96.0 100.0 104.0 108.0 112.0 116.0 120.0 124.0 128.0 132.0 136.0 140.0 144.0 148.0 152.0 156.0 160.0 164.0 168.0 172.0 176.0 180.0 184.0 188.0 192.0 196.0 200.0 204.0 208.0 212.0 216.0 220.0 224.0 228.0 232.0 236.0 240.0 244.0 248.0 252.0 256.0 260.0 264.0 268.0 272.0 276.0 280.0 284.0 288.0 292.0 296.0 300.0 304.0 308.0 312.0 316.0 320.0]
#define SMOG_LAYER_THICKNESS 128.0 // Blocks from the start of the layer to full thickness [8.0 16.0 24.0 32.0 48.0 64.0 96.0 128.0 192.0 256.0]
#define SMOG_LAYER_MAX 1.0      // How thick the layer gets at most [0.25 0.5 0.6 0.7 0.8 0.9 1.0]

uniform sampler2D lightmap;
uniform sampler2D gtexture;

uniform float alphaTestRef = 0.1;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;
flat in float isWater;
in vec3 viewPos;   // [Claude, 15 Dec] from gbuffers_water.vsh

// [Claude, 15 Dec] For per-pane fog (lib/kafka_fog.glsl needs the first four).
uniform float far;
uniform vec3 cameraPosition;
uniform float sunAngle;
uniform float rainStrength;
uniform vec3 fogColor;
uniform mat4 gbufferModelViewInverse;
uniform int isEyeInWater;   // [Claude, 15 Dec, bug fixes] 0 air, 1 water, 2 lava, 3 powder snow

#include "/lib/kafka_fog.glsl"
// [Claude, 15 Dec, bug fixes] Shared water colour.
// (No comment after an #include: Iris reads the rest of the line as the path.)
#include "/lib/kafka_water.glsl"

// [Claude, 15 Dec] Glass and water go into their own buffer (colortex3), not
// the image. composite then fogs and outlines them at their own distance and
// the scene behind them at its distance, and lays them on top. The blend in
// shaders.properties stacks overlapping panes far-to-near, which works because
// the patched Sodium now sorts them.
#include "/lib/kafka_light.glsl"

/* RENDERTARGETS: 3,4 */
layout(location = 0) out vec4 color;      // -> colortex3
// [Claude, 15 Dec, bug fixes] The depth of this pane, for composite. Blending
// is off for colortex4 (shaders.properties), so each pane that gets drawn
// overwrites it. Glass and water write depth and are depth-tested, so a pane
// only gets drawn if it's nearer than everything drawn before it: what's left
// at the end is the nearest pane. composite uses it to spot things drawn
// *after* the water that sit in front of it (particles, Wakes splashes).
layout(location = 1) out vec4 waterDepth; // -> colortex4

void main() {
	// [Claude, 15 Dec] Pixel-grid lighting (lib/kafka_light.glsl). Off: as before.
	vec2 lmUse = lmcoord;
#ifdef PIXEL_LIGHTING
	vec2 toTexel = kafkaTexelStep(texcoord, vec2(textureSize(gtexture, 0)));
	lmUse = kafkaPixelLight(lmcoord, toTexel);
#endif
	// [Claude, 15 Dec] Renamed the local variable "tex" to "albedo". Colorwheel
	// (and OptiFine-style packs in general) treat "tex" as another name for the
	// main texture sampler and rename every use of it, which broke compiling.
	vec4 albedo = texture(gtexture, texcoord);
	color = albedo * glcolor;

#ifdef WATER_TINT
	if (isWater > 0.5) {
		// Keep the ripple pattern from the water texture as light and dark,
		// but replace the biome blue with a fixed murky colour.
		float ripple = dot(albedo.rgb, vec3(0.2126, 0.7152, 0.0722));
		// [Claude, 13 Dec] Colour now set directly with the R, G, B sliders.
		// [Claude, 15 Dec, bug fixes] Same maths, now in lib/kafka_water.glsl so
		// water particles and underwater fog get exactly this colour too.
		color.rgb = kafkaWaterColor(ripple);
		color.a   = WATER_OPACITY;
	}
#endif

	color *= texture(lightmap, kafkaBandLight(lmUse));
	if (color.a < alphaTestRef) {
		discard;
	}

	// [Claude, 15 Dec] Fog this pane at its own distance, with the same maths
	// as composite uses for the scene. Doing it here (not in composite) means a
	// far window seen through a near one still gets far-away fog.
	vec3  worldPos  = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
	float dist      = -viewPos.z;   // straight-ahead distance, like composite's
	float fogAmount = 0.0;
#ifdef FOG
	fogAmount = kafkaDistanceFog(dist);
#endif
#ifdef FOG_EDGE
	fogAmount = max(fogAmount, kafkaEdgeFog(worldPos));
#endif
	vec3 farColor = fogColor;
#ifdef SMOG
	// Same far colour as composite: smog, with a hint of the vanilla fog colour.
	farColor = kafkaSmogColor();   // [Claude, 15 Dec] same as composite: exactly the sky colour
#endif
// [Claude, 15 Dec, bug fixes] Two plain #ifdefs, see composite.fsh.
#ifdef SMOG
#ifdef SMOG_LAYER
	fogAmount = max(fogAmount, kafkaSmogLayer(worldPos));
#endif
#endif
	fogAmount = kafkaAddHaze(fogAmount, dist);   // [Claude, 16 Dec] haze, as in composite
#ifdef UNDERWATER_FOG
	// [Claude, 15 Dec, bug fixes] Underwater, the water between you and this
	// pane is what you see through, not smog. composite handles that.
	if (isEyeInWater == 1) fogAmount = 0.0;
#endif
	color.rgb = mix(color.rgb, farColor, fogAmount);

	waterDepth = vec4(gl_FragCoord.z, 0.0, 0.0, 1.0);   // [Claude, 15 Dec, bug fixes]
}
