#version 430
#include "light.glsl"
uniform sampler2D plate;
#include "state.glsl"
in vec2 uv;
out vec4 color;
void main() {
    vec2 xy = uv * uSize / uSize.y * 2160.;
    vec2 n = vec2(cos(tilt), sin(tilt));
    vec2 q = (xy - lens.xy) * mat2(n, vec2(-n.y, n.x));
    float y = q.y / lens.w;
    float d = max(abs(q.x) - lens.z * (1. - .92 * y * y), abs(q.y) - lens.w);
    vec3 beam = texture(plate, uv).rgb;
    beam.g = max(beam.g, .98 * min(beam.r, beam.b));
    float i = clamp((beamY - lens.y) / lens.w, -.63, .63);
    float curve = mix(.92, .116, desk);
    vec2 a = q - vec2(-lens.z * (1. - curve * i * i), i * lens.w);
    float h = .91 * i - .04 * spread * sin(phase);
    vec2 b = q - vec2(lens.z * (1. - curve * h * h), h * lens.w);
    if (desk < 1.) {
        float glint = pow(max(0., cos(8. * y + .64 * sign(q.x) + .7 * sin(phase * .43))), 7.);
        vec3 tint = vec3(.24, .55, 1.);
        float facet = max(0., 1. + d / 145.);
        vec3 glass = tint * ((.038 + glint) * exp(-abs(d) / 1.32) + .009 * exp(-abs(d) / 54.));
        if (d < 0.) {
            beam *= mix(.31 + .64 * facet, 1., desk);
            glass += tint * (.034 * pow(facet, 8.) + .006 * facet) * (.18 + glint * 2.);
            vec2 v = vec2(-n.y, n.x);
            vec2 ref =
                uv + (n * (.58 * q.x + 93.) - v * (.6 * a.y - .4 * q.x)) * uSize.y / (2160. * uSize);
            vec3 echo = texture(plate, ref).rgb;
            glass += echo * .075 * (1. - facet * facet);
            float band = d + 43. + 47. * y * y + 29. * sin(phase * .54) * y;
            float wash = .052 * exp(-abs(band) * .35) + .003 * exp(-abs(band - 8.) * .019);
            glass += vec3(.87, .62, .35) * glint * wash;
        }
        glass += vec3(.28, .59, .88) * (.002 + .06 * glint) * exp(-abs(d + 16. - 11. * y) / 4.);
        beam += glass * (1. - desk);
    }
    float flare = 6. * exp(-abs(a.x) * .19 - abs(a.y) * .011) + 1.8 * exp(-length(a) * .022);
    float contact = mix(.34 + 2.2 * strike, .001 + .19 * strike, max(pressure, tiled));
    beam += vec3(.33, .73, 1.2) * flare * contact * (1. - smoothstep(.04, .32, silent));
    float beamLight = exp(-length(b) * .03) + 3.2 * exp(-abs(b.x) * .28 - abs(b.y) * .008);
    beam += vec3(1.56, .82, .42) * beamLight *
            (.16 + .22 * lift + .62 * exitPulse + .48 * (1. - spread)) * (1. - tiled) *
            (1. - .93 * pressure) * (1. - smoothstep(.21, .52, silent));
    if (uCount > 0) {
        float edge = 0.;
        float farSide = 0.;
        for (int i = 0; i < uCount; i++) {
            vec4 w = uWindows[i] * (2160. / uSize.y) * uSize.xyxy;
            vec2 v = abs(xy - w.xy - .5 * w.zw) - .5 * w.zw;
            float d = max(v.x, v.y);
            if (abs(d - 6.) < 12.) {
                edge = max(edge, uWindowInfo[i].y * exp(-abs(d - 3.) * .69));
            }
            if (abs(d) < 28. && xy.x > w.x + w.z * .9)
                farSide = max(farSide, uWindowInfo[i].y * exp(-abs(d - 4.) * .19));
        }
        beam *= 1. + 2.1 * edge * (1. - tiled);
        if (farSide > .012 && tiled < .999) {
            vec2 dx = vec2(.006, 0.);
            vec2 dy = vec2(0., .022);
            vec3 caustic =
                textureLod(plate, uv + dx + dy, 0.).rgb + textureLod(plate, uv + dx - dy, 0.).rgb;
            beam += sqrt(caustic) * farSide * (1. - tiled);
        }
        if (tiled > .001) {
            float gap = clamp(2160. - route.y, 12., 106.);
            float radius = min(route.x * .4, gap * .44);
            vec2 crown = vec2(route.x - 10. - radius * .707, route.y + gap * .51 - radius * .293);
            vec2 h = xy - crown;
            float streak = exp(-abs(h.x + h.y) * .33 - abs(h.x - h.y) * .022);
            vec3 glow = textureLod(plate, crown * uSize.y / (2160. * uSize), 0.).rgb;
            beam += tiled * streak * min(vec3(1.55), glow * .65);
        }
    }
    beam /= 1. + tiled * max(beam.r, max(beam.g, beam.b)) * .42;
    color = vec4(beam, .976) * activeGain;
}
