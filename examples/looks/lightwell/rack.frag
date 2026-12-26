#version 430
#include "lab.glsl"
#include "motor.glsl"
in vec2 uv;
out vec4 color;

void main() {
    float s = uv.x * 1.3 - .15;
    if (uv.y > .66) {
        float band = mix(10., 32., uv.x);
        vec2 level = textureLod(uGlide, vec2(band / 48., .5), 0.).rg;
        vec2 echo = textureLod(uHistory, vec2(band / 48., (uNowRow + 8.5) / 256.), 0.).ba;
        float peak = max(.31, drive.x);
        vec2 light = smoothstep(vec2(peak - .08), vec2(peak + .36), level);
        vec2 older = smoothstep(vec2(.39), vec2(.80), echo);
        color = vec4(light * light, older * older);
        return;
    }
    float theta = (uv.x - .5) * 6.283185;
    vec3 packet = vec3(0.);
    vec2 arc = vec2(0.);
    for (int i = 0; i < 4; i++) {
        vec4 wave = relays[i];
        float t = wave.x * 1.48;
        vec3 amp = wave.z * vec3(1. - wave.y, 1. + wave.y, 1.);
        vec3 d = s - vec3(1. - t, t, 1. - t);
        vec3 other = s - vec3(t, 1. - t, t);
        float w = .026 + t * .022;
        packet += amp * w * w *
                  mix(1. / (d * d + w * w), 1. / (other * other + w * w), 1. - smoothstep(-.5, .5, cam.z));
        float spark = cos(theta - 6.283185 * wave.w - 2.75 * t);
        float pulse = wave.z * pow(max(spark, 0.), 39.);
        arc += pulse * vec2(1., smoothstep(0., .12, t) * (1. - smoothstep(.65, 1., t)));
    }
    float key = .08 + .92 * pow(.5 + .5 * cos(theta * 2. - steer.x - .5), 8.);
    float sweep = pow(max(cos(theta + steer.x * 1.25 + steer.z * 1.8 + steer.y), 0.), 8.);
    color = uv.y < .33 ? vec4(packet, 0.) : vec4(arc, key, sweep);
}
