#version 430
#include "lab.glsl"

void main() {
    int i = gl_InstanceID;
    vec4 window = uWindows[i];
    vec2 guard = 10. / uSize;
    vec2 span = window.zw - 2. * guard;
    if (i >= uCount || uWindowInfo[i].y < 1. || min(span.x, span.y) <= 0.) {
        gl_Position = vec4(2., 2., 2., 1.);
        return;
    }
    vec2 corner = vec2(gl_VertexID % 2, gl_VertexID / 2);
    gl_Position = vec4(2. * (window.xy + guard + span * corner) - 1., -1., 1.);
}
