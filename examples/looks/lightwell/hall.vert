#version 430
#include "light.glsl"

#include "motor.glsl"
layout(std430) readonly buffer Forge { vec4 vertices[]; };
out vec3 pos;
out vec2 tex;
flat out vec3 surface;

mat2 rot(float a) { return mat2(cos(a), sin(a), -sin(a), cos(a)); }

void main() {
    const int idx[6] = int[6](0, 1, 2, 0, 2, 3);
    int a = 8 * (gl_VertexID / 6) + 2 * idx[gl_VertexID % 6];
    vec4 v = vertices[a], prop = vertices[a + 1];
    vec3 p = v.xyz, tag = prop.yzw;
    vec2 st = vec2(v.w, prop.x);
    pos = p;
    tex = st;
    surface = tag;
    if (tag.z == -3.0) pos.y += 0.17 * (0.72 - open);
    if (tag.z >= -1.0) {
        if (tag.z >= 0.0) {
            pos.xy = rot(-vane[clamp(int(tag.z), 0, 13)] * 1.24) * (pos.xy - vec2(3.06, 0)) + vec2(3.06, 0);
            pos.xy = rot(phase + tag.z * 6.283185 / 14.0) * pos.xy;
            pos.z += -0.08 + 0.2 * p.y;
        }
        pos = vec3(1.34 + pos.x, 0.35 + 0.7 * pos.y + 0.095 * pos.x, 3.8 + pos.z + 0.27 * pos.y);
    }
    float w = 2. + pos.z;
    gl_Position =
        vec4(2. * pos.xy * vec2(uSize.y / uSize.x, 1.) - vec2(.216, .14) * w, 1.21 * pos.z - 1.6, w);
    if (uKind == 1) {
        w = lamp.z - pos.z;
        gl_Position = vec4((pos.xy - lamp.xy) * 0.84, 1.05 * w - 0.41, w);
    }
}
