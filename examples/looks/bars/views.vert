#version 430
#include "lab.glsl"
flat out int view;
flat out vec4 rect;
flat out vec3 tint;
flat out float gradient, tip, reach;
flat out float scale;

void main() {
    view = gl_InstanceID;
    scale = uSize.y / 2160.0;
    if (view == 0) {
        rect = vec4(left_inset, left_top, left_width, left_height) * scale;
        tint = left_color;
    } else if (view == 1) {
        rect = vec4(right_inset, right_top, right_width, right_height) * scale;
        rect.x = uSize.x - rect.x - rect.z;
        tint = right_color;
    } else {
        vec2 center = vec2(ring_center_x, ring_center_y);
        rect = vec4(center - ring_outer_radius, vec2(2.0 * ring_outer_radius)) * scale;
        tint = ring_color;
    }
    gradient = vec3(left_gradient, right_gradient, ring_gradient)[view];
    tip = vec3(left_tip, right_tip, ring_tip)[view];
    reach = clamp(vec3(left_reach, right_reach, ring_reach)[view], 0.0, 1.0);
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    vec2 pixel = rect.xy + corner * max(rect.zw, 0.0);
    if (vec3(show_left, show_right, show_ring)[view] < 0.5) pixel = vec2(0.0);
    gl_Position = vec4((2.0 * pixel / uSize - 1.0) * vec2(1, -1), 0, 1);
}
