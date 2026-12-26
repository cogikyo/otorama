const vec2 screen = vec2(3840.,2160.);
const float pi = 3.14159265359;
const float tau = 2.*pi;
const int strips = 510;
const int simple = 186;

struct Fish {
    vec2 pos;
    float heading;
    float speed;
    float turn;
    float power;
    float burst;
    float push;
    float swim;
    float ripple;
    float spray;
    float travel;
    float patrol;
    vec2 eddy;
    float current;
};

struct Course {
    vec4 lane;
    vec4 next;
    vec2 a;
    vec2 b;
    vec2 before;
    vec2 after;
    float entry;
    float t;
    float width;
    float contact;
    float decision;
    float bias;
};

layout(std430)
#ifndef UPDATE
    readonly
#endif
    buffer Pool {
    vec4 pose[6];
    vec4 stroke[6];
    vec4 heads[6];
    vec4 spine[6][73];
    Fish fish[6];
    float course[6][92];
    vec4 past[64];
    vec3 drive;
    vec3 pan;
    vec3 lastPeak;
    vec3 wait;
    vec3 hits;
    vec2 pressure;
    float stereo;
    float quiet;
    float awake;
    float tension;
    float scatter;
    float pause;
    float ids[16];
    vec2 source;
    float startle;
    float opening;
    float rise;
    float hold;
    float cool;
    vec4 panes[16];
    Course track[6];
    float shoal;
    int cursor;
};
