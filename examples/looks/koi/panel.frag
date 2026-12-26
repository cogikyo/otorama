#version 430
#include "lab.glsl"
#include "state.glsl"
in vec2 uv;
uniform sampler2D cells;
out vec4 color;
void main() {
    vec2 st = uv*screen/8.;
    vec4 mark = texture(cells,(floor(st)+.5)/vec2(480,270));
    float d = length(fract(st)-.5);
    float aa = 240./uSize.x;
    float core = 1.-smoothstep(.322-aa,.322+aa,d);
    vec2 p = (st*8.-pose[0].xy)/pose[0].z;
    float gleam = stroke[0].z*exp2(-2.34*dot(p,p));
    vec3 water = vec3(.00081,.00237,.0046) + core*vec3(.00031,.0013,.0019);
    water += (.4+core)*gleam*vec3(.001,.009,.016);
    vec3 lit=mark.rgb*(core+.019);
    if (mark.a>.001) {
        float dot4=length(fract(st*2.)-.5);
        float small=1.-smoothstep(.365-2.*aa,.365+2.*aa,dot4);
        if (uSize.x<=960.) small=.4;
        lit=mix(lit,texelFetch(cells,ivec2(st*2.),0).rgb*(small+.025),mark.a);
    }
    color = vec4(water + lit, .992);
}
