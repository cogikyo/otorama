#version 430
#include "light.glsl"
#include "plate.glsl"
#include "air.glsl"
#include "signal.glsl"
uniform sampler2D relief;
out vec3 pigment;
out float sparkle;
out vec4 sprite;
out vec2 face;
void main() {
    uint id=uKind==0 ? uint(gl_VertexID) : flight[gl_InstanceID];
    Grain grain = g[id];
    if((uKind==0 && grain.pos.z>0.) || grain.pos.w<.05) {
        gl_Position=vec4(0.,0.,2.,1.);
        gl_PointSize=1.;
        return;
    }
    vec2 uv = grain.pos.xy / vec2(3840.,2160.);
    vec4 light = texture(relief,uv);
    float z = grain.pos.z;
    float near = smoothstep(0.,104.,z);
    vec2 screen = uv*2.-1.;
    float radius = grain.pos.w*(1.+near*.61);
    float blur = 2.3*near*near;
    float amount=light.a;
    gl_Position=vec4(screen,amount<.02 ? 2.:0.,1.);
    radius*=uSize.y/2160.;
    blur=1.+blur*uSize.y/2160.;
    gl_PointSize = 2.*radius + blur;
    sprite=vec4(gl_PointSize,radius,blur,amount);
    float roll=grain.facet.y*6.283185 + z*.024;
    face=vec2(cos(roll),sin(roll));
    float speed=length(grain.vel.xy);
    float run=smoothstep(42.,520.,speed);
    float facet=smoothstep(-.53,.69,dot(face,vec2(-.763,.646)));
    float rim=smoothstep(.16,.62,light.g);
    float hue=.04+(.13+.43*run+.31*near)*(.11+.89*facet)+.16*rim*facet;
    vec3 tint=id%40u==0u ? colorant*1.52 : mix(vec3(1.,.926,.794),colorant,min(1.,hue));
    float key=1.09-.41*uv.x+.22*uv.y;
    pigment=tint*grain.facet.x*key*(vec3(.055,.082,.148) + 2.57*mix(light.g,.68,near));
    sparkle=8.*pow(grain.facet.y,10.)*mix(.45+.55*light.b,1.,near);
    if(grain.vel.w>0.) {
        float side=dot(grain.pos.xy,vec2(.007,.009));
        float brush=dot(lampPhase,vec2(cos(side),sin(side)));
        float glow=.31+.31*brush+.28*spectrum.x+.21*spectrum.z;
        vec3 hue=mix(vec3(1.,.94,.82),colorant,glow*(.29+.55*facet));
        if(id%40u==0u) hue=colorant;
        pigment=hue*(.8+.2*grain.facet.x)*key*(vec3(.058,.075,.111)+(1.58+.38*brush)*light.g);
        sparkle*=.38;
    }
}
