#version 430
#include "lab.glsl"
#include "trace.glsl"

struct Bundle {
    vec4 root;
    vec4 body;
    vec4 tip;
};
layout(std430) readonly buffer Hairs {
    Bundle fibers[2112];
};

out vec2 local;
flat out vec4 pigment;
flat out vec4 span;

uint stream;
float dice() {
    stream=stream*747796405u+2891336453u;
    uint v=((stream>>((stream>>28u)+4u))^stream)*277803737u;
    return float((v>>22u)^v)/4294967296.;
}
float normal() {
    float x=dice();
    return sqrt(-2.*log(max(x,.00001)))*cos(6.283185*dice());
}
vec2 axis(float a) { return vec2(cos(a),sin(a)); }
vec2 crosswise(vec2 x) { return vec2(-x.y,x.x); }

vec2 tip(Bundle hair,vec4 pt,vec4 motion) {
    float phase=hair.root.z+hair.body.x*motion.x;
    float along=hair.tip.x+.1*cos(phase);
    float across=hair.root.x+hair.root.w*sin(.62*phase)+.016*sin(3.*phase);
    vec2 ax=axis(pt.w);
    return pt.xy+pt.z*along*ax+(pt.z*across+motion.w)*crosswise(ax);
}

void main(){
    gl_Position=vec4(-2.,-2.,0.,1.);
    int row=gl_InstanceID/80;
    int i=gl_InstanceID%80;
    int k=row*5;
    Stamp s=Stamp(pen[k],pen[k+1],pen[k+2],pen[k+3],pen[k+4]);
    vec2 p=s.point.xy;
    vec2 dir=axis(s.point.w);
    float w=s.point.z;
    float skip=s.motion.z;
    float theta=0.;
    vec2 radius;
    if(s.tone.w<-1.){
        if(i!=0) return;
        float phase=s.motion.x;
        vec2 corner=s.point.zw;
        float scale=pow(max(phase,0.),.72);
        radius=corner*(38.+155.*s.motion.zw/(s.motion.zw+1.26))*scale;
        dir=vec2(1.,0.);
        p+=radius*.84;
        skip=-2.;
        theta=phase;
        pigment=vec4(s.tone.rgb*(1.-.57*phase),.56-.33*phase);
    } else if(s.tone.w<0.){
        if(i>=21) return;
        stream=uint(s.motion.y)*4803u+uint(i)+1253u;
        float delay=i==0 ? 0. : mix(.012,.106,dice());
        float t=(s.motion.x-delay)/.105;
        if(t<=0. || t>=1.) return;
        float r=mix(1.2,3.6,dice());
        r+=pow(dice(),7.)*10.*w;
        if(i==0) r=mix(11.,35.,dice())*w;
        float run=i==0 ? 0. : (38.+102.*normal())*w;
        float off=i==0 ? 0. : normal()*63.*w;
        p+=dir*run+crosswise(dir)*off;
        radius=r*(1.-pow(1.-t,3.))*vec2(i==0 ? 1.1 : mix(1.,2.35,dice()),1.);
        pigment=vec4(s.tone.rgb*(i==0 ? .19 : mix(.16,.83,dice())),1.);
        skip=-1.;
    } else if(i>=48){
        stream=uint(s.motion.x)*807u+uint(s.tone.w)*153u+652u;
        if(dice()>=.054 || w<=17. || float(i-48)>4.+23.*dice()) return;
        float spread=mix(.64,1.86,dice());
        spread*=dice()<.5 ? -w : w;
        stream+=1538585u*uint(i);
        float off=spread+normal()*.45*w;
        float run=normal()*.96*w;
        p+=dir*run+crosswise(dir)*off;
        float r=mix(.9,2.8,dice());
        r+=pow(dice(),10.)*min(.084*w,13.);
        radius=vec2(mix(1.,2.6,dice()),1.)*r;
        pigment=vec4(s.tone.rgb,.83)*mix(.2,1.,dice());
        theta=skip=1.;
    } else {
        Bundle h=fibers[48*clamp(int(s.tone.w),0,43)+i];
        theta=h.root.z;
        float phase=theta+h.body.x*s.motion.x;
        p=tip(h,s.point,s.motion);
        float width=max(1.2,w*h.root.y*(h.body.w+.36*cos(phase*2.))*(1.-.55*skip));
        float strength=h.body.y*clamp(.52+.67*sin(phase*1.43)-skip*h.tip.y,0.,1.);
        if(i<4) strength+=max(0.,.17-skip*.22);
        if(s.tone.z>0. && i==0) strength+=.34*sin(3.14159*s.trail.y);
        strength*=sqrt(clamp(w/22.,0.,1.));
        if(strength<=0.) return;
        dir=axis(s.point.w+.27*h.body.z);
        radius=vec2(min(114.,12.+1.34*width),width);
        if(s.last.z>0.){
            vec2 d=p-tip(h,s.last,s.trail);
            vec2 a=d+dir*(width*.72+1.);
            if(dot(a,a)>.00001) dir=normalize(a);
            radius.x=min(116.,.88*width+.81*length(d)+4.);
            p-=.5*d;
        }
        pigment=vec4(s.tone.rgb*strength,s.motion.y*min(1.,strength*5.));
        pigment.x+=pigment.y*pow(h.tip.z,5.);
        if(s.tone.w==0. && h.root.x<-.06 && i>=5){
            float split=smoothstep(.14,.58,h.tip.z)*smoothstep(-1.,-.11,h.root.x);
            pigment.xy=mix(pigment.xy,vec2(1.27,.09)*strength,split);
        }
    }
    local=2.*vec2(gl_VertexID&1,gl_VertexID>>1)-1.;
    p+=mat2(dir,crosswise(dir))*(radius*local);
    gl_Position=vec4(p/vec2(1920.,-1080.)+vec2(-1,1),0,1);
    span=vec4(radius,theta,skip);
}
