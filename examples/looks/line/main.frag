#version 430
#include "lab.glsl"
in vec2 uv;
out vec4 color;

void main() {
    float h = texture(uGlide, vec2(uv.x, .5)).r;
    float light = h * exp(-180. * abs(uv.y - .15 - .5 * h));
    color = vec4(vec3(.3, .8, 3.) * light, 0.);
}
