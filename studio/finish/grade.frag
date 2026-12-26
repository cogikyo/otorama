#version 430
#include "light.glsl"
in vec2 uv;
uniform sampler2D src, bloom;
uniform float gain;
uniform bool srgb;
out vec4 color;

float noise(uvec2 p) {
    uint n = p.x * 1973u + p.y * 9277u;
    n = (n << 13u) ^ n;
    n = n * (n * n * 15731u + 789221u) + 1376312589u;
    return float(n & 0x7fffffffu) / 2147483647.0;
}

void main() {
    vec4 layer = texture(src, uv);
    if (srgb) {
        color = layer;
        return;
    }
    vec3 light = max(layer.rgb, 0.0);
    if (gain > 0.0) light += texture(bloom, uv).rgb * gain;
    float m = max(light.r, max(light.g, light.b));
    vec3 c = mix(light / (1.0 + m), vec3(m / (1.0 + m)), 0.6 * smoothstep(1.5, 8.0, m));
    uvec2 px = uvec2(gl_FragCoord.xy);
    float grain = noise(px) + noise(px + 911u) - 1.0;
    color = vec4(enc(c) + (m > 0.0 ? grain / 255.0 : 0.0), layer.a);
}
