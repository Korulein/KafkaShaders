#version 330 compatibility

// 13 Dec 2026, Claude-written. Iris draws see-through entity parts here,
// such as player name tags (Likely: the exact list depends on Iris).
// Same as gbuffers_entities, plus a name-tag flag in colortex2 (green
// channel) so composite does not draw outlines on name tags.
// Fix (same day): players are drawn here too, so not everything is flagged.
// Flagged: see-through pixels (the tag's dark background) and anything
// drawn from a texture 256 pixels or wider, which is the font atlas the
// letters come from (Likely). Player skins are 64 wide, so players keep
// their outlines.

uniform sampler2D lightmap;
uniform sampler2D gtexture;
uniform vec4 entityColor;

uniform float alphaTestRef = 0.1;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;

/* RENDERTARGETS: 0,2 */
layout(location = 0) out vec4 color;      // -> colortex0, the image
layout(location = 1) out vec4 flags;      // -> colortex2, g = name tag

void main() {
	color = texture(gtexture, texcoord) * glcolor;
	color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
	color *= texture(lightmap, lmcoord);
	if (color.a < alphaTestRef) {
		discard;
	}
	bool fromFont = textureSize(gtexture, 0).x >= 256;
	float isTag = (fromFont || color.a < 0.99) ? 1.0 : 0.0;
	flags = vec4(0.0, isTag, 0.0, 1.0);
}
