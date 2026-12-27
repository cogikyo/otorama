#version 430
#include "lab.glsl"
#include "state.glsl"
out vec3 coord, norm;
out float along;
flat out int part, id;
flat out vec4 beatInfo;
flat out vec2 scaleDetail;

vec3 grain(uint index) {
    uvec3 v = index*2654435761u+uvec3(713,197461,65991);
    v ^= v>>16;
    v *= 2891336453u;
    v ^= v>>14;
    return vec3(v>>9)*(1./8388608.)+vec3(0.,0.,10.);
}

vec3 patchUV(int vertex) {
    const ivec3 coarse[9] = ivec3[9](
        ivec3(1,22,52), ivec3(2,22,26), ivec3(3,22,26),
        ivec3(4,12,14), ivec3(5,12,14), ivec3(0,52,44),
        ivec3(6,20,6), ivec3(7,10,2), ivec3(8,10,2));
    const ivec3 patches[9] = ivec3[9](
        ivec3(1,58,158), ivec3(2,42,86), ivec3(3,42,86),
        ivec3(4,20,24), ivec3(5,20,24), ivec3(0,144,112),
        ivec3(6,64,14), ivec3(7,20,3), ivec3(8,20,3));
    int i=0;
    ivec3 grid=uKind==0 ? coarse[i] : patches[i];
    int stride=2*grid.y+4;
    while (i<8 && vertex>=stride*grid.z) {
        vertex-=stride*grid.z;
        i++;
        grid=uKind==0 ? coarse[i] : patches[i];
        stride=2*grid.y+4;
    }
    int strip=vertex/stride;
    int k=clamp(vertex%stride-1,0,stride-3);
    return vec3(vec2(k/2,strip+k%2)/vec2(grid.yz),grid.x);
}

float widthAt(float t) {
    float nose = sqrt(max(0., 1. - pow(max(0., 1.-t*3.75), 1.45)));
    float waist = smoothstep(.31, 1.01, t);
    return (.156 - .12*waist - .012*sin(t*8.) - .006*exp(-200.*(t-.082)*(t-.082))) * nose;
}

void main() {
    bool points = (uKind & 1)!=0;
    id = uKind>=2 ? 0 : 2-gl_InstanceID%3;
    int n = 3*(gl_InstanceID/3)+id;
    vec3 param = points ? grain(uint(gl_VertexID)) : patchUV(gl_VertexID+1);
    beatInfo=stroke[n];
    scaleDetail=track[n].contact*vec2(1.,1.-smoothstep(24.,68.,track[n].width));
    vec4 rootPose=pose[n];
    float u = param.x, v = param.y, h = v * 2. - 1.;
    part = int(param.z);
    float side = (part%2 == 0 ? 1. : -1.);
    float phase = beatInfo.x;
    float s = u, y = 0., z = 0.;
    float roll = rootPose.w;
    float t = h*pi*.54;
    vec3 local = vec3(0.,0.,1.);
    if (part == 0) {
        u = u*u;
        s = u;
        float width = widthAt(u);
        y = sin(t)*width;
        z = cos(t)*width*1.18;
        float taper = (widthAt(u+.001)-widthAt(u-.001))*500.;
        local = normalize(vec3(-taper, sin(t), cos(t)/1.18));
        coord = vec3(u,t-roll,width);
    } else if (part == 10) {
        float seed = param.z-10.;
        float bank = v < .5 ? -1. : 1.;
        float d = abs(h);
        float life = fract(u + fish[n].spray);
        float current = sin(life*7.-fish[n].ripple+4.*d);
        s = life*1.59;
        float breadth = s < 1. ? widthAt(s) : .023+.29*(s-1.);
        float drift = pow(d,3.1)*(.15+.07*current);
        if (seed > .68) {
            s = .31 + life*.75;
            breadth = .156+.12*sin(life*4.3+.32)+.044*sin(phase-1.7);
            drift *= .58;
        }
        y = bank*(breadth*(.94+.15*d)+drift+.029*current);
        s += .18*d*d;
        z = -.046 + .072*sin(life*7.+d*7.-phase);
        coord = vec3(life,bank,seed);
        float size = 1.4+4.*pow(fract(seed*32.7),4.);
        gl_PointSize = max(1.,uSize.x/3840.*size);
    } else if (part == 1) {
        float span = abs(h);
        float curl = sin(phase-4.3-u*3.8 + h*1.8);
        float split = .25 + .54*pow(span,.83) + .052*h + .049*cos(8.*h) + .018*sin(37.*h) - .08*pow(span,20.);
        s = .944 + u * split*(id == 2 ? .78 : 1.);
        y = h*(.029 + (.296-.09*span)*pow(u,1.35)) + curl*u*u*.039 + sin(h*7.+phase)*.026*u*u;
        z = (.032*sin(9.*h+u*3.+phase) + .024*curl)*u;
        coord = vec3(u,h,curl);
    } else if (part <= 5) {
        bool front = part < 4;
        float scale = (front ? 1.14 : .54)*(id == 2 ? .79 : 1.);
        float drift = .5 + .5*sin(phase - 2.8*u + side*.64);
        float root = front ? .215 : .598;
        float feather = .012*sin(v*22.) + .007*cos(v*48.);
        float fan = .9 + side*roll*.24 + drift*.3;
        s = root + scale * (.07*v + u*(.214 + .096*cos(pi*(v-.28)) + feather + drift*.036));
        y = side*(.089*scale + scale*fan*u*(.201-.155*v+.04*sin(v*pi)+.19*(1.-u)-.047*u*u));
        z = -.026 + scale*u*(.066*(drift-.65)+.021*sin(7.*v + 4.*u+phase));
        coord = vec3(u,v,drift);
    } else if (part == 6) {
        s = .303 + .5*u + v*(.078 + .058*sin(2.6*u));
        float wave = sin(u*6.-phase);
        z = widthAt(s)*1.13 + v*(.045+.023*wave)*sin(pi*u);
        y = v*.042*sin(pi*u)*(.6+.5*wave);
        coord = vec3(u,v,wave);
    } else {
        s = .005 + .058*u*u;
        y = side*(.013 + .137*u - .025*u*u + h*.0035*(1.-.76*u));
        z = .014-.005*u;
        coord = vec3(u,h,0.);
    }
    if (part != 0 && part != 10) {
        float a = part == 1 ? roll*.74 : roll;
        vec2 yz = vec2(y,z);
        y = dot(yz,vec2(cos(a),sin(a)));
        z = dot(yz,vec2(-sin(a),cos(a)));
    }
    float room = smoothstep(205.,465.,rootPose.z);
    if (part == 1) y *= mix(.67,1.,room)+.2*scaleDetail.y;
    if (part >= 2 && part <= 5) y *= mix(.82,1.,room);
    float index = clamp(s*40.,0.,71.999);
    vec4 node = mix(spine[n][int(index)], spine[n][int(index)+1], fract(index));
    vec2 across = vec2(-node.w,node.z);
    float fit=mix(1.,min(1.,(1.65+.25*scaleDetail.y)*track[n].width/rootPose.z),scaleDetail.x);
    vec2 p = rootPose.xy + rootPose.z*(node.xy + across*y*fit);
    norm = vec3(node.zw*local.x + across*local.y,local.z);
    along = s;
    gl_Position = vec4(2.*p/vec2(3840,2160)-1., .25*float(id)-z, 1.);
}
