#version 430
#include "light.glsl"
#include "state.glsl"
in vec2 uv;
uniform sampler2D distanceMap;
out vec4 color;

void main() {
    vec2 rel = uv * screen - box.xy;
    float d = edgeDistance(uv * screen, box);
    float walls = texture(distanceMap, uv).r;
    float edge = max(1., 2160. / uSize.y);
    float fade = mix(smoothstep(56., 181., d), smoothstep(15., 1630., d), room);
    float shade = mix(.98, mix(.055, .55, room), fade);
    float contact = .87 * (1. - smoothstep(0., mix(29., 154., room), d));
    shade = mix(shade, contact, paper());
    shade = mix(1., shade, smoothstep(-edge, edge, d));
    float opening = smoothstep(32., 195., walls - max(0., d)) * (1. - free);
    shade *= 1. - .95 * opening;
    float incidence = max(0., dot(rel / box.zw, vec2(-0.8, 0.6)));
    vec3 glint = (.42 * glass.body + .105 * glass.sky) * (0.20 + incidence * incidence) * free;
    if (abs(d) < 120. && free > .02) {
        for (int i = 0; i < 6; i++) {
            float angle = 2.35619449 - 6.2831853 * heat[i].x;
            vec2 r = rel - radius * vec2(cos(angle), sin(angle));
            glint += (glass.fire + .57 * glass.gold) * exp2(-.000067 * dot(r, r)) * heat[i].y * free;
        }
    }
    float inner = exp2(-abs(d + 2.) * 1.5 / edge) / edge;
    vec3 shadeLight = (.0035 * glass.body + .001 * glass.sky) * exp2(-abs(d) / 60.);
    shadeLight += (.00065 * glass.body + .0005 * glass.sky) * room * fade * (1. - paper());
    color = vec4(glint * (inner + .008 * exp2(-abs(d) / 14.)) + shadeLight, shade) * awake;
}
