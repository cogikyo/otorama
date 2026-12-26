#version 430
#include "light.glsl"
in vec2 uv;
uniform sampler2D paper, wet, dry;
#include "paper.glsl"
out vec4 color;

float compass(vec2 p,vec4 sheet) {
    vec2 delta=p-center;
    float d=length(delta);
    float width=3840./uSize.x;
    float a=mod(atan(delta.y,delta.x)-origin,6.283);
    float r=d+.75*sheet.y+.4*sheet.w+735.-radius;
    float opening=1.-smoothstep(arc*5.63-.18,arc*5.63,a);
    float h=1.-smoothstep(.61,.68+width,abs(r-735.));
    float k=(1.-smoothstep(.6,.76+width,abs(r-710.)));
    float section=(1.-smoothstep(1.52,2.07,a)) + smoothstep(3.9,4.27,a);
    h+=.84*k*section;
    return h*opening*max(.0,.38+sheet.z*.95+sheet.w)*min(1.,2.1/width);
}

void main() {
    vec2 p = vec2(uv.x,1.-uv.y)*vec2(3840,2160);
    vec4 sheet = texture(paper,uv)-.5;
    float tooth = sheet.z;
    float tint = sheet.w;
    vec2 q = uv+sheet.xy*vec2(6.,-6.)/vec2(3840,2160);
    vec4 base = texture(dry,q);
    vec4 wash = texture(wet,q);
    vec3 mass = base.rgb + wash.rgb*(1.+.47*wash.w);
    mass.xy *= exp2(-mass.z*3.9);
    float amount = dot(mass,vec3(1));
    vec3 weights = mass/max(.0001,amount);
    vec3 ground = cream>.5 ? vec3(.84,.756,.61) : vec3(.0065,.015,.036);
    vec3 chalk = cream>.5 ? vec3(.014,.017,.021) : vec3(.91,.89,.77);
    vec3 blue = cream>.5 ? vec3(.008,.102,.205) : mix(vec3(.016,.31,.65),vec3(.003,.067,.256),smoothstep(.11,1.54,mass.y));
    vec3 cinnabar = vec3(.72,.047,.012);
    vec3 absorb = log2(chalk)*weights.x + log2(blue)*weights.y + log2(cinnabar)*weights.z;
    vec3 ink = exp2(absorb);
    float coverage = 1.-exp2(-2.8*max(0.,amount+tooth*.25*min(1.,amount*6.)));
    vec3 stock = ground*max(.18,1.+(cream>.5?.16:.84)*tint+(cream>.5?.12:1.)*tooth);
    stock *= 1.-.31*wash.w;
    stock=mix(stock,chalk,.44*compass(p,sheet));
    vec3 surface = mix(stock,ink,coverage);
    surface *= max(.15,1.+.17*tooth+coverage*(.12*tint-.75*base.a));
    if(turnPage>0.){
        float d=fold(uv);
        float edge=d+6.5*sheet.y+1.65*sheet.z;
        float width=(128.+93.*sin(3.14159*turnPage))*(1.+.22*sin(uv.y*5.+turnPage*13.)+.13*uv.x);
        float curl=clamp(edge/width,0.,1.);
        float crest=sqrt(max(0.,4.*curl*(1.-curl)));
        vec2 roll=uv+vec2(-.928,.372)*width*(1.-curl)*1.6/vec2(3840,2160);
        vec3 back=texture(dry,roll).rgb+texture(wet,roll).rgb;
        vec3 reflected=vec3(.038,.068,.134)+vec3(.23,.22,.20)*back.x+vec3(.061,.113,.185)*back.y+vec3(.19,.028,.012)*back.z;
        if(cream>.5) reflected=ground*.84;
        vec3 foldLight=reflected*max(.1,.26+.71*crest-.32*curl+tint*.23+tooth*.24);
        foldLight+=vec3(.26,.31,.33)*exp(-abs(edge-3.)*.34)*(.92+tooth+tint);
        surface*=1.-.64*exp(-max(0.,edge-width)/76.);
        surface=mix(foldLight,surface,smoothstep(width-2.,width+1.,edge));
        vec3 fresh=ground*max(.18,1.+(cream>.5?.16:.84)*tint+(cream>.5?.12:1.)*tooth);
        fresh*=1.-.72*exp(min(0.,edge)/64.);
        surface=mix(fresh,surface,smoothstep(-1.,1.,edge));
    }
    float peak=max(surface.x,max(surface.y,surface.z));
    float drive=min(.87,peak)/max(.13,1.-peak);
    float tintLoss=.6*smoothstep(1.5,8.,drive);
    vec3 reflectance=clamp(surface/peak-tintLoss,0.,1.)/(1.-tintLoss);
    color = vec4(reflectance*drive,1.);
}
