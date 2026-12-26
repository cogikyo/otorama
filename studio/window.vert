#version 430
uniform vec4 rect;
out vec2 uv;

void main() {
    uv = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    gl_Position = vec4(2.0 * (rect.xy + uv * rect.zw) - 1.0, 0, 1);
}
