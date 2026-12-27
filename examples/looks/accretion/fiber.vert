#version 430
#include "lab.glsl"
#define FIBER
#include "sprite.glsl"
#include "orbit.glsl"

void main() {
    Sprite star;
    bool soft;
    int sampleIndex = (gl_InstanceID / 216) * 20 + gl_VertexID / 2;
    expose(gl_InstanceID % 216, true, float(sampleIndex) / 320., star, soft);
    drawSprite(star, true);
}
