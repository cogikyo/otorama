#version 430
#include "lab.glsl"
#include "sprite.glsl"

void main() {
    int id = uKind == 0 ? gl_InstanceID : limit - 1 - gl_InstanceID;
    drawSprite(Sprite(axes[id], tints[id]), false);
}
