#version 330 compatibility

// [Claude, 15 Dec] Shadow pass. Only depth matters; colour is written because
// the pass needs an output. Water casts no shadow (otherwise every canal floor
// would be dark). See-through pixels (leaves, fences, glass panes) are skipped;
// mostly-clear glass casts no shadow, solid frames do.

uniform sampler2D gtexture;

in vec2 texcoord;
in vec4 glcolor;
flat in float isWater;

// Only for the shadowMapResolution / shadowDistance settings.
#define KAFKA_SHADOW_SETTINGS_ONLY
#include "/lib/kafka_shadow.glsl"

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 shadowColor;

void main() {
	if (isWater > 0.5) discard;
	vec4 albedo = texture(gtexture, texcoord) * glcolor;
	if (albedo.a < 0.5) discard;
	shadowColor = albedo;
}
