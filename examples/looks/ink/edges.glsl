uniform sampler2D wet,dry;
const float corner=142.;
const vec2 margin=vec2(59.,39.);
const vec2 bottom=vec2(3789.,2144.);
const vec2 rail=bottom-margin-2.*corner;
const float bend=corner*pi*.5;
const float halfWay=rail.x+rail.y+2.*bend;

vec3 edge(float s){
    s=mod(s,2.*halfWay);
    bool other=s>=halfWay;
    if(other) s-=halfWay;
    vec2 p;
    float h;
    if(s<rail.y){
        h=-pi*.5;
        p=vec2(margin.x,bottom.y-corner-s);
    } else if(s<rail.y+bend){
        h=-pi*.5+(s-rail.y)/corner;
        p=margin+corner-corner*across(axis(h));
    } else if(s<halfWay-bend){
        h=0.;
        p=vec2(margin.x+corner+s-rail.y-bend,margin.y);
    } else {
        h=(s-(halfWay-bend))/corner;
        p=vec2(bottom.x-corner,margin.y+corner)-corner*across(axis(h));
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
        b.curve=start;
    }
    float speed=(pearl ? .65+1.1*high : 1.28+.26*press);
    b.left+=glide*uDt*speed;
    float dir=pearl ? -1. : 1.;
    float dest=clamp(turn*.37+pan*.72,-1.,1.)*47.;
    if(pearl) dest=-dest*.74;
    b.pause=mix(b.pause,dest,.106);
    b.load=mix(b.load,(pearl ? 22. : 54.)*(.49+.76*voice+.61*min(force,1.9)),.085);
    for(int k=0;k<9 && b.left>=8.;k++){
        vec3 at=edge(b.curve);
        float d=b.pause+17.*sin(.0036*b.length+registerNow);
        b.heading=at.z+(pearl ? pi : 0.);
        b.pos=at.xy+across(axis(at.z))*d;
        float taper=.08+.92*sin(pi*clamp(b.length/3750.,0.,1.));
        b.width=b.load*(.30+.7*taper)*(.84+.16*cos(.006*b.length+3.*voice));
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

void joint(){
    float longest=0.;
    vec2 keys=vec2(0.);
    vec4 segment=vec4(0.);
    for(int i=0;i<uCount;i++) for(int j=0;j<uCount;j++){
        if(i==j || min(uWindowInfo[i].y,uWindowInfo[j].y)<.82) continue;
        vec4 l=uWindows[i],r=uWindows[j];
        vec2 a=max(l.xy,r.xy);
        vec2 z=min(l.xy+l.zw,r.xy+r.zw);
        vec2 span=(z-a)*page;
        float dx=r.x-l.x-l.z;
        float dy=l.y-r.y-r.w;
        if(dx>0. && dx<.017 && span.y>max(longest,400.)){
            float x=(r.x+l.x+l.z)*1920.;
            segment=vec4(x,(1.-z.y)*2160.,0.,span.y);
            longest=span.y;
        } else if(dy>0. && dy<.026 && span.x*2.>max(longest,600.)){
            float y=(1.-l.y+dy*.5)*2160.;
            segment=vec4(z.x*3840.,y,-span.x,0.);
            longest=span.x*2.;
        } else continue;
        keys=vec2(uWindowInfo[i].x,uWindowInfo[j].x);
    }
    Brush b=brushes[4];
    bool answered=b.length>=length(channel.zw);
    bool redraw=answered && longest>0. && (distance(channel,segment)>112. || abs(change)>11.);
    if(keys!=edgeIDs || redraw){
        edgeIDs=keys;
        b=load(segment.xy,0.,vec3(.081,.093,0.),10);
        channel=segment;
    }
    float span=length(channel.zw);
    if(span>0. && b.length<span){
        if(b.length==0.) b.heading=angleOf(channel.zw);
        b.left+=glide*uDt*1.16;
        vec2 tangent=axis(b.heading);
        for(int i=0;i<7 && b.left>=9. && b.length<span;i++){
            float v=b.length/span;
            b.curve=mix(b.curve,registerNow*61.+24.*pan,.12);
            b.pos=channel.xy+v*channel.zw+across(tangent)*(b.curve+37.*sin(7.5*v));
            b.width=(13.+86.*press)*(.25+.75*sin(pi*v));
            mark(b,.24+high*.7,v);
            b.length+=9.;
            b.left-=9.;
        }
        if(strike) splash(4,b);
    }
    brushes[4]=b;
}

vec3 pooled(vec2 p){
    vec2 uv=p/page;
    uv.y=1.-uv.y;
    return textureLod(dry,uv,0.).rgb+textureLod(wet,uv,0.).rgb;
}

void peel(vec4 rect){
    for(int i=0;i<4;i++){
        vec2 flip=vec2(i&1,i>>1);
        vec2 origin=rect.xy+rect.zw*flip;
        vec2 into=1.-2.*flip;
        bool coveredNow=false;
        for(int k=0;k<uCount;k++){
            vec2 q=(origin+into*3.)/page;
            q.y=1.-q.y;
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
        vec4 load=vec4(ink/amount*min(.22,amount*.084),-2.);
        int j=leakIndex;
        leakIndex=(leakIndex+1)%12;
        leak[j]=Stamp(vec4(origin,into),vec4(0.,float(i),edgeLoad),load,vec4(0.),vec4(0.));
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
            if(panel[i].still>.24) peel(panel[i].rect);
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
        if(distance(r,panel[slot].rect)>3.){
            if(panel[slot].still>.24) peel(panel[slot].rect);
            panel[slot].rect=r;
            panel[slot].still=0.;
        } else panel[slot].still+=uDt;
    }
    for(int i=0;i<12;i++){
        if(quiet>=.54) leak[i].tone=vec4(0.);
        if(leak[i].tone.w<0. && leak[i].motion.x<1.){
            leak[i].motion.x+=uDt*.42;
            put(leak[i]);
        }
    }
}
