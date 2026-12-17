#version 330 compatibility

// [Claude, 15 Dec] Banded lighting (lib/kafka_light.glsl). Exact copy of the
// option in every file that uses it.
#define LIGHT_BANDS 0           // Banded (toon) lighting: number of light steps, 0 = off (smooth, vanilla) [0 2 3 4 5 6 8]
#define LIGHT_BAND_SOFTNESS 0.3  // How soft the steps between light bands are: 0 = hard, 0.5 = almost smooth [0.0 0.1 0.2 0.3 0.4 0.5]
//#define PIXEL_LIGHTING         // Pixel-grid lighting: light changes in steps of one texture pixel
// [Claude, 15 Dec] Sun shadows (lib/kafka_shadow.glsl). Exact copies in
// gbuffers_terrain, gbuffers_block and gbuffers_entities.
//#define SHADOWS                // Pixel sun shadows (off: no shadow pass at all, no cost)
#define SHADOW_DARKNESS 0.5      // How much sky light a shadow takes away [0.05 0.1 0.15 0.2 0.25 0.35 0.5 0.65 0.8 1.0]
#define SHADOW_SOFTNESS 2        // Soft shadow edges, in map pixels: 0 = hard pixel edges [0 1 2 3 4 6]
#define SHADOW_NIGHT 0.0         // Moon shadow strength (moonlight is weak): 0 = none [0.0 0.1 0.2 0.3 0.5]

uniform sampler2D lightmap;
uniform sampler2D gtexture;

uniform float alphaTestRef = 0.1;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;
in vec3 viewPos;       // [Claude, 15 Dec] shadows
in vec3 worldNormal;   // [Claude, 15 Dec] shadows

uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;

#include "/lib/kafka_light.glsl"
#ifdef SHADOWS
#include "/lib/kafka_shadow.glsl"
#endif

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	// [Claude, 15 Dec] Pixel-grid lighting (lib/kafka_light.glsl). Off: as before.
	vec2 lmUse = lmcoord;
	vec4 glUse = glcolor;
#ifdef PIXEL_LIGHTING
	vec2 toTexel = kafkaTexelStep(texcoord, vec2(textureSize(gtexture, 0)));
	lmUse = kafkaPixelLight(lmcoord, toTexel);
	glUse = kafkaPixelColor(glcolor, toTexel);   // corner shading steps on the same grid
#endif
#ifdef SHADOWS
	// [Claude, 15 Dec] Sun shadow: dims the sky light part only.
	vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
	lmUse.y = kafkaShadowSky(lmUse.y, kafkaSunShadow(playerPos, normalize(worldNormal)));
#endif
	color = texture(gtexture, texcoord) * glUse;
	color *= texture(lightmap, kafkaBandLight(lmUse));
	if (color.a < alphaTestRef) {
		discard;
	}
}