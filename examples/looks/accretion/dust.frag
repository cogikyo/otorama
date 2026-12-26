#version 430
#include "lab.glsl"
in vec2 local;
flat in vec3 light;
flat in float span;
out vec4 color;

void main() {
    vec2 k = vec2(max(0., abs(local.x) - span), local.y);
    float weight = exp2(-1.62 * dot(k, k));
    color = vec4(light * weight, 0.);
}
