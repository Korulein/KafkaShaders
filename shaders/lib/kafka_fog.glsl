// =====================================================================
// lib/kafka_fog.glsl
// AUTHOR: Claude-written, 15 Dec 2026. The fog and smog maths from
//         composite.fsh (13 Dec), moved here unchanged so gbuffers_water
//         can fog every piece of glass and water at its own distance.
// USE:    #include "/lib/kafka_fog.glsl" after declaring these uniforms:
//         far, cameraPosition, sunAngle, rainStrength.
//         The including file must also #define the FOG_* and SMOG_* options
//         itself and do its own #ifdef checks: Iris only switches an option
//         in .fsh/.vsh files that both define it and #ifdef it.
//         That's why there are no #ifdefs in this file.
// =====================================================================
#ifndef KAFKA_FOG_GLSL
#define KAFKA_FOG_GLSL

// Smog colour: one grey, bright by day, dark at night, a little darker in
// rain. sin(sunAngle) is the sun's height. Only call this with SMOG on.
vec3 kafkaSmogColor() {
	float sunHeight = sin(sunAngle * 6.2831853);
	float daylight  = smoothstep(-0.1, 0.15, sunHeight);
	return vec3(mix(SMOG_NIGHT, SMOG_DAY, daylight)) * (1.0 - 0.3 * rainStrength);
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
float kafkaEdgeFog(vec3 worldPos) {
	float horizontal = length(worldPos.xz - cameraPosition.xz);
	float edgeEnd    = max(far - FOG_EDGE_MARGIN, 1.0);
	return smoothstep(edgeEnd * FOG_EDGE_START, edgeEnd, horizontal);
}

// Tall things disappear into the smog layer above them. Height is measured
// from the bottom of the world (Y -64). START + THICKNESS is always above
// START, so the fade is well defined.
float kafkaSmogLayer(vec3 worldPos) {
	float height = worldPos.y + 64.0;
	return smoothstep(SMOG_LAYER_START, SMOG_LAYER_START + SMOG_LAYER_THICKNESS, height) * SMOG_LAYER_MAX;
}

#endif
