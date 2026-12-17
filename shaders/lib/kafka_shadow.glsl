// =====================================================================
// lib/kafka_shadow.glsl
// AUTHOR: Claude-written, 15 Dec 2026 (Sprint 5 feature: pixel sun shadows).
//         Pixel snapping idea from Insanity's SHADOW_PIXEL (approach only;
//         own code).
// WHAT:   Sun (or moon) shadows from a shadow map, snapped to the texture-pixel
//         grid (1/16 block) so shadow edges follow the pixel art.
// USE:    The including file declares gbufferModelViewInverse and
//         cameraPosition, #defines SHADOW_DARKNESS, SHADOW_SOFTNESS and SHADOW_NIGHT, then
//         includes this. shadow.fsh #defines KAFKA_SHADOW_SETTINGS_ONLY and
//         includes it only for the two settings below.
// =====================================================================
#ifndef KAFKA_SHADOW_GLSL
#define KAFKA_SHADOW_GLSL

// Size of the shadow map, and how far from you shadows reach (half its width).
// 2048 pixels over 2 x 64 = 128 blocks = exactly 16 map pixels per block, one
// per texture pixel. Change both together to keep that ratio (e.g. 4096 / 128).
const int shadowMapResolution = 2048; // Shadow map size [1024 2048 4096]
const float shadowDistance = 64.0;    // How far shadows reach, in blocks [32.0 64.0 128.0]
// [Claude, 15 Dec] v3: let the GPU compare depths itself and blend the 4 nearest
// map pixels (0..1 instead of a hard yes/no). Same setting as Insanity uses.
const bool shadowHardwareFiltering = true;

#ifndef KAFKA_SHADOW_SETTINGS_ONLY   // shadow.fsh only needs the two settings above

uniform sampler2DShadow shadowtex0;  // v3: compared + filtered by the GPU (see shadowHardwareFiltering)
uniform float sunAngle;          // v3: day/night (0..0.5 = sun up)
uniform float rainStrength;      // v3: 0 dry, 1 full rain
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 shadowLightPosition; // sun by day, moon by night (view space)

// [Claude, 15 Dec] v2: 12 sample points around the centre (a fixed "Poisson
// disk": spread evenly but not in a grid, so no visible pattern), used to
// soften shadow edges.
const vec2 kafkaShadowDisk[12] = vec2[12](
	vec2(-0.326, -0.406), vec2(-0.840, -0.074), vec2(-0.696,  0.457),
	vec2(-0.203,  0.621), vec2( 0.962, -0.195), vec2( 0.473, -0.480),
	vec2( 0.519,  0.767), vec2( 0.185, -0.893), vec2( 0.507,  0.064),
	vec2( 0.896,  0.412), vec2(-0.322, -0.933), vec2(-0.792, -0.598));

// 1 = in sunlight, 0 = in shadow. playerPos = position relative to the camera
// (gbufferModelViewInverse * viewPos), worldNormal = surface direction.
float kafkaSunShadow(vec3 playerPos, vec3 worldNormal) {
	// v3: how big one screen pixel is, in blocks. Worked out first, while every
	// fragment is still running (needed for derivatives).
	float screenPixelBlocks = length(fwidth(playerPos));
	vec3  lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
	float NdotL    = dot(worldNormal, lightDir);
	// Faces turned away from the sun are in their own shadow. v2: fade in over
	// the last few degrees instead of switching, so it isn't a hard line either.
	float facing = smoothstep(0.0, 0.15, NdotL);
	// (v3: no early return here any more: the night/rain fade at the end must
	// apply to these faces too.)

	// Snap to the texture-pixel grid: first step half a pixel out of the surface,
	// so the sample is the centre of the little 1/16 cube just in front of it
	// (otherwise a block can shadow itself), then snap to that cube's centre.
	vec3 p = playerPos + worldNormal * (0.5 / 16.0);
	vec3 snapped = (floor((p + cameraPosition) * 16.0) + 0.5) / 16.0 - cameraPosition;
	// v3 fix for far flicker: once a texture pixel (1/16 block) is smaller than a
	// screen pixel, snapping picks a different texture pixel each frame as you
	// move (aliasing). The pixel look isn't visible there anyway, so fade the
	// snapping out between "texture pixel = 2 screen pixels" and "= 1".
	float snapAmount = 1.0 - smoothstep(0.5 / 16.0, 1.0 / 16.0, screenPixelBlocks);
	p = mix(p, snapped, snapAmount);

	vec4 clip = shadowProjection * (shadowModelView * vec4(p, 1.0));
	vec3 s = clip.xyz / clip.w * 0.5 + 0.5;
	if (any(lessThan(s.xy, vec2(0.0))) || any(greaterThan(s.xy, vec2(1.0)))) return 1.0;

	// [Claude, 15 Dec] v2 fix for flickering ("shadow acne"). One map pixel is
	// 1/16 block wide; on a surface tilted away from the sun the depth changes by
	// up to (pixel width x tan(angle)) inside that one pixel, so the old fixed
	// margin let surfaces shadow themselves in spots that flipped on and off as
	// the map shifted while moving. The margin now grows with the angle.
	float texelBlocks   = 2.0 * shadowDistance / float(shadowMapResolution);
	float depthPerBlock = abs(shadowProjection[2][2]) * 0.5;   // map depth units per block
	float tanAngle      = sqrt(max(1.0 - NdotL * NdotL, 0.0)) / max(NdotL, 0.05);
	float bias          = depthPerBlock * texelBlocks * (1.0 + 1.5 * min(tanAngle, 8.0));
	// v3: plus one map pixel of margin per 16 blocks of distance (Insanity's
	// "distanceBias" idea): far away, small errors flip whole screen pixels.
	bias += depthPerBlock * texelBlocks * (length(playerPos) / 16.0);

	// Lit if nothing between this point and the sun is nearer to the sun.
	// textureLod: no mipmaps, and safe inside the early returns above.
	float lit;
#if SHADOW_SOFTNESS > 0
	// Soft edge: average 12 lookups spread SHADOW_SOFTNESS map pixels around.
	// Every fragment in one texture pixel still uses the same centre, so the
	// soft edge fades in pixel-sized steps.
	vec2 spread = vec2(float(SHADOW_SOFTNESS) / float(shadowMapResolution));
	lit = 0.0;
	for (int i = 0; i < 12; i++) {
		lit += textureLod(shadowtex0, vec3(s.xy + kafkaShadowDisk[i] * spread, s.z - bias), 0.0);
	}
	lit /= 12.0;
#else
	lit = textureLod(shadowtex0, vec3(s.xy, s.z - bias), 0.0);
#endif
	lit *= facing;

	// Fade out towards the edge of the shadow map instead of a hard cut-off.
	// v4 (16 Dec): over a much longer stretch (45%..95% of the distance) instead of
	// 80%..95%, so shadows thin out gradually into the haze.
	float fade = smoothstep(shadowDistance * 0.45, shadowDistance * 0.95, length(playerPos.xz));
	lit = mix(lit, 1.0, fade);

	// [Claude, 15 Dec] v3: at night the light source is the moon. Moonlight is far
	// weaker, so its shadows fade to SHADOW_NIGHT (default 0 = none). Rain hides
	// the sun, so shadows fade out in rain too.
	float sunHeight = sin(sunAngle * 6.2831853);
	float daylight  = smoothstep(-0.05, 0.1, sunHeight);
	float strength  = mix(SHADOW_NIGHT, 1.0, daylight) * (1.0 - rainStrength);
	return mix(1.0, lit, strength);
}

// Shadow only dims the *sky* light part (lm.y); lamps (block light) still light
// shaded areas as before. SHADOW_DARKNESS = how much sky light a shadow takes away.
float kafkaShadowSky(float lmSky, float sunLit) {
	float level = clamp((lmSky - 0.03125) / 0.9375, 0.0, 1.0);
	level *= mix(1.0 - SHADOW_DARKNESS, 1.0, sunLit);
	return level * 0.9375 + 0.03125;
}

#endif // KAFKA_SHADOW_SETTINGS_ONLY

#endif
