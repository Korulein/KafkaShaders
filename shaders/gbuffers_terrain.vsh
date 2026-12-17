#version 330 compatibility

uniform mat4 gbufferModelViewInverse;   // [Claude, 15 Dec] shadows

out vec2 lmcoord;
out vec2 texcoord;
out vec4 glcolor;
out vec3 viewPos;       // [Claude, 15 Dec] shadows: position relative to the camera
out vec3 worldNormal;   // [Claude, 15 Dec] shadows: surface direction in the world

void main() {
	gl_Position = ftransform();
	texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
	lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
	glcolor = gl_Color;
	viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
	worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}