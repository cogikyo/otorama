#version 430
#include "lab.glsl"
#include "state.glsl"
in vec2 uv;
out vec4 color;
uniform sampler2D haze;

vec3 cell(vec2 p) {
    uvec2 i = uvec2(ivec2(floor(p)));
    uint h = i.x * 78250913u + i.y * 628013u;
    h = (h ^ (h >> 16)) * 1081364017u;
    h = (h ^ (h >> 13)) * 87161u;
    return vec3(h & 1023u, h >> 10 & 1023u, h >> 20) / vec3(1024., 1024., 4096.);
}

void main() {
    vec2 d = (uv - centre) * uSize / uSize.y;
    vec2 p = mat2(cos(bank), -sin(bank), sin(bank), cos(bank)) * d;
    float r = length(d);
    float z = r - hole;
    float side = p.x / (r + 0.001);
    float core = smoothstep(-0.001, 0.001, z);
    vec3 light = vec3(0.0010, 0.00146, 0.00345);
    vec2 pos = uv * uSize / uSize.y * 66.;
    vec3 n = cell(pos);
    vec2 m = (fract(pos) - 0.1 - 0.8 * n.xy) * 27.;
    float star = exp2(-1.2 * dot(m, m)) * pow(n.z, 14.);
    light += vec3(0.24, 0.38, 0.64) * star;
    light += vec3(0.001, 0.004, 0.008) * exp2(-abs(p.y) * 4. / incline - abs(p.x) * 0.86);
    float fall = max(0., z);
    float corona = (0.01 + 0.015 * side * side) * exp2(-fall * 80.);
    float edge = 0.76 * exp2(-abs(z) * 1780.);
    edge *= smoothstep(-0.075, 0.012, p.y) + smoothstep(0.095, 0.21, -p.y) * 0.28;
    light += vec3(1., 0.454, 0.203) * (corona + edge) * (1.07 - 0.87 * side);
    color = vec4(light * core + texture(haze, uv).rgb, 1.);
}
