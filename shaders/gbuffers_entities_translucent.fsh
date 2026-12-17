#version 330 compatibility

// [Claude, 15 Dec] Banded lighting (lib/kafka_light.glsl). Exact copy of the
// option in every file that uses it.
#define LIGHT_BANDS 0           // Banded (toon) lighting: number of light steps, 0 = off (smooth, vanilla) [0 2 3 4 5 6 8]
#define LIGHT_BAND_SOFTNESS 0.3  // How soft the steps between light bands are: 0 = hard, 0.5 = almost smooth [0.0 0.1 0.2 0.3 0.4 0.5]
//#define PIXEL_LIGHTING         // Pixel-grid lighting: light changes in steps of one texture pixel

// 13 Dec 2026, Claude-written. Iris draws see-through entity parts here,
// such as player name tags (Likely: the exact list depends on Iris).
// Same as gbuffers_entities, plus a name-tag flag in colortex2 (green
// channel) so composite does not draw outlines on name tags.
// Fix (same day): players are drawn here too, so not everything is flagged.
// Flagged: see-through pixels (the tag's dark background) and anything
// drawn from a texture 256 pixels or wider, which is the font atlas the
// letters come from (Likely). Player skins are 64 wide, so players keep
// their outlines.
//
// [Claude, 15 Dec, bug fixes] Wakes mod: wake textures on the water.
// With shaders on, Wakes 0.4.0 draws its wakes with the vanilla
// "entity translucent cull" program, which Iris swaps for this file. It draws
// them after the water, exactly on the water surface (8/9 of a block up, the
// height of still water). In the image (colortex0) they ended up *under* the
// glass/water layer, which composite lays on top, so the white foam vanished.
// Depth can't tell them apart from the water (same height), so they're found
// by shape instead: a surface facing straight up at exactly 8/9 of a block.
// Those pixels go into the glass layer (colortex3), stacked on top of the
// water that's already there, coloured and fogged like the water.

#define UNDERWATER_FOG          // Murky fog in the water colour when your head is underwater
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
#define WATER_PARTICLES         // Water particles (splashes, bubbles, drips) take the water colour
#define WATER_R 0.28            // Water colour, red [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_G 0.22            // Water colour, green [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_B 0.12            // Water colour, blue [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_BRIGHTNESS 1.0    // [0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6]

uniform sampler2D lightmap;
uniform sampler2D gtexture;
uniform vec4 entityColor;

uniform float alphaTestRef = 0.1;

// [Claude, 15 Dec, bug fixes] For the wakes (fog maths needs the first four)
uniform float far;
uniform vec3 cameraPosition;
uniform float sunAngle;
uniform float rainStrength;
uniform vec3 fogColor;
uniform mat4 gbufferModelViewInverse;
uniform int isEyeInWater;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;
in vec3 viewPos;
in vec3 worldNormal;

#include "/lib/kafka_fog.glsl"
#include "/lib/kafka_water.glsl"

#include "/lib/kafka_light.glsl"

/* RENDERTARGETS: 0,2,3 */
layout(location = 0) out vec4 color;      // -> colortex0, the image
layout(location = 1) out vec4 flags;      // -> colortex2, g = name tag
layout(location = 2) out vec4 glassOut;   // -> colortex3, glass/water layer [Claude, 15 Dec, bug fixes]

void main() {
	// [Claude, 15 Dec] Pixel-grid lighting (lib/kafka_light.glsl). Off: as before.
	vec2 lmUse = lmcoord;
#ifdef PIXEL_LIGHTING
	vec2 toTexel = kafkaTexelStep(texcoord, vec2(textureSize(gtexture, 0)));
	lmUse = kafkaPixelLight(lmcoord, toTexel);
#endif
	vec4 c = texture(gtexture, texcoord) * glcolor;
	c.rgb = mix(c.rgb, entityColor.rgb, entityColor.a);

	// [Claude, 15 Dec, bug fixes] Is this a wake? Facing up, and its height
	// within the block is 8/9 (tolerance 0.004 blocks, about 1/250).
	vec3  worldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
	bool  isWake   = worldNormal.y > 0.99 && abs(fract(worldPos.y) - 8.0 / 9.0) < 0.004;

#ifdef WATER_PARTICLES
	// Wakes colours its wakes with the biome's blue water colour; turn the blue
	// parts into the murky water colour, like the water particles. White foam
	// isn't blue, so it stays white. (Light is already baked into the wake
	// texture by Wakes, which draws at full brightness, so the lightmap
	// multiply below leaves it as it is.)
	if (isWake) {
		float isWaterBlue = kafkaWaterParticleAmount(c.rgb);
		float brightness  = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
		c.rgb = mix(c.rgb, kafkaWaterColor(brightness), isWaterBlue);
	}
#endif

	c *= texture(lightmap, kafkaBandLight(lmUse));
	if (c.a < alphaTestRef) {
		discard;
	}

	if (isWake) {
		// Fog it at its own distance, exactly like a water pane (gbuffers_water).
		float dist      = -viewPos.z;
		float fogAmount = 0.0;
	#ifdef FOG
		fogAmount = kafkaDistanceFog(dist);
	#endif
	#ifdef FOG_EDGE
		fogAmount = max(fogAmount, kafkaEdgeFog(worldPos));
	#endif
		vec3 farColor = fogColor;
	#ifdef SMOG
		farColor = kafkaSmogColor();   // [Claude, 15 Dec] same as composite: exactly the sky colour
	#endif
	#ifdef SMOG
	#ifdef SMOG_LAYER
		fogAmount = max(fogAmount, kafkaSmogLayer(worldPos));
	#endif
	#endif
	fogAmount = kafkaAddHaze(fogAmount, dist);   // [Claude, 16 Dec] haze, as in composite
	#ifdef UNDERWATER_FOG
		if (isEyeInWater == 1) fogAmount = 0.0;
	#endif
		c.rgb = mix(c.rgb, farColor, fogAmount);

		// Into the glass layer; leave the image and the flags untouched
		// (alpha 0 with blending = no change).
		color    = vec4(0.0);
		flags    = vec4(0.0);
		glassOut = c;
		return;
	}

	color = c;
	bool fromFont = textureSize(gtexture, 0).x >= 256;
	float isTag = (fromFont || color.a < 0.99) ? 1.0 : 0.0;
	flags = vec4(0.0, isTag, 0.0, 1.0);
	glassOut = vec4(0.0);   // [Claude, 15 Dec, bug fixes] not a wake: no change to the glass layer
}
