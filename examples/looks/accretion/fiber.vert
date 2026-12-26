#version 430
#include "lab.glsl"
#define FIBER
#include "sprite.glsl"
#include "orbit.glsl"

void main() {
    Sprite star;
    bool soft;
    expose(gl_InstanceID, true, float(gl_VertexID / 2) / 320., star, soft);
    drawSprite(star, true);
}
