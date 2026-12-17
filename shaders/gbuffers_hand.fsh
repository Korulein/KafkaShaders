#version 330 compatibility

// [Claude, 15 Dec] Banded lighting (lib/kafka_light.glsl). Exact copy of the
// option in every file that uses it.
#define LIGHT_BANDS 0           // Banded (toon) lighting: number of light steps, 0 = off (smooth, vanilla) [0 2 3 4 5 6 8]
#define LIGHT_BAND_SOFTNESS 0.3  // How soft the steps between light bands are: 0 = hard, 0.5 = almost smooth [0.0 0.1 0.2 0.3 0.4 0.5]
//#define PIXEL_LIGHTING         // Pixel-grid lighting: light changes in steps of one texture pixel

uniform sampler2D lightmap;
uniform sampler2D gtexture;

uniform float alphaTestRef = 0.1;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;

#include "/lib/kafka_light.glsl"

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	// [Claude, 15 Dec] Pixel-grid lighting (lib/kafka_light.glsl). Off: as before.
	vec2 lmUse = lmcoord;
#ifdef PIXEL_LIGHTING
	vec2 toTexel = kafkaTexelStep(texcoord, vec2(textureSize(gtexture, 0)));
	lmUse = kafkaPixelLight(lmcoord, toTexel);
#endif
	color = texture(gtexture, texcoord) * glcolor;
	color *= texture(lightmap, kafkaBandLight(lmUse));
	if (color.a < alphaTestRef) {
		discard;
	}
}