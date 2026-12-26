#version 430
#include "lab.glsl"
#include "state.glsl"
in vec2 uv;
out vec2 field;

void main() {
    field = vec2(0.);
    if (paneCount > 1) {
        vec2 p = uv * screen;
        field = vec2(5000.);
        for (int i = 0; i < paneCount; i++) {
            vec4 rect = panes[i].rect;
            vec2 q = abs(p - rect.xy) - rect.zw;
            field = min(field, vec2(edgeDistance(p, rect), max(q.x, q.y)));
        }
    }
}
