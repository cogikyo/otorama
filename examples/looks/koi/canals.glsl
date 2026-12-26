vec2 node(int i) {
    return vec2(grid.x[i%3],grid.y[i/3]);
}

float channel(int a,int b) {
    return a%3==b%3 ? grid.dx[a%3] : grid.dy[a/3];
}

bool linked(int a,int b) {
    if (min(a,b)<0 || max(a,b)>8 || a==b) return false;
    if (a%3==b%3) return a%3!=1 || grid.split!=0;
    if (a/3!=b/3) return false;
    return a/3!=1 || (grid.branch!=0 && (a%3==grid.branch-1 || b%3==grid.branch-1));
}

int choose(int curr,int prev,int n,float seed) {
    float best=-10.;
    int selected=prev;
    for (int k=0;k<4;k++) {
        int j=curr+ivec4(1,-1,3,-3)[k];
        if (j==prev || !linked(curr,j)) continue;
        float preference=channel(curr,j)/124.;
        float variation=fract(seed*(k+2.)+float((n+1)*(j+1))*.75487767);
        float score=variation+(.37-.32*n)*preference;
        if (score>best) {
            best=score;
            selected=j;
        }
    }
    return selected;
}

void join(int n,inout Course path,Fish f) {
    float best=1e8;
    vec2 dir=vec2(cos(f.heading),sin(f.heading));
    for (int i=0;i<9;i++) {
        for (int k=1;k<=3;k+=2) {
            int j=i+k;
            if (!linked(i,j)) continue;
            vec2 a=node(i);
            vec2 line=node(j)-a;
            float t=clamp(dot(f.pos-a,line)/max(1.,dot(line,line)),0.,1.);
            float align=dot(dir,normalize(line));
            float room=channel(i,j);
            float preference=n==0 ? 9.5 : n==1 ? 4.5 : -.47;
            float d=distance(a+line*t,f.pos)-abs(align)*15.-preference*min(room,124.);
            if (d<best) {
                best=d;
                path.a=align>=0. ? i : j;
                path.b=align>=0. ? j : i;
                path.t=align>=0. ? t : 1.-t;
            }
        }
    }
    path.prev=choose(path.a,path.b,n,path.decision);
    path.next=choose(path.b,path.a,n,1.-path.decision);
}

vec4 bendAt(vec2 p,vec2 inDir,vec2 outDir,float t,float radius) {
    float u=clamp(.5+.5*t/radius,0.,1.);
    vec2 tangent=normalize(mix(inDir,outDir,u));
    vec2 spot=p+inDir*min(0.,t)+outDir*max(0.,t);
    float sweep=max(0.,radius-abs(t));
    spot+=(outDir-inDir)*sweep*sweep/(4.*radius);
    return vec4(spot,tangent);
}

vec4 run(Course path,float back) {
    vec2 a=node(path.a),b=node(path.b);
    float span=length(b-a);
    float offset=path.t*span-back;
    vec2 dir=(b-a)/span;
    float r=channel(path.a,path.b);
    if (offset<span*.5) {
        float radius=min(span*.4,.39*(r+channel(path.prev,path.a)));
        return bendAt(a,normalize(a-node(path.prev)),dir,offset,radius);
    }
    float radius=min(span*.4,.39*(r+channel(path.b,path.next)));
    return bendAt(b,dir,normalize(node(path.next)-b),offset-span,radius);
}

float available(Course path) {
    float d=distance(node(path.a),node(path.b));
    float old=channel(path.prev,path.a);
    float now=channel(path.a,path.b);
    float next=channel(path.b,path.next);
    float headroom=1.-smoothstep(20.,278.,(1.-path.t)*d);
    float tailroom=smoothstep(35.,296.,path.t*d);
    return mix(mix(min(old,now),now,tailroom),min(now,next),headroom);
}

void navigate(int n,inout Fish f,inout Course path,float dt) {
    if (tiled==0. || (tiled==10. && path.contact<.6) || !linked(path.a,path.b)) {
        join(n,path,f);
    } else {
        if (!linked(path.prev,path.a)) path.prev=choose(path.a,path.b,n,path.decision);
        if (!linked(path.b,path.next)) path.next=choose(path.b,path.a,n,1.-path.decision);
    }
    float gap=min(152.,available(path));
    path.bias=mix(path.bias,.059*tanh(3.5*pan[n]),1.-exp(-dt/.33));
    path.width=mix(path.width,gap,uStep==0 ? 1. : 1.-exp(-dt/.19));
    float rate=mix(.49,1.,smoothstep(16.,112.,gap));
    float span=distance(node(path.a),node(path.b));
    float nearTurn=min(path.t,1.-path.t)*span;
    float arc=1.-.34*(1.-smoothstep(4.,gap*1.25,nearTurn));
    path.t+=dt*f.speed*rate*arc/span;
    if (path.t>=1.) {
        path.t-=1.;
        path.prev=path.a;
        path.a=path.b;
        path.b=path.next;
        path.decision=fract(path.decision*.63+.75487767+drive[n]*3.1+pan[n]*2.3+f.power*7.84);
        path.next=choose(path.b,path.a,n,path.decision);
    }
    vec4 guide=run(path,0.);
    vec2 delta=guide.xy-f.pos;
    float drift=min(length(delta),dt*min(1000.,409.+4.*length(delta)));
    f.pos+=delta*(drift/max(.001,length(delta)));
    float correction=wrap(atan(guide.w,guide.z)-f.heading);
    float turn=clamp(correction/max(.0001,dt),-7.,7.);
    f.turn=mix(f.turn,turn,1.-exp(-dt/.11));
    f.heading=wrap(f.heading+clamp(correction,-dt*7.,dt*7.));
    path.contact=mix(path.contact,1.-smoothstep(12.,200.,length(delta)),uStep==0 ? 1. : 1.-exp(-dt/.17));
}
