layout(std430)
#ifndef UPDATE
    readonly
#endif
    buffer Motor {
    vec4 drive, steer;
    vec3 lamp;
    float open;
    vec3 amber;
    float phase;
    float ignition;
    float activeLight;
    float flux;
    float dry;
    float speed;
    float velocity;
    float bright;
    float refractory;
    float relief;
    float swell;
    float reserve;
    float lift[8];
    float pressure[43];
    vec4 relays[4];
    vec4 resonance;
    vec4 lantern;
    vec4 orbit;
    vec4 cam;
    float vane[14];
    float rate[14];
    float tint;
};
