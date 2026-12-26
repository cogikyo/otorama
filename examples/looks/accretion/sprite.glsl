struct Sprite {
    vec4 axis;
    vec4 tint;
};

const int limit = 182000;

#ifndef FIBER
layout(std430)
#ifndef EXPOSE
    readonly
#endif
    buffer Grains {
    vec4 axes[limit];
    vec4 tints[limit];
};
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
