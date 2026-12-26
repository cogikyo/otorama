layout(std430) buffer Timing {
    float lift;
    float arc;
    float turn;
    float press;
    float glide;
    float water;
    float high;
    float pan;
    float quiet;
    float angle;
    float scarlet;
    float registerNow;
    float hold;
    float jumps;
    float balance;
    float turnPage;
    vec2 center;
    float radius;
    float origin;
    float count;
    float distanceDrawn;
    float coverage;
    float force;
    float change;
    float redCount;
    float liftCount;
    float washes;
    float pages;
    float covered;
    float note;
    float age;
    float blot;
    float absorb;
};

float fold(vec2 uv){
    float across=dot(vec2(1.-uv.x,uv.y)*vec2(3840.,2160.),vec2(.928,.372));
    return across+248.-4880.*smoothstep(0.,1.,turnPage);
}
