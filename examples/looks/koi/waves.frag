#version 430
#include "lab.glsl"
#include "state.glsl"
in vec2 uv;
uniform sampler2D water;
out vec4 state;
void main() {
    vec2 old = texture(water,uv).xy;
    float h = old.x;
    float lap = textureOffset(water,uv,ivec2(1,0)).x
              + textureOffset(water,uv,ivec2(-1,0)).x
              + textureOffset(water,uv,ivec2(0,1)).x
              + textureOffset(water,uv,ivec2(0,-1)).x - 4.*h;
    float wall = 0.;
    for (int i = 0; i < uCount; i++) {
        vec2 d = abs(uv-uWindows[i].xy-uWindows[i].zw*.5)-uWindows[i].zw*.5;
        if (max(d.x,d.y)<0.) wall = max(wall, uWindowInfo[i].y);
    }
    float next = h + .983*(h-old.y)+.365*lap - .0008*h;
    float bump = 0.;
    for (int i = 0; i<3; i++) {
        vec2 d = (uv*vec2(3840,2160)-heads[i].xy)/21.;
        float r = dot(d,d);
        float impulse = exp2(-r*.72)*(1.-r*.5);
        bump += (uKind==0 ? heads[i].z : 0.)*impulse;
        next += .0021*heads[i].w*impulse;
    }
    float drag = .6*wall;
    next = (next+drag*old.y)/(1.+drag);
    vec2 heights = vec2(next,h)+bump*(1.-wall);
    state = awake>0. ? vec4(clamp(heights,-1.5,1.5),0.,0.) : vec4(0.);
}
