shared vec4 rects[16];
shared vec4 canals[2*17*33];
shared int canalCount;

vec4 bounds(int i,bool vertical) {
    return vertical ? rects[i].yxwz : rects[i];
}

void surveyBank(int bank,bool vertical) {
    vec2 size=vertical ? screen.yx : screen;
    vec4 edge=bank<0 ? vec4(0.,0.,size.x,0.) : bounds(bank,vertical);
    float x=edge.x;
    float last=0.;
    for (int k=0;k<33 && x<edge.z;k++) {
        float end=edge.z;
        float high=size.y;
        for (int i=0;i<uCount;i++) {
            vec4 r=bounds(i,vertical);
            if (r.w<=edge.w || r.z<=x) continue;
            if (r.x>x) end=min(end,r.x);
            else {
                high=min(high,r.y);
                end=min(end,r.z);
            }
        }
        float gap=high-edge.w;
        if (gap>=8. && gap<size.y && gap!=last) {
            float mid=edge.w+.5*gap;
            float pad=min(110.,gap*.46);
            vec2 span=vec2(0.,size.x);
            for (int i=0;i<uCount;i++) {
                vec4 r=bounds(i,vertical);
                if (r.w<=mid-pad || r.y>=mid+pad) continue;
                if (r.z<=x) span.x=max(span.x,r.z);
                if (r.x>=end) span.y=min(span.y,r.x);
            }
            if (span.y-span.x>=96.) {
                int index=atomicAdd(canalCount,1);
                canals[index]=vec4(span,mid,vertical ? -gap : gap);
            }
        }
        last=gap;
        x=end;
    }
}

vec2 axis(vec4 lane) {
    return lane.w>0. ? vec2(1,0) : vec2(0,1);
}

float room(vec4 lane) {
    return min(232.,abs(lane.w));
}

void turnAt(int n,inout Course path,vec2 dir) {
    vec4 lane=path.lane;
    vec2 along=axis(lane);
    float start=dot(path.a,along);
    float way=dot(dir,along);
    float end=way>0. ? lane.y : lane.x;
    float span=abs(end-start);
    path.b=path.a+dir*(span-min(span*.25,.5*room(lane)));
    path.next=lane;
    path.after=-dir;
    if (wide) return;
    float best=-1e5;
    for (int k=0;k<canalCount;k++) {
        vec4 branch=canals[k];
        if (branch.w*lane.w>0. || lane.z<branch.x || lane.z>branch.y) continue;
        float d=(branch.z-start)*way;
        float bend=max(56.,.79*(room(lane)+room(branch)));
        if (d<bend || d>span || d<=path.t+6.) continue;
        float back=lane.z-branch.x;
        float forward=branch.y-lane.z;
        if (max(back,forward)<bend) continue;
        float pick=fract(path.decision+branch.z*.00271);
        float side=back<bend || (forward>=bend && pick>.5) ? 1. : -1.;
        float preference=n<2 ? .34 : -.16;
        float score=fract(path.decision*3.63+branch.z*.00311)+preference*room(branch)/124.;
        for (int j=0;j<6;j++)
            if (j!=n && track[j].lane==branch) score-=.36;
        if (score>best || (score==best && d<distance(path.b,path.a))) {
            best=score;
            path.b=path.a+dir*d;
            path.next=branch;
            path.after=side*along.yx;
        }
    }
}

void join(int n,inout Course path,inout Fish f,bool spawn) {
    vec2 dir=vec2(cos(f.heading),sin(f.heading));
    float best=1e8;
    vec2 point=vec2(0.);
    for (int k=0;k<canalCount;k++) {
        vec4 lane=canals[k];
        vec2 along=axis(lane);
        float margin=min((lane.y-lane.x)*.27,spawn ? 300. : 42.);
        float t=clamp(dot(f.pos,along),lane.x+margin,lane.y-margin);
        vec2 p=along*t+along.yx*lane.z;
        float preference=n<2 ? 1.45 : -.22;
        float score=distance(f.pos,p)-abs(dot(dir,along))*54.;
        if (spawn) {
            score-=preference*min(room(lane),132.);
            for (int j=0;j<n;j++)
                score+=max(0.,1120.-distance(p,pose[j].xy));
        }
        if (score<best || (score==best && lane.z<path.lane.z)) {
            best=score;
            path.lane=lane;
            point=p;
        }
    }
    vec2 along=axis(path.lane);
    bool forward=dot(dir,along)>=0.;
    float turn=min(.27*(path.lane.y-path.lane.x),room(path.lane));
    float t=dot(point,along);
    if (t<path.lane.x+turn) forward=true;
    if (t>path.lane.y-turn) forward=false;
    float start=forward ? path.lane.x : path.lane.y;
    path.a=along*start+along.yx*path.lane.z;
    path.before=forward ? along : -along;
    path.entry=room(path.lane);
    path.t=distance(point,path.a);
    turnAt(n,path,path.before);
    if (spawn) {
        f.pos=point;
        f.heading=atan(path.before.y,path.before.x);
    }
}

vec4 bendAt(vec2 p,vec2 inDir,vec2 outDir,float t,float radius) {
    float u=clamp(.5+.5*t/radius,0.,1.);
    vec2 tangent=mix(inDir,outDir,u);
    vec2 spot=p+inDir*min(0.,t)+outDir*max(0.,t);
    float sweep=max(0.,radius-abs(t));
    spot+=(outDir-inDir)*sweep*sweep/(4.*radius);
    if (dot(inDir,outDir)<0.) {
        vec2 across=vec2(-inDir.y,inDir.x);
        tangent+=across*sin(pi*u);
        spot-=across*.28*radius*sin(tau*u);
    }
    return vec4(spot,normalize(tangent));
}

vec4 run(Course path,float back) {
    float span=distance(path.a,path.b);
    float offset=path.t-back;
    vec2 dir=(path.b-path.a)/span;
    float r=room(path.lane);
    if (offset<span*.5) {
        float radius=min(span*.4,.39*(r+path.entry));
        return bendAt(path.a,path.before,dir,offset,radius);
    }
    float radius=min(span*.4,.39*(r+room(path.next)));
    return bendAt(path.b,dir,path.after,offset-span,radius);
}

void navigate(int n,inout Fish f,inout Course path,float dt,bool spawn) {
    if (!wide && (changed || spawn)) {
        bool current=false;
        bool next=false;
        for (int i=0;i<canalCount;i++) {
            if (canals[i]==path.lane) current=true;
            if (canals[i]==path.next) next=true;
        }
        if (spawn || !current || !next || path.contact<.5) join(n,path,f,spawn);
    }
    float span=distance(path.a,path.b);
    float gap=room(path.lane);
    gap=mix(min(path.entry,gap),gap,smoothstep(35.,296.,path.t));
    gap=mix(min(room(path.next),gap),gap,smoothstep(20.,278.,span-path.t));
    path.width=mix(path.width,gap,spawn ? 1. : 1.-exp(-dt/.19));
    float rate=mix(.61,1.,smoothstep(16.,112.,gap));
    float pass=0.;
    vec2 dir=(path.b-path.a)/span;
    for (int j=wide ? 3 : 0;j<6;j++) {
        if (j==n || track[j].lane!=path.lane) continue;
        float ahead=dot(pose[j].xy-f.pos,dir);
        float space=pose[j].z+pose[n].z;
        float near=1.-smoothstep(.52*space,1.35*space,abs(ahead));
        if (dot(track[j].b-track[j].a,dir)<0.) pass=max(pass,near);
        else if (ahead>0.) rate*=1.-.87*near;
    }
    float bias=mix(.059*tanh(3.5*pan[n%3]),.195,pass);
    path.bias=mix(path.bias,bias,1.-exp(-dt/.21));
    float nearTurn=min(path.t,span-path.t);
    float arc=1.-.34*(1.-smoothstep(4.,gap*1.25,nearTurn));
    path.t+=dt*f.speed*max(.09,rate)*arc;
    if (path.t>=span) {
        path.t-=span;
        path.before=(path.b-path.a)/span;
        path.a=path.b;
        path.entry=room(path.lane);
        path.lane=path.next;
        path.decision=fract(path.decision*.63+.75487767+drive[n%3]*3.1+pan[n%3]*2.3+f.power*7.84);
        turnAt(n,path,path.after);
    }
    vec4 guide=run(path,0.);
    vec2 delta=guide.xy-f.pos;
    float drift=min(length(delta),dt*min(1000.,509.+4.*length(delta)));
    f.pos+=delta*(drift/max(.001,length(delta)));
    float correction=wrap(atan(guide.w,guide.z)-f.heading);
    float turn=clamp(correction/max(.0001,dt),-7.,7.);
    f.turn=mix(f.turn,turn,1.-exp(-dt/.11));
    f.heading=wrap(f.heading+clamp(correction,-dt*7.,dt*7.));
    path.contact=mix(path.contact,1.-smoothstep(12.,200.,length(delta)),spawn ? 1. : 1.-exp(-dt/.17));
}
