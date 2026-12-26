#version 430
#include "lab.glsl"
uniform sampler2D pile;
in vec2 uv;
out vec4 color;
const vec2 size = vec2(3840,2160);
const vec2 key = vec2(-.763,.646);
float height(vec2 x) {
    float d = texture(pile, x).r;
    return 8.*log2(1.+d);
}
void main() {
    float h = height(uv);
    float a = height(uv+key*7./size);
    float b = height(uv-key*7./size);
    float slope = (b-a)/14.;
    float shade = 0.;
    for(int i=1;i<=11;++i) {
        float run = float(i)*5.;
        shade=max(shade,(height(uv+key*run/size)-h-run*.19)/(1.+.23*run));
    }
    float lamp = 1.-smoothstep(.0,1.,shade);
    float cover = 1.;
    for(int i=0; i<uCount; ++i) {
        vec2 halfSize = .5*uWindows[i].zw*size;
        vec2 q = (uv-uWindows[i].xy)*size-halfSize;
        vec2 d = abs(q)-halfSize;
        float gap = max(d.x,d.y);
        float opacity = uWindowInfo[i].y;
        cover *= mix(1.,smoothstep(-6.,1.,gap),opacity);
        vec2 offset = abs(q+key*13.)-halfSize;
        float mask = 1.-smoothstep(-6.,7.,max(offset.x,offset.y));
        lamp *= 1.-.78*opacity*mask;
    }
    float sunlight = lamp * max(0.,(.28+slope)*inversesqrt(1.+slope*slope));
    color=vec4(h, sunlight, lamp/(1.+texture(pile,uv).g*.16), cover);
}
