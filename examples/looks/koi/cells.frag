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
    float h = texture(water,uv).x;
    vec3 ripple = vec3(.12,.53,.94)*abs(h)*1.65 + vec3(.41,.84,.81)*max(0.,h)*h*18.;
    float fine=0.;
    for (int i=0;i<3;i++) {
        float r=distance(uv*screen,pose[i].xy)/pose[i].z;
        float weight=track[i].contact*(1.-smoothstep(26.,68.,track[i].width));
        fine=max(fine,weight*(1.-smoothstep(1.4,2.2,r)));
    }
    color.rgb += awake*(ripple + trail.rgb*mix(.127,.035,fine));
    color.a=fine;
}
