#version 430
#include "light.glsl"
uniform sampler2D plate;
#include "state.glsl"
out vec2 p;
flat out vec4 grain;

vec4 rand(uint i) {
    uvec4 v = uvec4(i) * uvec4(24593u, 12289u, 6091u, 20743u) + 461339u;
    v = (v ^ (v >> 15)) * 21939833u;
    v = (v ^ (v >> 11)) * 424379u;
    return vec4(v ^ (v >> 19)) / 4294967296.;
}

void main() {
    vec4 seed = rand(uint(gl_InstanceID));
    vec2 uv = fract(seed.xy + phase * vec2(.004, .002) * (seed.w + .35) +
                    .018 * vec2(cos(.48 * phase + seed.w * 21.), sin(phase * .36 + seed.z * 18.)));
    vec3 fog = textureLod(plate, uv, 0.).rgb * .5;
    vec2 delta = vec2(.0009, .0018);
    fog += (textureLod(plate, uv + delta, 0.).rgb + textureLod(plate, uv - delta, 0.).rgb) * .25;
    if (fog == vec3(0.) || activeGain == 0.) {
        gl_Position = vec4(2., 2., 0., 1.);
        return;
    }
    float focus = pow(seed.z, 7.);
    float size = 1.8 + 1.4 * seed.w + focus * 21.;
    p = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2. - 1.;
    grain = vec4(activeGain * (fog * .28 + .28 * sqrt(fog)) * (.08 + 16. * pow(seed.w, 14.)) /
                     (1. + 52. * focus),
                 focus);
    gl_Position = vec4(uv * 2. - 1. + p * 2. * size / uSize * (uSize.y / 2160.), 0., 1.);
}
