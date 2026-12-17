// =====================================================================
// lib/kafka_light.glsl
// AUTHOR: Claude-written, 15 Dec 2026 (Sprint 5 feature: banded lighting,
//         Stan Oers' suggestion).
// WHAT:   Minecraft's light is a level from 0 to 15 for block light (torches,
//         lamps) and for sky light, blended smoothly across each face. This
//         snaps both levels to a few steps before the lightmap lookup, so
//         light falls off in visible bands (a toon / cel-shaded look) instead
//         of a smooth gradient. Only the light changes, not the textures.
// USE:    #define LIGHT_BANDS, LIGHT_BAND_SOFTNESS and PIXEL_LIGHTING in the including file (exact copy of the line in
//         gbuffers_terrain.fsh), then #include "/lib/kafka_light.glsl".
// =====================================================================
#ifndef KAFKA_LIGHT_GLSL
#define KAFKA_LIGHT_GLSL

// lm = lightmap coordinates (x = block light, y = sky light). They run from
// 0.5/16 (level 0) to 15.5/16 (level 15). Turn them into 0..1, round to the
// nearest of LIGHT_BANDS steps, and turn them back. 0 = off.
// [Claude, 15 Dec] v2, softer (Korulein: hard bands showed vanilla's diamond-
// shaped light spread as splotches on floors and ceilings). Each step is now a
// "terrace": flat for most of the band, then a smooth ramp up to the next one.
// LIGHT_BAND_SOFTNESS = how much of each band is ramp: 0 = hard steps (v1),
// 0.5 = nearly smooth vanilla light. The diamond shapes stay, they only lose
// their hard outline.
vec2 kafkaBandLight(vec2 lm) {
#if LIGHT_BANDS > 0
	vec2  level = clamp((lm - 0.03125) / 0.9375, 0.0, 1.0);
	vec2  t     = level * float(LIGHT_BANDS);
	vec2  step  = floor(t);
	float w     = max(LIGHT_BAND_SOFTNESS, 0.001);   // smoothstep needs edge0 < edge1
	vec2  ramp  = smoothstep(vec2(0.5 - w), vec2(0.5 + w), t - step);
	level = (step + ramp) / float(LIGHT_BANDS);
	return level * 0.9375 + 0.03125;
#else
	return lm;
#endif
}

// [Claude, 15 Dec] Pixel-grid lighting (Korulein's idea, after the bands drew
// diagonal lines across faces). Light and shading are worked out per vertex and
// blended smoothly across a face. Here every fragment instead takes the value
// at the centre of the texture pixel it sits in, so light changes in steps of
// one texture pixel, on the same grid as the pixel art. (Comparable to
// "pixel-locked lighting" in other packs.)
//
// How: dFdx/dFdy say how much a value changes per screen pixel. Find the step
// (a, b), in screen pixels, from this fragment to its texel centre in texture
// space, then move any smoothly varying value by that same step:
//   value_at_centre = value + a * dFdx(value) + b * dFdy(value)
// Call kafkaTexelStep at the top of main(), before any discard or branch:
// derivatives are only reliable while all fragments of a 2x2 block are running.
vec2 kafkaTexelStep(vec2 uv, vec2 texSize) {
	vec2  texel = uv * texSize;
	vec2  toCentre = (floor(texel) + 0.5 - texel) / texSize;   // in texture space
	vec2  dx = dFdx(uv);
	vec2  dy = dFdy(uv);
	float det = dx.x * dy.y - dx.y * dy.x;
	if (abs(det) < 1e-14) return vec2(0.0);   // face seen edge-on: leave as is
	// Solve a * dx + b * dy = toCentre (two equations, two unknowns).
	vec2 ab = vec2(toCentre.x * dy.y - toCentre.y * dy.x,
	               dx.x * toCentre.y - dx.y * toCentre.x) / det;
	return clamp(ab, -256.0, 256.0);
}

// Light coordinates at the texel centre. Kept inside the valid range, because
// near a face's edge the centre can lie just outside the face.
vec2 kafkaPixelLight(vec2 lm, vec2 ab) {
	return clamp(lm + ab.x * dFdx(lm) + ab.y * dFdy(lm), 0.03125, 0.96875);
}

// Vertex colour (tint and vanilla corner shading) at the texel centre; alpha unchanged.
vec4 kafkaPixelColor(vec4 c, vec2 ab) {
	vec3 rgb = clamp(c.rgb + ab.x * dFdx(c.rgb) + ab.y * dFdy(c.rgb), 0.0, 1.0);
	return vec4(rgb, c.a);
}


#endif
