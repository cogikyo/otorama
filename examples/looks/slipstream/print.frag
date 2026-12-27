#version 430
#include "light.glsl"
#include "state.glsl"

in vec2 uv;
out vec4 color;
uniform sampler2D trail;

float px;
float hinge;
float heat;
float model;
float wash;
int medium;
const vec3 ink = vec3(.0018, .0024, .004);

float noise(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)));
    uint n = q.x * 83264583u + q.y * 371941309u;
    n = (n ^ (n >> 13)) * 3446247113u;
    return float(n ^ (n >> 16)) * 2.32830644e-10;
}

float cover(float d) {
    return clamp(.5 - d / px, 0., 1.);
}

float ribbon(float d, float r) {
    return cover(abs(d) - r);
}

vec3 dart(vec3 c, vec2 p) {
    float y = abs(p.y), x = p.x;
    float body = max(y - .107 * (x + 332.), x - 4. + .58 * y);
    float wing = max(max(y - .392 * (x + 187.), x - 10.), x - .44 * y + 24.);
    float vane = max(max(y - .316 * (x + 92.), x - 26.), 17. + .085 * x - y);
    float nacelle = max(abs(y-14.) - 10., abs(x+30.)-46.);
    float mask = cover(min(min(body,nacelle), min(wing, vane)));
    if (mask==0.) return c;
    vec3 jet = mix(ink, vec3(.003,.008,.019), cover(-p.y) * cover(y - .094*(x + 334.)));
    jet = mix(jet, vec3(.007,.018,.038), cover(.337*(x+176.)-p.y) * cover(-x-178.));
    jet += inks.foil*.34 * exp(-abs(x-20.)*.046 - abs(y-14.)*.12) * press.w;
    jet = mix(jet, inks.sheet, ribbon(p.y - .098*(x+328.), 1.65) * cover(abs(x+205.)-13.));
    return mix(c, jet, mask);
}

vec3 silk(vec2 p) {
    float y = p.y, x = max(p.x, 0.);
    float k = y + 116. + .036*x - 73.*press.y;
    float margin = -294. + 32.*sin(paper.x*1.6 - x*.0014) - paper.z*88.;
    vec3 blue = mix(inks.body, inks.night+inks.body*.044, smoothstep(-240.,1180.,k));
    blue += inks.edge*.37*exp(-abs(k)*.011);
    vec3 c = mix(blue, inks.sheet*.63, 1.-smoothstep(-90.,43.,k));
    c = mix(c, inks.foil, 1.-smoothstep(margin-87.,margin+76.,k));
    c = mix(c, inks.night, 1.-smoothstep(-612.,-432.,k));
    return c;
}

vec3 fan(vec2 p, vec4 drive) {
    float depth = -p.y-21.-.039*max(p.x,0.)+.102*min(p.x,0.);
    float width = max(25.,126.+.047*p.x)*(1.-.79*drive.w+.054*sin(drive.x*3.));
    float sweep = p.x+1430.+240.*sin(drive.x*1.43)+176.*drive.z;
    return vec3(depth,width,sweep);
}

vec3 leaves(vec2 p) {
    vec3 sky = mix(inks.night,inks.edge*.36,exp(-abs(p.y)*.0029));
    vec3 stack = fan(p,vec4(paper,press.y));
    float h = stack.x/stack.y;
    if (h < -.5 || h>9.5) return sky;
    float turn = (flight.z-previousFlight.z)/(1.+flight.z*flight.z);
    vec2 drift = (flight.xy-previousFlight.xy)*vec2(1.,-1.)+turn*vec2(-p.y-flight.y,p.x-flight.x);
    vec3 last = fan(p-drift,previousPaper);
    vec3 c = sky;
    float shutter = clamp(120.*uDt*.38,0.,1.);
    float res = min(.49*stack.y,1.31*px/max(.025,hinge));
    for (int k=0; k<2; ++k) {
        float i = floor(h+.5)-float(k);
        if(i<0. || i>8.) continue;
        float advance = stack.x-stack.y*i;
        float old = last.x-last.y*i;
        float tip = stack.z-188.*i+113.*sin(paper.x*2.55-.38*i);
        float end = last.z-188.*i+113.*sin(previousPaper.x*2.55-.38*i);
        float side = tip-advance*.83;
        float travel = min(.47*stack.y,shutter*abs(advance-old));
        float edge = min(32.,shutter*abs(side-end+old*.83));
        float aa = max(res,travel);
        float width = max(res,edge);
        float face = clamp(.5+advance/aa,0.,1.);
        float bottom = clamp(.5+(advance-stack.y)/aa,0.,1.);
        float lip = clamp(.5+(advance-stack.y+5.)/aa,0.,1.)-bottom;
        float v = clamp(advance/stack.y,0.,1.);
        float key = exp(-abs(tip-245.*sin(paper.x*2.8-.36*i))*.0013);
        vec3 sheet = mix(inks.edge*1.28+inks.sheet*.093,inks.night*2.,smoothstep(-.48,1.,i*.125));
        sheet *= (.065+.88*smoothstep(-.11,.86,v))*(.22+.98*key);
        sheet += (inks.edge*.43+inks.sheet*.08)*exp(-abs(side)*.034);
        vec3 rim = mix(inks.edge*.22,inks.sheet,key);
        float glaze = smoothstep(.09,.64,hinge)*smoothstep(-2.,18.,side);
        vec3 layer = (sheet-sky)*(face-bottom)+(rim-sheet)*(lip*glaze);
        c += layer*clamp(.5+side/width,0.,1.);
    }
    return max(c,0.);
}

float screenprint(vec2 pt, float amount, float grain) {
    vec2 q = fract(pt)-.5;
    float d = length(q)-.651*amount;
    return cover((d + .044*grain)*19.);
}

vec3 offset(vec2 p, vec2 st, float grain) {
    vec2 radial = p-vec2(-184.+288.*sin(paper.x*.83),-528.-164.*cos(paper.x*1.12));
    float dist = length(radial);
    float radius = 1250. + 185.*sin(paper.x*1.6) - 174.*press.y + 93.*paper.z + 418.*paper.y;
    vec2 dots = mat2(.866,.5,-.5,.866)*st/19.;
    vec3 rust = inks.foil*.86;
    vec3 coal = ink + inks.foil*.002;
    vec3 c = mix(coal,rust,screenprint(dots, .81*(1.-smoothstep(radius-130.,radius+491.,dist))-.06, grain));
    float fade = smoothstep(90.,452.,p.y+130.*cos(paper.x*2.1));
    vec3 iris = mix(rust,inks.sheet*vec3(.16,.18,.038)+inks.foil*1.05,screenprint(dots,1.22*fade-.04,grain));
    iris = mix(iris,coal,screenprint(dots.yx+.5,1.18*(1.-smoothstep(-1170.,-300.,p.y)),grain));
    c = mix(c,iris,cover(dist-radius+grain*2.));
    c = mix(c,inks.sheet*.24+inks.foil,ribbon(dist-radius,3.));
    return c;
}

#include "plates.glsl"

vec4 history(float pos) {
    return textureLod(trail,vec2(.5,clamp(pos,.5/256.,255.5/256.) + float(head)/256.),0.);
}

float swell(float grow, float channel) {
    return 1. + grow*(channel-.66)*1.14;
}

vec3 exhaust(vec3 c, vec2 p) {
    float fade = smoothstep(-80.,48.,p.x);
    if (fade==0.) return c;
    float x = max(0.,p.x), y = p.y;
    float axle = 14.*model + .023*x;
    float d = abs(y) - axle;
    float jet = exp(-abs(d)*.04 - x*.002) * fade*press.w;
    vec3 glow = (inks.foil*.54+inks.sheet*.06) * jet*(1.-.66*occupied);
    float radius = 6.*model + mix(.006,.016,vigor)*x;
    float blur = px*.62 + x*mix(.002,.00056,occupied);
    const float center = 14., spread = 86.;
    float reach = radius*swell(1.,1.) + center + spread + blur;
    if (x==0. || abs(d)>reach) return c+glow;

    float pos = (x-press.x+8.)/4096.;
    vec4 pulse = history(pos);
    vec4 pre = history(pos-.009);
    vec4 post = history(pos+.009);
    vec4 wave = (.5*pulse + .25*(pre+post))*smoothstep(-48.,48.,fresh-x);
    float channel = y>0. ? wave.r : wave.g;
    float grow = smoothstep(12.,122.,x);
    float r = radius*swell(grow,channel)*(1.-.47*occupied);
    float hit = max(press.z*exp(-x*.007),wave.b);
    r *= 1.-.56*grow*hit;
    float e = smoothstep(0.,9.,x)*heat*(1.-smoothstep(0.,.25,1.-press.w-x*.00021));
    float plume = e * (1.-smoothstep(r-blur,r+blur,abs(d)));
    vec3 pigment = medium==sunStock || medium==woodStock ? ink :
                   medium==cardStock ? inks.foil+inks.sheet*.2 : inks.foil;
    pigment = mix(pigment,inks.foil,wash);
    float edge = d-r;
    if(y>0. && abs(edge-center)<spread) {
        vec2 uv = vec2(x*.022,d*.063);
        uv.x += .43*floor(uv.y);
        float seed = noise(uv);
        float dot = cover((length(fract(uv)-.5)-.24)*15.);
        float stipple = smoothstep(.74,1.1,seed+1.7*(wave.a-.32));
        float etched = dot*stipple*exp(-abs(edge-17.)*.027)*grow*e;
        c = mix(c,inks.sheet*.35,etched*(1.-rail*(1.-smoothstep(320.,1250.,x))));
    }
    c = mix(c, pigment*(1.-.71*occupied), plume);
    c += glow;
    float core = max(hit,exp(-x*.004));
    c = mix(c, inks.sheet*(1.4-1.06*occupied), ribbon(d, 2.*model+1.+x*.0006+2.*hit)*e*(medium==sunStock ? mix(1.,core,wash) : core));
    return c;
}

vec3 printAt(vec2 p, vec2 screen, float fiber) {
    if(medium==silkStock) return silk(p);
    if(medium==cardStock) return leaves(p);
    if(medium==sunStock) return offset(p,screen,fiber);
    if(medium==woodStock) return woodcut(p,fiber);
    return intaglio(p);
}

void main() {
    px = 2160. / uSize.y;
    vec2 screen = (uv - .5) * uSize * px;
    float slope = mix(flight.z,.303+.012*sin(paper.x*.48),rail);
    vec2 axis = normalize(vec2(1., slope));
    vec2 across = vec2(-axis.y,axis.x);
    vec2 anchor = flight.x*axis+flight.y*across;
    vec2 arrival = vec2((.294+.042*sin(paper.x*.46))*uSize.x*px,1069.-.46*clearance);
    vec2 local = screen-mix(anchor,arrival,rail);
    vec2 p = vec2(-dot(local,axis),dot(local,across));
    float x = max(p.x,0.);
    float curve = .000033+.000029*flight.w+.000021*cos(paper.x*1.4);
    p.y -= mix(curve,-.000022+.000004*flight.w,rail)*x*x;
    hinge = heat = 1.;
    medium = stock;
    if (previous>=0 && wipe==0 && age<1.) {
        float turn = age-.055*smoothstep(-1600.,2700.,p.x);
        float fold = smoothstep(0.,.103,turn);
        float open = smoothstep(.103,.35+.15*smoothstep(-800.,2300.,p.x),turn);
        hinge = 1.-fold + open + .076*smoothstep(.5,1.,open)*(1.-smoothstep(.46,.88,turn));
        heat = smoothstep(0.,.44,hinge);
        if (turn<.103) medium = previous;
    }
    wash = 0.;
    float veil = 0.;
    if (wipe==2 && age<2.) {
        float pass = age-.42*smoothstep(-1500.,1500.,p.y);
        if (pass<.78) medium = previous;
        veil = 1.-smoothstep(0.,.78,abs(pass-.78));
        wash = veil;
    }
    if(wipe==1 && age<1.75) {
        float pass = smoothstep(.0,.73,age-.99*smoothstep(-1610.,1610.,p.y));
        wash = stock==etchedStock ? pass : 1.-pass;
        if(stock==etchedStock) medium = previous;
    }
    model = mix(1.,.375,rail);
    vec2 stockUV = p / vec2(1.,max(.0001,hinge));
    float fiber = noise(screen / 2.) - .5;
    vec3 c = printAt(stockUV,screen,fiber);
    if(wipe==1 && wash>0.) c = mix(c,intaglio(p),wash);
    if(veil>0.) c = mix(c,inks.night+inks.body*.036+inks.edge*.052,veil);
    c = mix(vec3(.003,.011,.026),c,smoothstep(0.,.25,hinge));
    if (heat<1.) {
        c += vec3(.14,.35,.63)*(1.-heat)*exp(-abs(p.y)*.009-abs(p.x+157.)*.002);
        c = mix(c,inks.sheet,ribbon(p.y,2.+4.*(1.-hinge))*(1.-heat));
    }
    if (occupied>0.) {
        vec3 velvet = inks.night*.59+inks.body*.012+inks.edge*.021*exp(-abs(p.y)*.0017);
        c = mix(c,velvet+c*.009,occupied);
        c = returnWake(c,screen);
        c = scoreWake(c,p);
    }
    c = upperWake(c,local);
    c = exhaust(c,p);
    px /= model;
    c = dart(c,p/model);
    px *= model;
    c *= (1. + fiber*.19) * (1.-occupied*.52);
    for(int i=0;i<uCount;i++) {
        vec4 box = uWindows[i];
        vec2 delta = (abs(uv-box.xy-.5*box.zw)-.5*box.zw)*px*uSize;
        float edge = max(delta.x,delta.y);
        c *= 1.-.38*uWindowInfo[i].y*exp(-max(0.,edge)*.076);
    }
    color = vec4(c,1.);
}
