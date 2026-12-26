#version 430
#include "lab.glsl"
flat out vec2 origin;

void main() {
    origin = vec2(trunc((uSize.x - width) * 0.5) + offset_x, top);
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    vec2 pixel = origin + corner * max(vec2(width, height), 0.0);
    gl_Position = vec4((2.0 * pixel / uSize - 1.0) * vec2(1, -1), 0, 1);
}
