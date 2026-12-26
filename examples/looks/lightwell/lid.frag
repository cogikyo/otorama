#version 430
#include "light.glsl"
uniform sampler2D scene;
#include "motor.glsl"
in vec2 sampleAt;
in float offset;
flat in vec2 profile;
out vec4 color;

void main() {
    vec3 reflected = texture(scene, sampleAt).rgb;
    float x = offset / profile.x;
    float edge = smoothstep(0.65, 0.92, x);
    vec3 steel = vec3(0.001, 0.002, 0.004) + reflected * (0.08 + 0.61 * edge);
    float cover = 1. - smoothstep(profile.x - 0.7, profile.x + 0.4, offset);
    float amount = profile.y * activeLight;
    float occlusion = 0.53 * exp(-max(offset - profile.x, 0.) * 0.18);
    color = vec4(steel * cover * amount * activeLight, mix(occlusion, 1., cover) * amount);
}
