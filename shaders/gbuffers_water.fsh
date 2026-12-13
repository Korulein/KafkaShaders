#version 330 compatibility

// [Claude, 13 Dec] Brackish water: murky brown-green and nearly opaque.
// Only blocks tagged as water in block.properties are changed; stained
// glass, ice etc. draw as before.
#define WATER_TINT              // Brackish, smoggy water
#define WATER_R 0.28            // Water colour, red [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_G 0.22            // Water colour, green [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_B 0.12            // Water colour, blue [0.00 0.02 0.04 0.06 0.08 0.10 0.12 0.14 0.16 0.18 0.20 0.22 0.24 0.26 0.28 0.30 0.32 0.34 0.36 0.38 0.40 0.42 0.44 0.46 0.48 0.50 0.52 0.54 0.56 0.58 0.60 0.62 0.64 0.66 0.68 0.70 0.72 0.74 0.76 0.78 0.80 0.82 0.84 0.86 0.88 0.90 0.92 0.94 0.96 0.98 1.00]
#define WATER_BRIGHTNESS 1.0    // [0.5 0.6 0.7 0.8 0.9 1.0 1.2 1.4 1.6]
#define WATER_OPACITY 0.9       // 1.0 = can't see through at all [0.5 0.6 0.7 0.8 0.85 0.9 0.95 1.0]

uniform sampler2D lightmap;
uniform sampler2D gtexture;

uniform float alphaTestRef = 0.1;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;
flat in float isWater;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	vec4 tex = texture(gtexture, texcoord);
	color = tex * glcolor;

#ifdef WATER_TINT
	if (isWater > 0.5) {
		// Keep the ripple pattern from the water texture as light and dark,
		// but replace the biome blue with a fixed murky colour.
		float ripple = dot(tex.rgb, vec3(0.2126, 0.7152, 0.0722));
		// [Claude, 13 Dec] Colour now set directly with the R, G, B sliders.
		vec3  murk   = vec3(WATER_R, WATER_G, WATER_B);
		color.rgb = murk * WATER_BRIGHTNESS * (0.6 + 0.6 * ripple);
		color.a   = WATER_OPACITY;
	}
#endif

	color *= texture(lightmap, lmcoord);
	if (color.a < alphaTestRef) {
		discard;
	}
}
