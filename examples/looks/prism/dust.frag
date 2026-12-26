#version 430
#include "lab.glsl"
in vec2 p;
flat in vec4 grain;
out vec4 color;
void main() {
    float d = dot(p, p);
    color = vec4(grain.rgb * (1. - smoothstep(.08, .94, d)) * (1. + 4. * d * grain.w), 0.);
}
