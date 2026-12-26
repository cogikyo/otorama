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
    int prev;
    int a;
    int b;
    int next;
    float t;
    float width;
    float contact;
    float decision;
    float bias;
};

struct Grid {
    vec3 x;
    vec3 y;
    vec3 dx;
    vec3 dy;
    int split;
    int branch;
};

layout(std430)
#ifndef UPDATE
    readonly
#endif
    buffer Pool {
    vec4 pose[3];
    vec4 stroke[3];
    vec4 heads[3];
    vec4 spine[3][73];
    Fish fish[3];
    float course[3][92];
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
    Grid grid;
    Course track[3];
    float tiled;
    int cursor;
};
