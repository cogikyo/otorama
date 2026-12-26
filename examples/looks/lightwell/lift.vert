#version 430
#include "lab.glsl"
flat out vec4 joint;
out vec2 coord;

void main() {
    int i = gl_InstanceID / 16, j = gl_InstanceID % 16;
    gl_Position = vec4(2., 2., 2., 1.);
    if (i >= uCount || j >= uCount || i == j) return;
    vec4 a = uWindows[i], b = uWindows[j];
    vec2 lo = max(a.xy, b.xy);
    vec2 hi = min(a.xy + a.zw, b.xy + b.zw);
    bool vertical = hi.y > lo.y;
    if (!vertical && hi.x <= lo.x) return;
    vec2 start = vertical ? vec2(a.x + a.z, lo.y) : vec2(a.y + a.w, lo.x);
    vec2 end = vertical ? vec2(b.x, hi.y) : vec2(b.y, hi.x);
    vec2 span = (end - start) * (vertical ? uSize : uSize.yx);
    float width = span.x * 2160. / uSize.y;
    if (width < 3. || width > 104. || span.y < 4.) return;
    float visible = min(uWindowInfo[i].y, uWindowInfo[j].y);
    joint = vec4(width, vertical ? 1. : 0., visible, vertical ? .43 : .392);
    coord = vec2(gl_VertexID % 2, gl_VertexID / 2);
    vec2 p = mix(start, end, coord);
    gl_Position = vec4(2. * (vertical ? p : p.yx) - 1., 0., 1.);
}
