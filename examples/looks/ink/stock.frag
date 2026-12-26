#version 430
#include "light.glsl"
in vec2 uv;
out vec4 stock;

vec3 random3(vec2 cell) {
    uvec3 n = uvec3(ivec2(cell), 351);
    n = n*1597334677u + n.yzx*3812015801u;
    n = (n ^ (n.zxy >> 13u))*2246822519u;
    n ^= n >> 15u;
    return vec3(n)*(1./4294967296.);
}

vec3 pulp(vec2 p) {
    vec2 ij = floor(p);
    vec2 a = smoothstep(0.,1.,fract(p));
    return mix(mix(random3(ij),random3(ij+vec2(1,0)),a.x),
               mix(random3(ij+vec2(0,1)),random3(ij+1.),a.x),a.y)-.5;
}

float fibre(vec2 p) {
    float v = 0.;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++) {
        vec2 cell = floor(p)+vec2(i,j);
        vec3 r = random3(cell);
        vec2 d = p-(cell+r.xy);
        float a = 6.28*r.z;
        vec2 q = d*mat2(cos(a),sin(a),-sin(a),cos(a));
        q.y += (r.x-.5)*q.x*q.x*.37;
        float h = dot(q*q,vec2(2.+6.*r.y,680.));
        v += max(1.-h,0.)*(r.x-.46);
    }
    return v;
}

void main() {
    vec2 p = (1.-uv*vec2(-1.,1.))*vec2(3840.,2160.);
    vec3 a = pulp(p/620.)*.46+pulp(p/206.)*.29+pulp(p/74.)*.22+pulp(p/27.)*.15;
    vec3 b = pulp(p/10.+a.xy)*.8+pulp(p/4.6)*.68+pulp(p/2.)*.47;
    vec3 g = random3(p);
    float f = fibre(p/52.+.02*b.xy)*1.08+fibre(p/20.)*.7+fibre(p/17.+202.)*.78;
    float z = b.z*.25+(g.y-.5)*.27+f*.84;
    stock = vec4(.5+.34*b.xy+.46*a.xy+vec2(-.05,.25)*f,z+.5,.5+a.z+.18*b.y+.18*f);
}
