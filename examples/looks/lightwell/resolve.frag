#version 430
#include "light.glsl"

in vec2 uv;
uniform sampler2D scene;
uniform sampler2D cone;
#include "motor.glsl"
out vec4 color;

void main() {
    vec4 here = texelFetch(scene, ivec2(gl_FragCoord.xy), 0);
    if (here.a == 0.) {
        color = vec4(0., 0., 0., activeLight);
        return;
    }
    vec4 l = textureOffset(scene, uv, ivec2(-1, 0)), r = textureOffset(scene, uv, ivec2(1, 0));
    vec4 b = textureOffset(scene, uv, ivec2(0, -1)), t = textureOffset(scene, uv, ivec2(0, 1));
    vec4 dz = here.a - vec4(l.a, r.a, b.a, t.a);
    float shade = dot(vec4(.25), smoothstep(.008, .08, dz) * (1. - smoothstep(.45, 1.8, dz)));
    vec3 c = here.rgb * .56 + (l.rgb + r.rgb + b.rgb + t.rgb) * .11;
    vec2 h = 3. / uSize;
    vec3 haze = (texture(cone, uv + h).rgb + texture(cone, uv - h).rgb +
                 texture(cone, uv + vec2(h.x, -h.y)).rgb + texture(cone, uv + vec2(-h.x, h.y)).rgb) *
                0.25;
    c = c * (1.0 - shade * 0.74) + haze;
    color = vec4(c * activeLight * activeLight, activeLight);
}
