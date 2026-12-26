#ifndef UPDATE
readonly
#endif
layout(std430) buffer Signal {
    vec4 first, second;
    float crossing, drive, tension, strike, pan, bass, treble;
    int slots[16];
    ivec2 pair;
    int held, struck, fell, quiet, rest;
    float floorLevel, bassLevel;
    float owners[16];
    vec4 boxes[16];
    vec2 info[16];
    float pitch, pitchSpeed;
    int channels;
    int kickAge;
    vec4 rotation, spin;
    float pulse, rhythm, stroke;
    vec3 colorant;
    vec4 slits[120];
};
