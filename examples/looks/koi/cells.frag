#version 430
#include "lab.glsl"
#include "state.glsl"
in vec2 uv;
uniform sampler2D sheet;
uniform sampler2D last;
uniform sampler2D water;
layout(location=0) out vec4 color;
layout(location=1) out vec4 ember;
void main() {
    color = texture(sheet,uv);
    vec4 trail = texture(last,uv);
    ember = mix(trail,color,.12);
    vec3 wake=mix(trail.rgb*exp(-uDt/1.12),min(color.rgb,vec3(2.)),.21*color.a);
    ember.rgb=awake>0. ? mix(ember.rgb,wake,shoal) : vec3(0.);
    float h = clamp(texture(water,uv).x*(1.+1.35*shoal),-.32,.32);
    vec3 ripple = vec3(.12,.53,.94)*abs(h)*1.65 + vec3(.41,.84,.81)*max(0.,h)*h*18.;
    float fine=0.;
    for (int i=0;i<(shoal>0. ? 6 : 3);i++) {
        float r=distance(uv*screen,pose[i].xy)/pose[i].z;
        float weight=track[i].contact*(1.-smoothstep(26.,68.,track[i].width));
        if (i>=3) weight*=shoal;
        fine=max(fine,weight*(1.-smoothstep(1.4,2.2,r)));
    }
    float grain=fract(52.982*fract(dot(floor(uv*screen/8.),vec2(.06711,.00584))));
    float light=mix(mix(.127,.035,fine),(.033+.35*grain*grain)*(1.-.79*fine),shoal);
    color.rgb += awake*(ripple+trail.rgb*light);
    color.a=fine;
}
