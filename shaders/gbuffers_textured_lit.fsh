#version 330 compatibility

// =====================================================================
// gbuffers_textured.fsh (particles) and gbuffers_textured_lit.fsh (lit
// particles, world border): identical files, change both together.
// AUTHOR: Base from the Iris base pack. 15 Dec 2026, Claude-written (bug
//         fixes): water particles get the murky water colour.
// WHY:    Splash, rain-splash, bubble and drip particles are blue in vanilla
//         (in their textures or their vertex colour), so they stood out as
//         bright blue on the brown water. Iris has no particle ID, so they're
//         found by colour: see kafkaWaterParticleAmount in lib/kafka_water.glsl.
// =====================================================================

#define WATER_PARTICLES         // Water particles (splashes, bubbles, drips) take the water colour
// Exact copies of the water colour options in gbuffers_water.fsh.
#define WATER_R 0.28            // Water colour, red [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_G 0.22            // Water colour, green [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_B 0.12            // Water colour, blue [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_BRIGHTNESS 1.0    // [0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6]

uniform sampler2D lightmap;
uniform sampler2D gtexture;

uniform float alphaTestRef = 0.1;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;

#include "/lib/kafka_water.glsl"

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	color = texture(gtexture, texcoord) * glcolor;

#ifdef WATER_PARTICLES
	// [Claude, 15 Dec, bug fixes] Blue particle pixels -> water colour, with the
	// same light/dark pattern maths as the water surface. Done before the
	// lightmap, like the water surface, so lighting still darkens them.
	float isWaterBlue = kafkaWaterParticleAmount(color.rgb);
	float brightness  = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = mix(color.rgb, kafkaWaterColor(brightness), isWaterBlue);
#endif

	color *= texture(lightmap, lmcoord);
	if (color.a < alphaTestRef) {
		discard;
	}
}
