#version 330 compatibility

// [Claude, 13 Dec] mc_Entity.x holds the block ID from block.properties.
in vec4 mc_Entity;

out vec2 lmcoord;
out vec2 texcoord;
out vec4 glcolor;
flat out float isWater;
out vec3 viewPos;   // [Claude, 15 Dec] position relative to the camera, for per-pane fog

void main() {
	gl_Position = ftransform();
	texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
	lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
	glcolor = gl_Color;
	isWater = (abs(mc_Entity.x - 10001.0) < 0.5) ? 1.0 : 0.0;
	viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;   // [Claude, 15 Dec]
}
