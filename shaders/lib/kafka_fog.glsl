// =====================================================================
// lib/kafka_fog.glsl
// AUTHOR: Claude-written, 15 Dec 2026. The fog and smog maths from
//         composite.fsh (13 Dec), moved here unchanged so gbuffers_water
//         can fog every piece of glass and water at its own distance.
// USE:    #include "/lib/kafka_fog.glsl" after declaring these uniforms:
//         far, cameraPosition, sunAngle, rainStrength.
//         The including file must #define FOG_EDGE_CURVE and SMOG_BLUE too (15 Dec),
//         and HAZE_STRENGTH and HAZE_DISTANCE (16 Dec).
//         The including file must also #define the FOG_* and SMOG_* options
//         itself and do its own #ifdef checks: Iris only switches an option
//         in .fsh/.vsh files that both define it and #ifdef it.
//         That's why there are no #ifdefs in this file.
// =====================================================================
#ifndef KAFKA_FOG_GLSL
#define KAFKA_FOG_GLSL

// Smog colour: one grey, bright by day, dark at night, a little darker in
// rain. sin(sunAngle) is the sun's height. Only call this with SMOG on.
// [Claude, 15 Dec] SMOG_BLUE (Korulein: fog and sky should share the sky's
// slight blue hue): takes a little red and half as much green out, so the grey
// leans blue. The blue channel is untouched, so it still equals the plain
// brightness (the underwater fog reads it for day/night).
// This one colour is now used for the sky *and* every fog, so they can't drift
// apart. Before, both added 10% of Minecraft's fogColor, but the sky pass and
// composite evidently got different fogColor values (measured 15 Dec: sky
// (168,170,173) vs fully fogged (175,175,175)).
vec3 kafkaSmogColor() {
	float sunHeight = sin(sunAngle * 6.2831853);
	float daylight  = smoothstep(-0.1, 0.15, sunHeight);
	vec3  tint      = vec3(1.0 - SMOG_BLUE, 1.0 - 0.5 * SMOG_BLUE, 1.0);
	return vec3(mix(SMOG_NIGHT, SMOG_DAY, daylight)) * tint * (1.0 - 0.3 * rainStrength);
}

// Distance fog. x is 0 at the camera and 1 at the render distance; squaring
// it keeps the fog thin nearby and thick far away (exponential falloff).
// dist = distance straight ahead of the camera, in blocks.
float kafkaDistanceFog(float dist) {
	float x = dist / far;
	return 1.0 - exp(-FOG_DENSITY * x * x);
}

// Edge-of-world fog. Chunks are loaded in columns around the player, so the
// world ends at a set *horizontal* distance. This fog reaches 100% a little
// before that, so cut-off buildings and bridges vanish into smog instead of
// ending in a hard line.
// [Claude, 15 Dec] FOG_EDGE_CURVE (Korulein's proposal): the 0..1 ramp is
// raised to this power. 1 = as before. Higher keeps it thin for longer and
// makes it climb steeply just before the solid point; it is still exactly 1
// (solid) at the end. Up to ~64 blocks the distance fog is usually the
// stronger of the two anyway, so this mostly shapes the last stretch.
float kafkaEdgeFog(vec3 worldPos) {
	float horizontal = length(worldPos.xz - cameraPosition.xz);
	float edgeEnd    = max(far - FOG_EDGE_MARGIN, 1.0);
	float ramp       = smoothstep(edgeEnd * FOG_EDGE_START, edgeEnd, horizontal);
	return pow(ramp, FOG_EDGE_CURVE);
}

// Tall things disappear into the smog layer above them. Height is measured
// from the bottom of the world (Y -64). START + THICKNESS is always above
// START, so the fade is well defined.
float kafkaSmogLayer(vec3 worldPos) {
	float height = worldPos.y + 64.0;
	return smoothstep(SMOG_LAYER_START, SMOG_LAYER_START + SMOG_LAYER_THICKNESS, height) * SMOG_LAYER_MAX;
}

// [Claude, 16 Dec] Haze (Korulein: shadows and detail stopped too abruptly, but
// more fog would overpower again). A second, light layer that starts right in
// front of you and builds up gently, but never goes solid: at most
// HAZE_STRENGTH of the way to the smog colour. HAZE_DISTANCE = blocks at which
// it reaches ~63% of that. The real fog still takes things to 100% at the end.
float kafkaHaze(float dist) {
	return HAZE_STRENGTH * (1.0 - exp(-dist / HAZE_DISTANCE));
}
// Fog and haze together: each covers part of what the other leaves visible.
float kafkaAddHaze(float fogAmount, float dist) {
	return 1.0 - (1.0 - fogAmount) * (1.0 - kafkaHaze(dist));
}

#endif
