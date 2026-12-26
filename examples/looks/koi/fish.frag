#version 430
#include "lab.glsl"
in vec3 coord, norm;
in float along;
flat in int part,id;
flat in vec4 beatInfo;
flat in vec2 scaleDetail;
#define free (uKind>=2)
out vec4 color;

float hash(vec2 p) {
    uvec2 cell = uvec2(ivec2(p));
    uint bit = (cell.x+157u)*2654435761u + cell.y*1664525u;
    bit ^= bit >> 15;
    bit *= 2891336453u;
    return float(bit ^ (bit >> 16)) * (1./4294967296.);
}

float noise(vec2 p) {
    vec2 f = fract(p), i = floor(p);
    f = f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}

float spot(vec2 p, vec2 center, vec2 r) {
    return 1. - length((p-center)/r);
}

vec3 lacquer() {
    float u = coord.x;
    vec2 p = vec2(u,coord.y*.138);
    vec2 a = p*vec2(47.,58.);
    a += vec2(-p.y*p.y*38.,.23*sin(u*12.));
    a.x += .5*mod(floor(a.y),2.);
    vec2 cell = floor(a);
    vec2 q = fract(a)-.5;
    float seed = hash(cell);
    float arc = q.x + q.y*q.y*.94;
    float shingle = smoothstep(.18,.4,arc)*(1.-smoothstep(.38,.475,arc));
    float scales = smoothstep(.24,.31,u);
    float m = max(spot(p,vec2(.138,.012),vec2(.091,.132)),spot(p,vec2(.32,-.106),vec2(.104,.087)));
    m = max(m,spot(p,vec2(.468,.08),vec2(.121,.141)));
    m = max(m,spot(p,vec2(.622,-.02),vec2(.107,.087)));
    m = max(m,spot(p,vec2(.794,-.05),vec2(.084,.148)));
    m += (noise(p*16.)-.5)*.66 + (noise(p*50.)-.5)*.37 + (seed-.5)*.18*scales;
    float red = smoothstep(-.05,.045,m);
    vec3 n = dot(norm,norm) > 0. ? normalize(norm) : vec3(0.,0.,1.);
    float salt = noise(p*228.);
    float pearl = max(0.,dot(n,normalize(vec3(-.36,.95,.15))));
    float edge = pow(1.-clamp(n.z,0.,1.),2.);
    float sheen = pow(max(0.,dot(n,normalize(vec3(-.38,.76,.55)))),26.);
    float light = (.45+.55*noise(p*9.))*(1.16*pearl*pearl+.31*sheen);
    float heat = .5+.5*sin(p.x*17.+p.y*13.+noise(p*12.)*3.);
    vec3 silk = mix(vec3(.007,.039,.081),vec3(1.63,1.93,2.14),light) + heat*vec3(.08,.09,.092);
    vec3 flame = mix(vec3(.18,.003,.0004),vec3(3.1,.47,.004),light) + heat*vec3(.89,.071,.001);
    vec3 base = mix(silk,flame,red);
    if (!free) base = mix(silk*1.23,vec3(.63+.63*heat+.54*light,.01+.156*light,.001),red);
    if (id == 1) base = mix(vec3(.021,.042,.066),vec3(1.21,.445,.021),red)*(.66+light);
    if (id == 2) base = mix(vec3(.01,.104,1.34),vec3(.36,1.49,1.75),red)*(.54+light);
    vec3 enamel = id==0 ? vec3(1.33,.33,.018) : id==1 ? vec3(1.51,.68,.065) : vec3(.02,.37,1.81);
    vec3 cap = mix(vec3(1.61,1.85,1.63),enamel,smoothstep(.085,.2,u));
    cap = mix(cap,enamel*.18,smoothstep(.39,.79,u));
    base=mix(base,cap,scaleDetail.y*.83);
    float gill = abs(u-.263+.068*coord.y*coord.y);
    float throat = smoothstep(.26,.6,abs(coord.y)) * (1.-smoothstep(1.3,1.69,abs(coord.y)));
    base *= 1.-.82*throat*(1.-smoothstep(.004,.024,gill));
    base *= 1. + scales*((seed-.5)*.78+shingle*.67-.31);
    base *= .66+.58*salt;
    vec3 flash = vec3(.43,.89,1.35)*(edge*(.57+1.73*pearl)+sheen*.44);
    flash += vec3(1.77,.79,.19)*(shingle*scales*smoothstep(.75,.99,seed)*(.34+light));
    flash += (id==2 ? vec3(.06,.56,1.2) : vec3(1.53,.48,.12))*throat*exp(-380.*abs(gill-.009));
    flash += vec3(.201,.4,.51)*(1.-smoothstep(.001,.004,abs(u-.013+abs(coord.y)*.008)));
    flash += vec3(2.5,1.8,.86)*smoothstep(.89,.99,salt)*(.27+edge*4.);
    float seam = abs(.38-noise(p*7.+noise(p*13.)*.42));
    flash += vec3(1.7,.68,.25)*exp(-29.*seam)*(.6+heat*.4)*(.16+edge+.53*sheen);
    float beat = exp(-10.*abs(u-beatInfo.y*2.64));
    flash += vec3(2.4,1.96,1.12)*beat*shingle*scales*(.23+.77*seed);
    return base + flash*(free ? 1. : .47);
}

vec4 veil() {
    float u = coord.x, v = coord.y;
    if (part >= 7) return vec4(vec3(.72,.52,.34)*(1.-u), .28);
    bool tail = part == 1;
    bool ridge = part == 6;
    float k = ridge ? u*35. : v*(tail ? 23. : 19.);
    k += .07*sin(12.*u+v*4.);
    float strength = hash(vec2(floor(k),part));
    float stripe = abs(fract(k)-.5);
    float footprint = fwidth(k);
    float rib = 1.-smoothstep(.05,.18+footprint*.3,stripe);
    rib = mix(rib,.19,smoothstep(.26,.65,footprint));
    float grain = noise(coord.xy*vec2(7.,77.));
    float pleat = .5+.5*cos(9.*v+3.*u+coord.z*2.);
    float root = max(0., ridge ? v : u);
    float side = tail ? abs(v) : abs(v*2.-1.);
    float fringe = smoothstep(.76,1.,side);
    float r = .012 + .095*pleat + .076*grain + rib*(.08+.94*strength);
    r += fringe*fringe*.73 + 1.3*exp(-84.*abs(root-.982));
    r += smoothstep(.72,.98,grain)*3.;
    r *= (1.-.63*root)*(.43+.57*sqrt(root)) + .14;
    r *= smoothstep(.0,.201,1.05-root+.11*strength);
    if (ridge) r *= .41;
    if (tail) {
        r *= 1.+1.6*(1.-smoothstep(.0,.21,root));
        r *= mix(1., .43+1.95*smoothstep(.36,.92,side),scaleDetail.x);
        r += scaleDetail.y*(.19+.22*side)*(1.-smoothstep(.72,1.,u));
    }
    vec3 tint = mix(vec3(.16,.48,1.14),vec3(1.91,1.35,.92),pleat);
    tint = mix(tint,vec3(2.15,.091,.008),smoothstep(.16,.78,-v+pleat*.91)*(1.-.37*root));
    if (id == 1) tint = vec3(1.6,.63,.083);
    if (id == 2) tint = mix(vec3(.02,.21,1.25),vec3(.3,1.4,1.9),pleat);
    return vec4(tint*r, min(.94,r*.61));
}

void main() {
    float fold = smoothstep(.09,.34,beatInfo.z*1.47 - .59*along + .034*coord.y);
    float alpha = (free ? fold : 1.-fold)*beatInfo.w;
    if (part == 0) alpha *= 1.-smoothstep(.938,1.,along);
    if (alpha < .001) discard;
    if (part == 10) {
        float d = length(gl_PointCoord-.5);
        float core = 1.-smoothstep(.11,.49,d);
        float energy = .03 + 1.42*pow(fract(coord.z*82.),4.);
        energy *= smoothstep(0.,.16,coord.x)*(1.-smoothstep(.71,1.,coord.x));
        vec3 light = coord.y > 0. ? vec3(.26,.75,1.18) : vec3(1.4,.293,.04);
        if (id == 2) light = vec3(.073,.62,1.46);
        color = vec4(light*core*energy*(free ? .83 : 6.)*alpha*(1.-scaleDetail.y),0.);
        return;
    }
    vec4 c = part == 0 ? vec4(lacquer(),1.) : veil();
    float beat = exp(-13.*abs(along-beatInfo.y*2.64));
    c.rgb += c.rgb*beat*(part==0 ? .64 : 1.31) + vec3(.87,.64,.38)*beat*beat*c.a*.34;
    if (free && part == 0) {
        vec2 q = coord.xy*vec2(111.,15.);
        q.x += .5*mod(floor(q.y),2.);
        float bead = 1.-smoothstep(.15,.31,length(fract(q)-.5));
        float release = smoothstep(.1,.58,fold);
        c.rgb *= mix(.23+2.86*bead,.91+.26*bead,release);
        c.a *= .86;
    }
    c.rgb *= free ? .94 : 3.54;
    color = c*alpha;
}
