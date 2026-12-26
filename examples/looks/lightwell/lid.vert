#version 430
#include "light.glsl"
out vec2 sampleAt;
out float offset;
flat out vec2 profile;

void main() {
    int i = gl_InstanceID / 4;
    if (i >= uCount) {
        gl_Position = vec4(2., 2., 2., 1.);
        return;
    }
    int side = gl_InstanceID % 4;
    vec4 rect = uWindows[i];
    vec2 scale = vec2(uSize.x / uSize.y, 1.) * 2160.;
    vec2 a = rect.xy * scale;
    vec2 b = (rect.xy + rect.zw) * scale;
    vec2 dir = vec2(side == 1 ? 1 : side == 3 ? -1 : 0, side == 2 ? 1 : side == 0 ? -1 : 0);
    vec2 tangent = vec2(-dir.y, dir.x);
    vec2 corner = 0.5 * (a + b + (dir + tangent * (float(gl_VertexID % 2) * 2. - 1.)) * (b - a));
    float run = max(0., dot(vec2(.392, .43) * scale - corner, dir));
    float lip = 2.75 + run * 0.013;
    profile = vec2(lip, uWindowInfo[i].y);
    offset = (lip + 14.) * float(gl_VertexID / 2);
    vec2 p = corner + dir * offset;
    sampleAt = (p + dir * 6.) / scale;
    gl_Position = vec4(2. * p / scale - 1., 0., 1.);
}
