float line(float field, float pitch, float w) {
    float d = abs(fract(field/pitch+.5)-.5)*pitch;
    return cover(d-w);
}

vec3 intaglio(vec2 p) {
    float course = p.x*.0017;
    float crest = 107.*sin(course-paper.x*.63)+87.*sin(1.8*course+.6-paper.x*1.13);
    float h = (p.y-crest*.45)/820.;
    vec3 midnight = inks.night*.5;
    vec3 sea = mix(inks.body,inks.edge,.54);
    vec3 c = mix(midnight,sea*.54,exp(-abs(h)*1.9));
    float relief = p.y+396.+crest+48.*paper.z;
    float cut = relief + 193.*sin(relief*.0023+course*.61-paper.x*.38);
    int bank = clamp(int(abs(cut)/69.),0,15);
    float note = flutes[bank].x;
    float etched = line(cut,24.,1.48+2.4*note);
    float cold = smoothstep(-820.,60.,relief);
    vec3 copper = mix(inks.foil,inks.sheet*.54,cold);
    vec3 below = mix(midnight,sea*.07,cold);
    below += copper*etched*(.024+.194*cold+.28*note);
    c = mix(c,below,cover(relief));
    float upper = p.y-528.+162.*sin(course*.76+paper.x*.6);
    int high = clamp(int(upper/53.),0,15);
    float chime = flutes[high].y;
    vec3 echo = mix(inks.edge*.17,inks.sheet*.084,chime);
    c = mix(c,midnight+echo*line(upper,19.,1.72+2.55*chime)*exp(-max(upper,0.)*.0023),cover(-upper));
    c = mix(c,copper,ribbon(relief,3.5));
    return c;
}

float tooth(float x) {
    return abs(fract(x)-.5);
}

float chisel(float x) {
    return 74.*tooth(x*.0041)+32.*tooth(x*.011)+13.*tooth(.021*x);
}

vec3 woodcut(vec2 p,float fiber) {
    float q = p.x+.28*p.y;
    float sky = p.y-683.+77.*paper.z;
    vec3 field = mix(inks.foil,inks.sheet*.65,cover(sky));
    float grain = fiber*5.;
    float pass = q-240.*sin(paper.x*.63);
    float a = pass+1264.;
    float b = pass-315.;
    float back = min(abs(a)*.49,145.+abs(b)*.35);
    float depth = -p.y - 124. - back - chisel(pass) + grain;
    vec3 distant = inks.edge*.12+inks.sheet*.013;
    field = mix(field,distant,cover(-depth));
    float front = q-500.*sin(.82*paper.x)+1172.;
    float shelf = min(.83*abs(front),162.+.51*abs(front-1846.));
    float rise = -p.y-167.-shelf+grain-106.*press.y;
    float ridge = rise-chisel(front*.77);
    float plane = front + .19*rise;
    float stria = plane - .38*rise;
    float stroke = 221.*tooth(stria*.0047)+118.*tooth(stria*.0089)+61.*tooth(stria*.024);
    float shade = plane+chisel(rise)-22.;
    vec3 rock = mix(ink+inks.night*.34,inks.body*.083,cover(shade));
    float snowline = rise+stroke+.09*abs(plane);
    float snow = cover(snowline-206.+99.*smoothstep(-21.,25.,plane)+grain);
    rock = mix(rock,inks.sheet*.26+inks.edge*.24,snow);
    field = mix(field,rock,cover(-ridge));
    float knife = p.y+608.+.54*abs(q+417.-720.*sin(.71*paper.x))+chisel(q);
    return mix(field,ink,cover(knife+grain));
}

vec3 scoreWake(vec3 c,vec2 p) {
    if(occupied<=0. || p.x<55.) return c;
    float signY = sign(p.y);
    float pitch = 3.+.0057*p.x;
    float distance = abs(p.y)-.031*p.x-10.;
    float slot = distance/pitch;
    c = mix(c,inks.night*.55,occupied*smoothstep(55.,548.,p.x)*(1.-smoothstep(7.,18.,slot)));
    if(slot<0. || slot>=16.) return c;
    int band = int(slot);
    float amplitude = signY>0. ? flutes[band].x : flutes[band].y;
    float d = abs(fract(slot)-.5)*pitch;
    float reveal = smoothstep(180.,2090.,p.x)*heat*occupied*(1.-smoothstep(11.,16.,slot));
    vec3 key = mix(inks.edge*.17,inks.sheet*.38,amplitude*amplitude);
    float w = (1.+5.8*amplitude)*(.78+.22*sin(p.x*.031+3.*slot+paper.x*2.));
    return mix(c,key,cover(d-w)*reveal*(.09+.82*amplitude));
}

vec3 upperWake(vec3 c,vec2 local) {
    float x = -local.x;
    if (x<20. || abs(local.y)>95. || rail<.01) return c;
    float across = x/(2160.*uSize.x/uSize.y);
    float at = clamp(x*.0065,.0,14.999);
    int i = int(at);
    vec2 pulse = mix(flutes[i],flutes[i+1],smoothstep(.0,1.,fract(at)));
    float arc = 1.-exp(-x*.0035);
    float center = arc*(-2.+15.*sin(.008*x-.46*paper.x)+7.*(pulse.r-pulse.g));
    float range = 4.+arc*(8.+7.*pulse.x);
    float s = (local.y-center)/range;
    float t = round(s);
    if (abs(t)>3.) return c;
    float strength = t>0. ? pulse.x : pulse.y;
    float fade = smoothstep(24.,189.,x)*(1.-smoothstep(.31,.66,across));
    fade *= rail*press.w*exp(-abs(t)*.6);
    float score = cover(abs(s-t)*range-.82-2.3*strength);
    return mix(c,mix(inks.edge*.14,inks.sheet*.29,strength),score*fade*(.2+strength*.54));
}
