#version 330 compatibility

uniform mat4 gbufferModelViewInverse;   // [Claude, 15 Dec, bug fixes]

out vec2 lmcoord;
out vec2 texcoord;
out vec4 glcolor;
// [Claude, 15 Dec, bug fixes] For spotting Wakes' wake textures and fogging
// them (see the .fsh): position relative to the camera, and the surface
// direction in world space (y = 1 for a surface facing straight up).
out vec3 viewPos;
out vec3 worldNormal;

void main() {
	gl_Position = ftransform();
	texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
	lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
	glcolor = gl_Color;
	viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
	worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}
