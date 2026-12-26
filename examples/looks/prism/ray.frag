#version 430
#include "lab.glsl"
in vec3 energy;
in float dist;
out vec4 color;
void main() {
    float x = max(0., 1. - abs(dist));
    color = vec4(energy * x * x * x, 0.);
}
