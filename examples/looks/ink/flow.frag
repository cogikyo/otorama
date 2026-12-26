#version 430
#include "light.glsl"
in vec2 uv;
uniform sampler2D wet, dry, paper;
#include "paper.glsl"
layout(location=0) out vec4 wash;
layout(location=1) out vec4 stain;

void main() {
    if(turnPage>0. && fold(uv)<0.){
        wash=vec4(0.);
        stain=vec4(0.);
        return;
    }
    vec4 drop = texture(wet,uv);
    vec4 base = texture(dry,uv);
    vec2 side = min(uv,1.-uv)*vec2(3840.,2160.);
    float edge = min(side.x,side.y);
    float lifting = lift*(1.+3.8*(1.-smoothstep(120.,336.,edge)));
    stain = max(vec4(0),base*(1.-.00175*lifting)-.00018*lifting);
    float retain = 1.;
    if(blot>0. && covered<=.31){
        vec2 grain = texture(paper,uv).zw-.5;
        float contact = smoothstep(0.,.14,.85-blot-.00048*min(edge,125.)+.25*grain.y);
        float soak = mix(1.,absorb*smoothstep(.41,.67,blot),smoothstep(144.,398.,edge));
        retain -= (.18+.14*grain.x)*contact*soak;
        stain *= retain;
    }
    vec2 stepSize = 1./vec2(1920,1080);
    vec4 l = texture(wet,uv-vec2(stepSize.x,0.));
    vec4 r = texture(wet,uv+vec2(stepSize.x,0.));
    vec4 b = texture(wet,uv-vec2(0.,stepSize.y));
    vec4 t = texture(wet,uv+vec2(0.,stepSize.y));
    float flood = max(max(l.a,r.a),max(b.a,t.a));
    if(flood+drop.a<.001){
        stain.rgb += drop.rgb*retain;
        wash=vec4(0);
        return;
    }
    vec4 tooth = texture(paper,uv)-.5;
    vec2 delta = (tooth.xy*.62+vec2(l.a-r.a,b.a-t.a)*2.)*drop.a;
    vec4 dragged = texture(wet,uv-delta*stepSize);
    vec4 avg = (l+r+t+b)*.25;
    float pore = max(.02,.32+tooth.z*.42+tooth.w*.39);
    float wetness = max(drop.a,flood);
    vec4 carried = mix(mix(drop,dragged,.48),avg,pore*min(1.,wetness*1.7));
    for(int i=0;i<uCount;i++){
        vec2 g = (abs(uv-uWindows[i].xy-.5*uWindows[i].zw)-.5*uWindows[i].zw)*vec2(3840,2160);
        if(max(g.x,g.y)<0. && uWindowInfo[i].y > .4) carried = drop;
    }
    carried *= retain;
    float front = max(0.,flood-drop.a);
    float evap = .0085*(1.+.68*tooth.z);
    float transfer = min(1.,evap/max(carried.a,.0001));
    vec3 fixedPigment = carried.rgb*transfer;
    float rim = min(1.,front*4.+abs(avg.a-drop.a)*2.);
    stain.rgb += fixedPigment;
    stain.a = min(1.,stain.a+rim*transfer*.82);
    wash=vec4(carried.rgb-fixedPigment,max(0.,carried.a-evap));
}
