vec3 tint(vec2 ab, float chroma, float value) {
    vec2 tone = ab*(chroma/max(length(ab),.014));
    vec3 rgb = max(vec3(0.),unlab(vec3(.58,tone)));
    return value*rgb/max(rgb.r,max(rgb.g,rgb.b));
}

Inks separate() {
    const vec3 defaults[5] = vec3[5](vec3(17,21,45),vec3(69,90,182),vec3(154,139,238),
                                     vec3(242,147,114),vec3(255,224,187));
    Inks art = Inks(vec3(.002,.009,.024),vec3(.001,.064,2.13),
                    vec3(2.26,.041,.017),vec3(.021,1.48,1.13),vec3(5.50,4.84,3.43));
    bool present = false;
    vec3 dye[5];
    int key = 0, shade = 0, stockWhite = 0;
    for (int i=0; i<5; ++i) {
        vec3 swatch = uAlbum[i];
        if (any(notEqual(round(255.*swatch),defaults[i]))) present = true;
        dye[i] = oklab(lin(swatch));
        if (dye[i].x<dye[shade].x) shade=i;
        if (dye[i].x>dye[stockWhite].x) stockWhite=i;
        if (length(dye[i].yz)>length(dye[key].yz)) key=i;
    }
    if (!present) return art;
    float spread = 0.;
    vec2 second = vec2(0.);
    vec2 primary = dye[key].yz;
    for (int i=0; i<5; ++i) {
        vec2 candidate = dye[i].yz;
        float contrast = length(candidate)*length(primary)-dot(candidate,primary);
        if (contrast>spread) {
            second = candidate;
            spread = contrast;
        }
    }
    float chroma = smoothstep(.005,.041,length(primary));
    float pair = smoothstep(.001,.004,spread);
    if (primary.y>.01 && pair>.6 && second.y<0.) {
        vec2 t = second;
        second = primary;
        primary = t;
    }
    art.body = tint(primary,.06+.203*chroma,1.34+.74*chroma);
    art.night = tint(dye[shade].yz+.54*primary,.142,.028);
    art.sheet = tint(dye[stockWhite].yz,.018,5.3);
    art.edge = tint(mix(primary,dye[stockWhite].yz,.36),.139,1.45);
    vec3 secondInk = tint(primary,.046,2.31);
    if (primary.y<-.009 && length(primary)<.066) secondInk=art.foil;
    art.foil = mix(secondInk,tint(second,.21,2.35),pair);
    return art;
}

void develop() {
    Inks goal = separate();
    float a = uStep==0 ? 1. : 1.-exp(-uDt/1.34);
    inks.body = mix(inks.body,goal.body,a);
    inks.foil = mix(inks.foil,goal.foil,a);
    inks.sheet = mix(inks.sheet,goal.sheet,a);
    inks.edge = mix(inks.edge,goal.edge,a);
    inks.night = mix(inks.night,goal.night,a);
}
