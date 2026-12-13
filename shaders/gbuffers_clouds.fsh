#version 330 compatibility

// 13 Dec 2026, Claude-written: clouds are removed. The smog sky in
// composite replaces them, and vanilla clouds showed seams (light grid
// lines) wherever fog did not cover them. Every cloud pixel is discarded.

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 color;

void main() {
	discard;
}
