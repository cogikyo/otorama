#version 430
#include "lab.glsl"
in vec3 pigment;
in float sparkle;
in vec4 sprite;
in vec2 face;
out vec4 color;
void main() {
    vec2 q = (gl_PointCoord-.5)*sprite.x;
    float cut=dot(q,face);
    float shape=max(length(q),max(cut*1.37,-cut*1.08));
    float coverage=clamp(.5+(sprite.y-shape)/sprite.z,0.,1.);
    float bevel = 1.-1.08*dot(q/sprite.y,vec2(.763,.646));
    float glint=smoothstep(-.3,.7,cut)*smoothstep(.71,1.42,bevel);
    vec3 rgb = pigment*max(.12,bevel+sparkle*glint);
    color=vec4(rgb,1.)*coverage*sprite.w;
}
