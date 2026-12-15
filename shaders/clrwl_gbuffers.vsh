#version 330 compatibility

// [Claude, 15 Dec] Colorwheel program for Flywheel geometry: Create's trains,
// contraptions, gears, belts and other moving parts.
// Only Colorwheel loads files named clrwl_*; Iris ignores them, so the pack
// still works for players without Colorwheel.
//
// Colorwheel rewrites the vanilla inputs used here before compiling:
// ftransform(), gl_MultiTexCoord0 and gl_TextureMatrix[0] are swapped for
// Flywheel's own position and texture data. So this can stay the same
// shape as gbuffers_terrain.vsh.
// Colour and lighting are not passed on from here: clrwl_computeFragment()
// in the fragment shader gets them from Flywheel directly.

out vec2 texcoord;

void main() {
	gl_Position = ftransform();
	texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}
