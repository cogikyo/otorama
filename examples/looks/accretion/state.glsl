struct Hit {
    float age;
    float size;
    float heat;
    float seed;
};

const int spray = 2048;

layout(std430)
#ifndef STEP
    readonly
#endif
    buffer State {
    double elapsed;
    double impact;
    double driftTime;
    float turn, since, speed, shutter, strength, exposure;
    vec2 centre;
    float hole, bank, incline;
    float spin, hit, pressure, tension, power;
    float cover, tilt, focus, veil;
    int strike;
    float held[48];
    float treble;
    float rush;
    float activity;
    int hits;
    Hit events[8];
};
