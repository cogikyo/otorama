const int fibers = 2048;
const int history = 181;
const vec2 screen = vec2(3840., 2160.);

struct Seam {
    vec4 rect;
    float opacity;
    int end;
};

struct Pulse {
    int start;
    int lane;
    float origin;
    float strength;
};

struct Glass {
    vec3 body;
    vec3 sky;
    vec3 pearl;
    vec3 fire;
    vec3 gold;
};

struct Pane {
    vec4 rect;
    vec4 inset;
    float id;
};

layout(std430)
#ifndef UPDATE
    readonly
#endif
    buffer State {
    vec4 box;
    float radius;
    float free;
    float arc;
    float halfLength;
    float vertical;
    float room;
    float phase;
    float tension;
    float awake;
    vec2 flight;
    vec4 heat[6];
    int seamCount;
    Seam seams[120];
    dvec4 bounds;
    dvec4 speed;
    dvec2 corner;
    dvec2 turn;
    double angle;
    float fast;
    float slow;
    float low;
    float presence;
    int last[3];
    int flare;
    Pulse pulses[6];
    vec2 raw[48];
    vec2 rows[history * 48];
    Glass glass;
    float recess;
    int paneCount;
    Pane panes[16];
};

float paper() { return smoothstep(.1, .55, wall_luma); }

float inkWidth(float spread) { return paper() * mix(.85, .36, spread); }

float edgeDistance(vec2 p, vec4 rect) {
    float r = min(radius, min(rect.z, rect.w));
    vec2 q = abs(p - rect.xy) - rect.zw + r;
    return length(max(q, vec2(0.))) + min(max(q.x, q.y), 0.) - r;
}

float folded(float origin) {
    float side = origin < 0. ? vertical : 1. - vertical;
    float onset = clamp(origin * (log(600.) / log(8000. / 30.)), -.5, .5) * side;
    return mix(onset, origin, room);
}
