#version 330 compatibility

// [Claude, 15 Dec] Shadow pass: the world as seen from the sun (or moon).
// Only runs when Shadows is on (shaders.properties switches it off otherwise).

in vec4 mc_Entity;   // block ID from block.properties

out vec2 texcoord;
out vec4 glcolor;
flat out float isWater;

void main() {
	gl_Position = ftransform();
	texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
	glcolor = gl_Color;
	isWater = (abs(mc_Entity.x - 10001.0) < 0.5) ? 1.0 : 0.0;
}
