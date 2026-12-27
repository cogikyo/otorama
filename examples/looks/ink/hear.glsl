shared vec2 level[48];
shared vec4 bands[192];
shared vec2 tone[192];
const int batch=8;

float mono(int i, int row){
    return dot(texelFetch(uHistory,ivec2(i,clamp(row,0,255)),0).xy,vec2(.5));
}

void measure(int i){
    if(i<48) level[i]=texelFetch(uGlide,ivec2(i,0),0).xy;
    int row=int(roundEven(uNowRow));
    float v=mono(i,row);
    float diff=max(0.,v-mono(i,row+2));
    float preview=0.;
    float treble=0.;
    if(row>=13 && i<13){
        for(int first=0;first<192;first+=batch) for(int j=0;j<batch;j++){
            int k=first+j;
            float x=mono(k,row-1-i);
            preview+=x*x;
            if(k>=128) treble=max(treble,x);
        }
    }
    bands[i]=vec4(v*v,diff*diff,sqrt(preview),treble);
    float held=0.;
    float low=100.;
    for(int k=0;k<5;k++){
        float x=mono(i,row+k);
        held+=x;
        low=min(low,x);
    }
    tone[i]=vec2(.145*held+.275*low,.2*held);
}

void hear(){
    if(uStep==0){
        note=80.;
        pauseAge=impulseAge=scarlet=90.;
        handed=1.;
        editionID=edition;
    }
    vec2 stereo=vec2(0.);
    vec3 peaks=vec3(0.);
    for(int i=0;i<48;i++){
        stereo+=level[i];
        float v=dot(level[i],vec2(.5));
        int j=i<13 ? 0 : i<32 ? 1 : 2;
        peaks[j]=max(v,peaks[j]);
    }
    pan=mix(pan,tanh((stereo.y-stereo.x)/(stereo.x+stereo.y+.03)*8.),.10);
    high=mix(high,tanh(peaks.z*2.3),.18);
    vec4 sum=vec4(0.);
    vec3 total=vec3(0.);
    float strongest=0.;
    float candidate=note;
    float previous=0.;
    for(int first=0;first<192;first+=batch) for(int j=0;j<batch;j++){
        int i=first+j;
        sum.xyz+=bands[i].xyz;
        sum.w=max(sum.w,bands[i].w);
        total[i<51 ? 0 : i<126 ? 1 : 2]+=tone[i].y;
        if(i>=46 && i<132){
            float strength=tone[i].x*(.76+.006*float(i-46));
            if(abs(float(i)-note)<3.) previous=max(previous,strength);
            if(strength>strongest){
                strongest=strength;
                candidate=float(i);
            }
        }
    }
    float rms=sqrt(sum.x);
    float flux=sqrt(sum.y);
    float peak=max(peaks.x,max(peaks.y,peaks.z));
    float before=quiet;
    quiet=rms<.0012 && peak<.03 ? quiet+uDt : 0.;
    wake=before>1.8 && quiet==0.;
    impulseAge+=uDt;
    scarlet+=uDt;
    strike=flux>.018+.22*average && rms>.016 && impulseAge>.26;
    if(strike){
        impulseAge=0.;
        impact=.45+.85*tanh(flux/(average+.04));
    }
    average+=.009*(rms-average);
    rise+=.084*(rms-rise);
    build=(rise-average)/(rise+average+.024);
    pauseAge=rise<max(.016,average*.34) ? 0. : pauseAge+uDt;
    float required=max(.081,average*1.47);
    bool confirm=strike && sum.z/13.>required && sum.w>.012;
    red=uStep>=180 && pauseAge<1.48 && (confirm || (rise>required && high>.49)) && scarlet>55.;
    if(red){
        scarlet=0.;
        redCount++;
    }
    press+=.14*(rms/(rms+.062)-press);
    water=min(.91,.2+.56*peaks.x+.26*press+.34*max(build,0.));
    float pace=tanh(peak*5.)*(375.+1070.*press+268.*high+430.*build);
    glide+=.14*(pace-glide);
    if(quiet>.28) glide=0.;
    lift=glide/1180.;
    float b=(total.x-total.z)/(dot(total,vec3(1.))+.001);
    balance=mix(balance,b,.065);
    registerNow=mix(registerNow,clamp((candidate-83.)/39.,-1.,1.),.085);
    bool fresh=strongest>.0008 && strongest>previous*1.16;
    if(fresh){
        waiting=abs(pending-candidate)<3. ? waiting+uDt : 0.;
        pending=candidate;
    } else waiting=0.;
    change=0.;
    if(waiting>.068 || (age<.065 && fresh)){
        change=candidate-note;
        note=candidate;
        hold=waiting;
        waiting=0.;
        if(abs(change)>3.) handed=sign(change);
    } else if(previous>.00045) hold=min(3.,hold+uDt);
    else hold*=.81;
    attackNote=age<.13 && strongest>.0008 && abs(candidate-note)>2. ? candidate : note;
    jumps=mix(jumps,abs(change)>.1 ? 1. : 0.,.047);
    float stable=smoothstep(.12,.64,hold);
    turn=mix(turn,handed*(.19+1.14*stable)+.74*(note-81.)/42.+pan*.48,.073);
    force=mix(force,rms/(average+.027),.11);
    if(quiet==0.) age+=uDt;
}
