#version 430
#include "lab.glsl"
layout(std430) readonly buffer Hanger { vec4 hanger; float clearance; } layoutData;
flat out vec4 rect;
flat out float clearance;

void main() {
    rect = layoutData.hanger;
    clearance = layoutData.clearance;
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    vec2 pixel = rect.xy + corner * rect.zw;
    gl_Position = vec4((2.0 * pixel / uSize - 1.0) * vec2(1, -1), 0, 1);
}
