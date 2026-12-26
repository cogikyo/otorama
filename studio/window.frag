#version 430
uniform vec2 size;
uniform vec4 rect;
uniform float fade, focus;
uniform sampler2D skin;
in vec2 uv;
out vec4 color;

void main() {
    vec2 halfSize = rect.zw * size * 0.5;
    float r = 4.0 * size.y / 2160.0;
    vec2 q = abs(uv * 2.0 - 1.0) * halfSize - halfSize + r;
    float d = r - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0);
    float a = fade * smoothstep(-0.5, 0.5, d) * (0.945 + 0.035 * focus);
    vec3 edge = mix(vec3(.19, .21, .31), vec3(.39, .50, .93), focus);
    vec3 col = texture(skin, uv).rgb;
    color = vec4(mix(edge, col, smoothstep(0.5*r-0.5, 0.5*r+0.5, d)) * a, a);
}
