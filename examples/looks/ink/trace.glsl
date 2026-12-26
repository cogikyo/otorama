struct Stamp {
    vec4 point;
    vec4 motion;
    vec4 tone;
    vec4 last;
    vec4 trail;
};

layout(std430) buffer Traces {
    vec4 pen[840];
};
