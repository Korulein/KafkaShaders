#version 330 compatibility

// =====================================================================
// composite.fsh
// AUTHOR: Claude-written (Claude, 29 Oct 2026) - pending Korulein's
//         review and explanation in the research log before merge.
// SPEC:   Written retroactively by Korulein after the 29 Oct demo.
// WHAT:   Depth-based block outlines + Korulein's original greyscale.
// REF:    LearnOpenGL "Depth testing" (linearising depth).
// =====================================================================

// ---- Options (Iris shows these in the shader options menu) ----------
#define OUTLINES                // Draw block outlines
#define OUTLINE_THICKNESS 2.0   // Line thickness in pixels [0.5 1.0 1.5 2.0 3.0]
#define OUTLINE_THRESHOLD 0.05  // Edge sensitivity: smaller = more lines [0.02 0.05 0.10 0.20]
#define OUTLINE_STRENGTH 1.0    // How dark the lines are [0.25 0.5 0.75 1.0]
#define GREYSCALE               // Korulein's original greyscale effect
#define SATURATION 0.6          // Saturation Scaling [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 ]

uniform sampler2D colortex0;   // the image drawn so far
uniform sampler2D depthtex0;   // depth of everything, translucents included
uniform mat4 gbufferProjectionInverse;
uniform float viewWidth;
uniform float viewHeight;

in vec2 texcoord;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

// Raw depth (0..1, non-linear) -> distance from the camera in blocks.
// Undoes the projection with its inverse matrix instead of the
// near/far formula, so it doesn't depend on which "far" value is right.
float linearDepth(vec2 uv) {
	float depth = texture(depthtex0, uv).r;
	vec4 ndc  = vec4(uv, depth, 1.0) * 2.0 - 1.0; // 0..1 -> -1..1
	vec4 view = gbufferProjectionInverse * ndc;
	return -view.z / view.w;  // view space looks down -z, so flip sign
}

void main() {
	color = texture(colortex0, texcoord);

#ifdef GREYSCALE
	float grey = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = mix(vec3(grey), color.rgb, SATURATION);
#endif

#ifdef OUTLINES
	vec2 px = OUTLINE_THICKNESS / vec2(viewWidth, viewHeight);
	float centre = linearDepth(texcoord);

	// Neighbours up, down, left, right.
	float n0 = linearDepth(texcoord + vec2( px.x, 0.0));
	float n1 = linearDepth(texcoord + vec2(-px.x, 0.0));
	float n2 = linearDepth(texcoord + vec2(0.0,  px.y));
	float n3 = linearDepth(texcoord + vec2(0.0, -px.y));

	// 1. Turn each depth into 1/depth ("r" for reciprocal)
	float rc = 1.0 / centre;
	float r0 = 1.0 / n3;   // right
	float r1 = 1.0 / n2;   // left
	float r2 = 1.0 / n0;   // up
	float r3 = 1.0 / n1;   // down

	// 2. left + right - 2 x centre, divided by rc to keep it relative
	float bendX = (r0 + r1 - 2.0 * rc) / rc;   // left-right pair
	float bendY = (r2 + r3 - 2.0 * rc) / rc;   // up-down pair

	// 3. Near side of an edge = strongly negative
	float bend = min(bendX, bendY);
		float edge = smoothstep(OUTLINE_THRESHOLD * 0.5, OUTLINE_THRESHOLD * 1.5, -bend);

	color.rgb = mix(color.rgb, vec3(0.0), edge * OUTLINE_STRENGTH);

	
#endif
}
