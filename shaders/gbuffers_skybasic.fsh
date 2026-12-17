#version 330 compatibility

// [Claude, 15 Dec] v7: with SMOG on, the sky dome is drawn black, so only the
// sun, moon and stars are left in the image; composite paints the smog colour
// under them. (v4 drew it in fogColor, but the sky pass and composite got
// different fogColor values, so sky and fog still didn't match.)
// Older note, v4: with SMOG on, the sky dome is drawn in the plain
// fog colour instead of vanilla's blue gradient. composite turns this into
// "90% smog + 10% of this", and fully fogged terrain uses exactly the same mix,
// so far buildings now melt into the sky instead of standing in front of it as
// pale flat shapes (measured in a screenshot before this change: sky
// (166,168,172), slightly blue; fully fogged terrain (171,171,171), neutral).
// Stars, sun and moon are not affected.
// Exact copy of the option in composite.fsh.
#define SMOG                    // Grey smog sky day and night; fog takes the same colour

uniform int renderStage;
uniform float viewHeight;
uniform float viewWidth;
uniform mat4 gbufferModelView;
uniform mat4 gbufferProjectionInverse;
uniform vec3 fogColor;
uniform vec3 skyColor;

in vec4 glcolor;

float fogify(float x, float w) {
	return w / (x * x + w);
}

vec3 calcSkyColor(vec3 pos) {
#ifdef SMOG
	return vec3(0.0);   // [Claude, 15 Dec] see top of file
#else
	float upDot = dot(pos, gbufferModelView[1].xyz); //not much, what's up with you?
	return mix(skyColor, fogColor, fogify(max(upDot, 0.0), 0.25));
#endif
}

vec3 screenToView(vec3 screenPos) {
	vec4 ndcPos = vec4(screenPos, 1.0) * 2.0 - 1.0;
	vec4 tmp = gbufferProjectionInverse * ndcPos;
	return tmp.xyz / tmp.w;
}

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	if (renderStage == MC_RENDER_STAGE_STARS) {
		color = glcolor;
	} else {
		vec3 pos = screenToView(vec3(gl_FragCoord.xy / vec2(viewWidth, viewHeight), 1.0));
		color = vec4(calcSkyColor(normalize(pos)), 1.0);
	}
}
