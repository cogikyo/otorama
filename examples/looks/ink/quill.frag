#version 430
#include "light.glsl"
in vec2 local;
flat in vec4 pigment, span;
uniform sampler2D paper;
out vec4 color;

void main() {
    vec2 uv = gl_FragCoord.xy/vec2(1920,1080);
    vec4 tooth = texture(paper,uv)-.5;
    float tide = 1.;
    for(int i=0;i<uCount;i++){
        vec2 g = (abs(uv-uWindows[i].xy-.5*uWindows[i].zw)-.5*uWindows[i].zw)*vec2(3840,2160);
        float d = max(g.x,g.y);
        float run = (1.-smoothstep(0.,47.,length(g)))*max(0.,.5+2.5*tooth.a+tooth.z);
        d += 26.*run+tooth.x*6.;
        if(d < -.5 && uWindowInfo[i].y > .4) discard;
        tide *= .29+.71*smoothstep(0.,4.,d)+.66*(1.-smoothstep(5.,9.,abs(d-8.)));
    }
    tide=min(tide,2.8);
    float r = 1.-dot(local,local);
    if(span.w< -1.5){
        vec2 localPoint=local+.84;
        float height=length(localPoint);
        float v=1.-height+.87*tooth.w+.39*tooth.x+.33*tooth.z;
        float contact=smoothstep(-.12,.31,v)*smoothstep(-.16,.16,min(localPoint.x,localPoint.y));
        float rim=1.-smoothstep(.07,.36,v);
        color=pigment*contact*vec4(vec3(.67+rim*1.83),1.);
        return;
    }
    if(span.w<0.) {
        float halo=r+.14*tooth.z+.38*tooth.x+.38*tooth.w;
        float edge=smoothstep(-.1,.08,halo);
        float rim=1.-smoothstep(.02,.38,halo);
        color=vec4(pigment.rgb*edge*tide*(.67+2.4*rim),pigment.a*edge);
        return;
    }
    float modulate = 1.+tooth.w*.86+tooth.z*.53+tooth.x*.21;
    float contact = r+(.064+span.w*.14)*(tooth.w+tooth.y*2.+tooth.z);
    float bite = smoothstep(-.07,.19,contact)*(.56+.44*max(r,0.));
    float line = (.5+.5*sin(local.y*span.y*1.13+span.z));
    float drag = modulate-.55*span.w*line*line;
    color = vec4(pigment.rgb*max(0.,drag)*tide,pigment.a)*bite;
}
