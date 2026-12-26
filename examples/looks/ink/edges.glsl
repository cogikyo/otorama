uniform sampler2D wet,dry;
const float corner=142.;
const vec2 margin=vec2(59.,39.);
const vec2 bottom=vec2(3789.,2144.);
const float halfWay=bottom.x+bottom.y-margin.x-margin.y+(pi-4.)*corner;

shared float xs[32],ys[32],area[32];

vec2 limitAt(int i){
    vec4 r=uWindows[i/2];
    return i%2==0 ? r.xy : r.xy+r.zw;
}

void cuts(int i){
    if(i>=2*uCount) return;
    vec2 p=limitAt(i);
    ivec2 rank=ivec2(0);
    for(int j=0;j<2*uCount;j++){
        vec2 q=limitAt(j);
        rank+=ivec2(j<i ? lessThanEqual(q,p) : lessThan(q,p));
    }
    xs[rank.x]=p.x;
    ys[rank.y]=p.y;
}

void strip(int i){
    if(i>=2*uCount-1) return;
    float height=0.;
    for(int j=0;j<2*uCount-1;j++){
        vec2 p=vec2(xs[i],ys[j]);
        float opacity=0.;
        for(int k=0;k<uCount;k++){
            vec4 r=uWindows[k];
            if(all(greaterThanEqual(p,r.xy)) && all(lessThan(p,r.xy+r.zw)))
                opacity=max(opacity,uWindowInfo[k].y);
        }
        height+=(ys[j+1]-ys[j])*opacity;
    }
    area[i]=(xs[i+1]-xs[i])*height;
}

float spaceAt(vec3 at){
    vec2 along=axis(at.z);
    float d=860.;
    for(int i=0;i<uCount;i++){
        vec4 r=uWindows[i];
        r.y=1.-r.y-r.w;
        vec2 gap=clamp(at.xy,r.xy*page,(r.xy+r.zw)*page)-at.xy;
        float reach=length(gap)+1.16*abs(dot(gap,along));
        d=min(d,mix(860.,reach,smoothstep(.18,.61,uWindowInfo[i].y)));
    }
    return max(0.,d-108.);
}

vec3 edge(float s,float radius){
    s=mod(s,2.*halfWay);
    bool other=s>=halfWay;
    if(other) s-=halfWay;
    vec2 rail=bottom-margin-2.*radius;
    float bend=radius*pi*.5;
    float run=rail.x+rail.y+2.*bend;
    if(radius>corner) s*=run/halfWay;
    vec2 p;
    float h;
    if(s<rail.y){
        h=-pi*.5;
        p=vec2(margin.x,bottom.y-radius-s);
    } else if(s<rail.y+bend){
        h=-pi*.5+(s-rail.y)/radius;
        p=margin+radius-radius*across(axis(h));
    } else if(s<run-bend){
        h=0.;
        p=vec2(margin.x+radius+s-rail.y-bend,margin.y);
    } else {
        h=(s-(run-bend))/radius;
        p=vec2(bottom.x-radius,margin.y+radius)-radius*across(axis(h));
    }
    return other ? vec3(bottom+margin-p,h+pi) : vec3(p,h);
}

void stroke(int j){
    Brush b=brushes[j];
    bool pearl=j==3;
    float voice=pearl ? high : press;
    if(b.ink.x+b.ink.y+b.ink.z==0.){
        float start=pearl ? halfWay+1760.*(1.-pan*.45) : 230.+880.*(1.+registerNow);
        b=load(vec2(0.),0.,pearl ? white*.53 : blue,pearl ? 6 : 5);
        b.curve=start+rounding*.45*halfWay;
    }
    float speed=(pearl ? .65+1.1*high : 1.28+.26*press);
    b.left+=glide*uDt*speed;
    float dir=pearl ? -1. : 1.;
    float dest=clamp(turn*.37+pan*.72,-1.,1.)*47.;
    if(pearl) dest=-dest*.74;
    b.pause=mix(b.pause,dest,.106);
    b.load=mix(b.load,(pearl ? 22. : 54.)*(.49+.76*voice+.61*min(force,1.9)),.085);
    float radius=corner+492.*rounding;
    float room=rounding>0. ? rounding*spaceAt(edge(b.curve+dir*196.,radius)) : 0.;
    for(int k=0;k<9 && b.left>=8.;k++){
        b.room=mix(b.room,room,.031);
        vec3 at=edge(b.curve,radius);
        float taper=.08+.92*sin(pi*clamp(b.length/3750.,0.,1.));
        float sweep=(pearl ? .64 : .39)+.22*taper+.17*sin(.0027*b.length+turn)+.17*pan;
        float d=b.pause+17.*sin(.0036*b.length+registerNow)+min(radius*.78,b.room*sweep);
        b.heading=at.z+(pearl ? pi : 0.);
        b.pos=at.xy+across(axis(at.z))*d;
        b.width=b.load*(.30+.7*taper)*(.84+.16*cos(.006*b.length+3.*voice));
        b.width*=1.+.0042*b.room;
        if(!pearl && red && covered>=.48) b.ink=vec4(vermilion,4.);
        float skip=pearl ? .46*smoothstep(.05,.21,impulseAge) : 0.;
        mark(b,skip+.16+.56*high+.26*(1.-taper),b.length/3750.);
        b.left-=8.;
        b.curve=mod(b.curve+dir*8.,2.*halfWay);
        b.length+=8.;
        if(b.length>=3750.){
            b.length=0.;
            b.ink=vec4(pearl ? white*.55 : blue,pearl ? 8. : 9.);
            b.last=vec4(0.);
        }
    }
    splash(j,b);
    brushes[j]=b;
}

void gaps(){
    int n=0;
    for(int i=0;i<uCount;i++) for(int j=0;j<uCount;j++){
        if(i==j || min(uWindowInfo[i].y,uWindowInfo[j].y)<.82) continue;
        vec4 l=uWindows[i],r=uWindows[j];
        vec2 a=max(l.xy,r.xy);
        vec2 z=min(l.xy+l.zw,r.xy+r.zw);
        vec2 span=(z-a)*page;
        float dx=r.x-l.x-l.z;
        float dy=l.y-r.y-r.w;
        vec4 segment;
        if(dx>0. && dx<.017 && span.y>72.){
            float x=(r.x+l.x+l.z)*1920.;
            segment=vec4(x,(1.-z.y)*2160.,0.,span.y);
        } else if(dy>0. && dy<.026 && span.x>72.){
            float y=(1.-l.y+dy*.5)*2160.;
            segment=vec4(z.x*3840.,y,-span.x,0.);
        } else continue;
        vec2 ids=vec2(uWindowInfo[i].x,uWindowInfo[j].x);
        vec4 old=joint[n].channel;
        bool answered=joint[n].brush.length>=length(old.zw);
        if(n>=seams || ids!=joint[n].ids || distance(old,segment)>112. || (answered && abs(change)>11.)){
            Brush b=load(segment.xy,angleOf(segment.zw),vec3(.081,.093,0.),10);
            joint[n]=Seam(ids,segment,b);
        } else if(!answered && old!=segment) joint[n].channel=mix(old,segment,.12);
        n++;
    }
    seams=n;
    int quota=clamp(56/max(1,n),1,7);
    for(int k=0;k<n;k++){
        vec4 channel=joint[k].channel;
        float span=length(channel.zw);
        Brush b=joint[k].brush;
        if(b.length>=span) continue;
        b.left=min(b.left+glide*uDt*1.16,9.*float(quota)+8.);
        vec2 tangent=axis(b.heading);
        float phase=n==1 ? 0. : dot(channel.xy,vec2(.006,.009));
        for(int i=0;i<quota && b.left>=9. && b.length<span;i++){
            float v=b.length/span;
            b.curve=mix(b.curve,registerNow*61.+24.*pan,.12);
            float offset=(b.curve+37.*sin(7.5*v+phase))*(n==1 ? 1. : .36);
            b.pos=channel.xy+v*channel.zw+across(tangent)*offset;
            b.width=(13.+86.*press)*(.25+.75*sin(pi*v));
            mark(b,.24+high*.7,v);
            b.length+=9.;
            b.left-=9.;
        }
        if(strike) splash(4,b);
        joint[k].brush=b;
    }
}

vec3 pooled(vec2 p){
    vec2 uv=p/page;
    uv.y=1.-uv.y;
    return textureLod(dry,uv,0.).rgb+textureLod(wet,uv,0.).rgb;
}

void peel(vec4 rect,vec4 motion){
    for(int i=0;i<4;i++){
        vec2 flip=vec2(i&1,i>>1);
        vec2 origin=rect.xy+rect.zw*flip;
        vec2 into=1.-2.*flip;
        vec2 travel=motion.xy+motion.zw*flip;
        float drag=1.-smoothstep(260.,460.,length(travel));
        vec2 trail=origin+.42*drag*travel;
        bool coveredNow=false;
        vec2 q=(trail+into*3.)/page;
        q.y=1.-q.y;
        for(int k=0;k<uCount;k++){
            vec4 r=uWindows[k];
            if(uWindowInfo[k].y>.61 && all(greaterThan(q,r.xy)) && all(lessThan(q,r.xy+r.zw))) coveredNow=true;
        }
        if(coveredNow) continue;
        vec3 ink=vec3(0.);
        vec2 edgeLoad=vec2(0.);
        for(int k=1;k<=4;k++){
            float d=7.*float(k);
            ink+=pooled(origin-into*d);
            vec3 x=pooled(origin+into*vec2(d,-11.));
            vec3 y=pooled(origin+into*vec2(-11.,d));
            edgeLoad+=vec2(length(x),length(y));
            ink+=x+y;
        }
        float amount=dot(ink,vec3(1.));
        if(amount<.11) continue;
        edgeLoad+=min(vec2(1.),abs(trail-origin)/48.)*min(1.,amount);
        vec4 load=vec4(ink/amount*min(.22,amount*.084),-2.);
        int j=leakIndex;
        leakIndex=(leakIndex+1)%12;
        leak[j]=Stamp(vec4(trail,into),vec4(0.,float(i),edgeLoad),load,vec4(0.),vec4(0.));
        washes++;
    }
}

void tape(){
    for(int i=0;i<16;i++){
        if(panel[i].id==0.) continue;
        int match=-1;
        for(int j=0;j<uCount;j++){
            if(uWindowInfo[j].x==panel[i].id && uWindowInfo[j].y>.61) match=j;
        }
        if(match<0){
            if(panel[i].age>=.24) peel(panel[i].rect,vec4(0.));
            panel[i].id=0.;
        }
    }
    for(int j=0;j<uCount;j++){
        if(uWindowInfo[j].y<=.61) continue;
        int slot=-1;
        for(int i=0;i<16;i++){
            if(panel[i].id==uWindowInfo[j].x){ slot=i; break; }
            if(slot<0 && panel[i].id==0.) slot=i;
        }
        if(slot<0) continue;
        vec4 r=uWindows[j];
        r.y=1.-r.y-r.w;
        r*=page.xyxy;
        if(panel[slot].id==0.) panel[slot]=Pane(uWindowInfo[j].x,0.,r);
        panel[slot].age=min(.24,panel[slot].age+uDt);
        if(panel[slot].age>=.24 && distance(r,panel[slot].rect)>3.){
            peel(panel[slot].rect,r-panel[slot].rect);
            panel[slot].rect=r;
            panel[slot].age=0.;
        }
    }
    for(int i=0;i<12;i++){
        if(quiet>=.54) leak[i].tone=vec4(0.);
        if(leak[i].tone.w<0. && leak[i].motion.x<1.){
            leak[i].motion.x+=uDt*.42;
            put(leak[i]);
        }
    }
}
