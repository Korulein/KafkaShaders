// =====================================================================
// lib/kafka_water.glsl
// AUTHOR: Claude-written, 15 Dec 2026 (Sprint 5 bug fixes).
// WHAT:   The murky water colour in one place, so the water surface,
//         water particles and underwater fog all use the same colour.
// USE:    #include "/lib/kafka_water.glsl" after #defining WATER_R, WATER_G,
//         WATER_B and WATER_BRIGHTNESS in the including file (exact copies of
//         the lines in gbuffers_water.fsh; Iris only switches an option in
//         files that define it themselves). No #ifdefs in here, same reason.
// =====================================================================
#ifndef KAFKA_WATER_GLSL
#define KAFKA_WATER_GLSL

// Water colour for a given brightness pattern (0..1).
// Moved here unchanged from gbuffers_water.fsh (13 Dec): the ripple pattern
// of the water texture is kept as light and dark, the colour is fixed.
vec3 kafkaWaterColor(float ripple) {
	vec3 murk = vec3(WATER_R, WATER_G, WATER_B);
	return murk * WATER_BRIGHTNESS * (0.6 + 0.6 * ripple);
}

// How sure we are that a particle pixel is vanilla "water blue" (0..1).
// Iris can't tell which particle is which (there is no particle ID, only the
// texture), so this goes by colour instead. Water particles (splash, rain
// splash, bubbles, bubble pops, drips) are blue leaning towards cyan:
//   blue clearly above green  (b - g)  and  green at least as high as red.
// The second test keeps purple out (portal, dragon breath: red > green);
// the first keeps cyan out (soul fire, sculk: green ~ blue). Grey and white
// pixels fail both, so the white middle of a bubble stays white-ish.
// smoothstep instead of a hard cut, so pixels at the boundary don't flicker.
float kafkaWaterParticleAmount(vec3 c) {
	float blueOverGreen = c.b - c.g;
	float greenOverRed  = c.g - c.r;
	return smoothstep(0.04, 0.12, blueOverGreen) * smoothstep(-0.02, 0.04, greenOverRed);
}

#endif
