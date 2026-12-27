struct Sprite {
    vec4 axis;
    vec4 tint;
};

const int limit = 182000;

#ifndef FIBER
const ivec2 grid = ivec2(4, 2);
const int tiles = grid.x * grid.y;
layout(std430)
#ifndef EXPOSE
    readonly
#endif
    buffer Grains {
    vec4 axes[limit];
    vec4 tints[limit];
    uint totals[tiles];
    int indices[tiles / 2 * limit];
};

int address(int tile, int rank) {
    return (tile / 2) * limit + (tile % 2 == 0 ? rank : limit - 1 - rank);
}
#endif

#ifndef EXPOSE
out vec2 local;
flat out vec3 light;
flat out float span;

void drawSprite(Sprite star, bool silk) {
    light = star.tint.rgb;
    span = star.tint.a;
    vec2 corner = vec2((gl_VertexID & 1) * 2 - 1, (gl_VertexID & 2) - 1);
    local = silk ? vec2(0., corner.x * 2.) : corner * vec2(span + 2., 2.);
    vec2 offset = mat2(star.axis.zw, -star.axis.w, star.axis.z) * local;
    gl_Position = vec4(2. * (star.axis.xy + offset / uSize) - 1., 0., 1.);
}
#endif
