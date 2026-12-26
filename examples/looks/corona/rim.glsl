const float pi = 3.141592654;

struct Root {
    vec2 position;
    vec2 normal;
    float u;
    float reach;
    float weight;
    int seed;
};

layout(std430)
#ifndef TRACE
    readonly
#endif
    buffer Roots {
    Root roots[];
};

vec2 rim(float u, vec4 rect, float cornerRadius, float bend, float span, out vec2 normal) {
    vec2 straight = 2. * (rect.zw - cornerRadius);
    float r = bend / (pi * .5);
    float x = mod(2. * u * span - bend * .5, span);
    float side = 1. - 2. * step(span, mod(2. * u * span - bend * .5, span * 2.));
    vec2 s = vec2(clamp(x, 0., straight.x), -clamp(x - straight.x - bend, 0., straight.y));
    float angle =
        clamp((x - straight.x) / r, 0., pi * .5) + max(0., (x - straight.x - bend - straight.y) / r);
    normal = side * vec2(sin(angle), cos(angle));
    return rect.xy + side * (s + vec2(-.5, .5) * straight) + normal * cornerRadius;
}
