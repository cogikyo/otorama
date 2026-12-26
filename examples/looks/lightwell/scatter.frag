#version 430
#include "light.glsl"
uniform sampler2D scene;
uniform sampler2DShadow shadow;
#include "motor.glsl"
in vec2 uv;
out vec4 color;

void main() {
    float stop = min(texture(scene, uv).a, lamp.z - 0.205);
    if (stop <= 0. || open < .03) {
        color = vec4(0.);
        return;
    }
    float jitter = fract(52.982 * fract(dot(gl_FragCoord.xy, vec2(0.06711, 0.005837))));
    vec2 ray = (uv - vec2(0.392, 0.43)) * vec2(uSize.x / uSize.y, 1);
    float light = 0.0;
    for (int i = 0; i < 12; i++) {
        float z = (float(i) + jitter) * stop / 12.;
        vec3 l = lamp - vec3(ray * (z + 2.), z);
        vec3 q = vec3(0.5 - 0.42 * l.xy / l.z, 1.025 - 0.205 / l.z);
        float fade = 1. - smoothstep(0.36, 0.5, max(abs(q.x - .5), abs(q.y - .5)));
        light += texture(shadow, q) * fade / (0.36 + dot(l, l));
    }
    color = vec4((amber + vec3(0., .06, .011)) * light * stop * .02166 * open * open, 1);
}
