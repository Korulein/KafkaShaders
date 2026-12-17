#version 330 compatibility

// [Claude, 15 Dec] Banded lighting (lib/kafka_light.glsl). Exact copy of the
// option in every file that uses it.
#define LIGHT_BANDS 0           // Banded (toon) lighting: number of light steps, 0 = off (smooth, vanilla) [0 2 3 4 5 6 8]
#define LIGHT_BAND_SOFTNESS 0.3  // How soft the steps between light bands are: 0 = hard, 0.5 = almost smooth [0.0 0.1 0.2 0.3 0.4 0.5]
//#define PIXEL_LIGHTING         // Pixel-grid lighting: light changes in steps of one texture pixel

// [Claude, 15 Dec] Colorwheel program for Flywheel geometry (Create's trains,
// contraptions, gears, belts...). Having this file is what makes Colorwheel
// treat KafkaShaders as a supported pack instead of guessing with
// gbuffers_terrain / gbuffers_water ("fallback mode").
//
// It is the only Colorwheel program the pack needs: the other kinds
// (translucent, glint, additive, lightning, block-breaking cracks) fall
// back to this file, with the right blending switched on by Colorwheel.
//
// Output matches gbuffers_terrain: lit colour into colortex0 only. Trains
// then get the same outlines, fog and FXAA as blocks, because composite
// finds edges from the depth buffer, which Flywheel also writes.

uniform sampler2D lightmap;  // Minecraft's block light / sky light colour table
uniform sampler2D gtexture;  // Colorwheel points this at Flywheel's texture

in vec2 texcoord;

#include "/lib/kafka_light.glsl"

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	// [Claude, 15 Dec] Pixel-grid lighting: the texel step is taken here, before
	// the Colorwheel helper (which may discard), while derivatives are reliable.
#ifdef PIXEL_LIGHTING
	vec2 toTexel = kafkaTexelStep(texcoord, vec2(textureSize(gtexture, 0)));
#endif
	color = texture(gtexture, texcoord);

	// Colorwheel's helper does what Flywheel would normally do itself:
	//  - multiplies in the vertex colour (tints)
	//  - runs the Flywheel material (e.g. cutout: throws away see-through
	//    pixels, which replaces our usual alphaTestRef check)
	//  - applies ambient occlusion to the colour (ao is handed back only
	//    for packs that want it separately; Kafka doesn't)
	//  - hands back the light level for this pixel (lm) and the
	//    damage/hit overlay colour.
	vec2  lm;
	float ao;
	vec4  overlayColor;
	clrwl_computeFragment(color, color, lm, ao, overlayColor);

	// Same order as gbuffers_entities: overlay first, then lighting.
	color.rgb = mix(color.rgb, overlayColor.rgb, overlayColor.a);
	vec2 lmUse = lm;
#ifdef PIXEL_LIGHTING
	lmUse = kafkaPixelLight(lm, toTexel);
#endif
	color *= texture(lightmap, kafkaBandLight(lmUse));
}
