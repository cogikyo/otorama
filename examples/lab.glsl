uniform float uTime, uDt, uLead, uAhead, uNowRow, uBuild, uDrop;
uniform int uStep, uKind, uCount;
uniform vec2 uSize;
uniform vec4 uPointer;
uniform vec3 uPointerInfo;
uniform vec4 uWindows[16];
uniform vec3 uWindowInfo[16], uAlbum[5];
uniform sampler2D uWave, uHistory, uBands, uGlide;

#ifdef OTORAMA_DRAW
uniform sampler2D uDetail;
uniform float uHit;
#endif
#ifdef OTORAMA_COMPUTE
layout(std430) buffer DrawCounts { uint uInstances[32]; };
#endif

vec4 heard(float pitch, float age) {
    return textureLod(uHistory, vec2(pitch, (uNowRow + 50.0 * age + 0.5) / 256.0), 0.0);
}
