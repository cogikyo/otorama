#version 430
#include "light.glsl"
uniform sampler2D relief;
in vec2 uv;
out vec4 color;
void main() {
    vec4 r = texture(relief,uv);
    vec2 p = uv*vec2(3840.,2160.);
    float fleck = fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));
    float key = .68-.47*uv.x+.58*uv.y+.15*sin(dot(uv,vec2(6.,4.)));
    vec3 blue = vec3(.008,.011,.015);
    vec3 ground = blue * key * (.71+.58*fleck)*(.35+.65*r.z);
    vec3 drift = (vec3(.039,.043,.05) + r.g*vec3(.78,.68,.52))*(.42+1.16*fleck);
    color = vec4(mix(ground,drift,smoothstep(4.3,15.,r.r)*r.a),1.);
}
