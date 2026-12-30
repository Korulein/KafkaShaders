#version 330 compatibility

// =====================================================================
// gbuffers_weather.fsh (rain and snow)
// AUTHOR: Base from the Iris base pack. 30 Dec 2026, Claude-written (rain
//         colour fix): rain and snow get their own layer and their own fog.
// WHY:    Rain doesn't write depth. Drawn into the image (colortex0), every
//         drop was treated by composite as part of whatever is behind it:
//         sky pixels kept only SMOG_SHOW_THROUGH of it (whitish), far terrain
//         fogged it away, and the water layer was laid over it (brown).
//         Now it goes into colortex5, fogged here at its own distance, and
//         composite lays that over the finished scene.
// =====================================================================

// Exact copies of the fog/smog options in composite.fsh.
// Iris switches an option in every file that defines it, but only if the
// defaults match exactly, so change these together with composite.fsh.
#define FOG                     // Distance fog
#define FOG_DENSITY 4.0         // How thick the fog gets towards the render distance [1.0 2.0 4.0 8.0 16.0]
#define FOG_EDGE                // Hide the edge of the loaded world
#define FOG_EDGE_START 0.5      // Where the edge fog starts, as a share of the render distance [0.3 0.4 0.5 0.6 0.7 0.8]
#define FOG_EDGE_MARGIN 32.0    // Blocks before the render distance where the edge fog is solid [0.0 8.0 16.0 24.0 32.0 48.0 64.0]
#define FOG_EDGE_CURVE 1.0     // How sharply the edge fog closes in at the end: 1 = even, higher = stays thin longer, then solid at the end [1.0 1.5 2.0 2.5 3.0 4.0]
#define HAZE_STRENGTH 0.3        // Light haze close by that never goes solid: 0 = off [0.0 0.1 0.2 0.3 0.4 0.5 0.6]
#define HAZE_DISTANCE 24.0       // Blocks over which the haze builds up [8.0 12.0 16.0 24.0 32.0 48.0]
#define SMOG                    // Grey smog sky day and night; fog takes the same colour
#define SMOG_DAY 0.7            // Smog brightness by day [0.4 0.5 0.6 0.65 0.7 0.8]
#define SMOG_NIGHT 0.06         // Smog brightness at night [0.0 0.03 0.06 0.1 0.15]
#define SMOG_BLUE 0.05          // Blue hue of the smog sky and fog: 0 = neutral grey [0.0 0.02 0.04 0.05 0.06 0.08 0.10 0.15]
#define SMOG_LAYER              // Tall things fade into the smog
#define SMOG_LAYER_START 128.0  // Where the layer starts, in blocks above the bottom of the world (Y -64) [0.0 4.0 8.0 12.0 16.0 20.0 24.0 28.0 32.0 36.0 40.0 44.0 48.0 52.0 56.0 60.0 64.0 68.0 72.0 76.0 80.0 84.0 88.0 92.0 96.0 100.0 104.0 108.0 112.0 116.0 120.0 124.0 128.0 132.0 136.0 140.0 144.0 148.0 152.0 156.0 160.0 164.0 168.0 172.0 176.0 180.0 184.0 188.0 192.0 196.0 200.0 204.0 208.0 212.0 216.0 220.0 224.0 228.0 232.0 236.0 240.0 244.0 248.0 252.0 256.0 260.0 264.0 268.0 272.0 276.0 280.0 284.0 288.0 292.0 296.0 300.0 304.0 308.0 312.0 316.0 320.0]
#define SMOG_LAYER_THICKNESS 128.0 // Blocks from the start of the layer to full thickness [8.0 16.0 24.0 32.0 48.0 64.0 96.0 128.0 192.0 256.0]
#define SMOG_LAYER_MAX 1.0      // How thick the layer gets at most [0.25 0.5 0.6 0.7 0.8 0.9 1.0]

uniform sampler2D lightmap;
uniform sampler2D gtexture;

uniform float alphaTestRef = 0.1;

// For the fog (lib/kafka_fog.glsl needs the first four).
uniform float far;
uniform vec3 cameraPosition;
uniform float sunAngle;
uniform float rainStrength;
uniform vec3 fogColor;
uniform mat4 gbufferModelViewInverse;

in vec2 lmcoord;
in vec2 texcoord;
in vec4 glcolor;
in vec3 viewPos;

#include "/lib/kafka_fog.glsl"

/* RENDERTARGETS: 5 */
layout(location = 0) out vec4 color;   // -> colortex5, blended as set in shaders.properties

void main() {
	color = texture(gtexture, texcoord) * glcolor;
	color *= texture(lightmap, lmcoord);
	if (color.a < alphaTestRef) {
		discard;
	}

	// Fog this drop or flake at its own distance, exactly like a pane of glass
	// (gbuffers_water). Rain is only drawn up to about 10 blocks away, so this
	// is mostly the light haze, plus the smog layer when you are high up.
	vec3  worldPos  = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
	float dist      = -viewPos.z;
	float fogAmount = 0.0;
#ifdef FOG
	fogAmount = kafkaDistanceFog(dist);
#endif
#ifdef FOG_EDGE
	fogAmount = max(fogAmount, kafkaEdgeFog(worldPos));
#endif
	vec3 farColor = fogColor;
#ifdef SMOG
	farColor = kafkaSmogColor();
#endif
// Two plain #ifdefs, see composite.fsh.
#ifdef SMOG
#ifdef SMOG_LAYER
	fogAmount = max(fogAmount, kafkaSmogLayer(worldPos));
#endif
#endif
	fogAmount = kafkaAddHaze(fogAmount, dist);
	color.rgb = mix(color.rgb, farColor, fogAmount);
}
