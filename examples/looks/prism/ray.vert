#version 430
#include "light.glsl"
#include "state.glsl"
uniform sampler2D packet;
out vec3 energy;
out float dist;

float hash(float n) {
    uint v = uint(n) * 7211171u + 47913u;
    v = (v ^ (v >> 17)) * 1856167u;
    return float(v ^ (v >> 13)) / 4294967296.;
}

vec3 dye(float f) {
    vec3 flame = vec3(1.73, .016, .031);
    vec3 amber = vec3(1.55, .49, .034);
    vec3 jade = vec3(.33, .89, .55);
    vec3 ice = vec3(.035, .82, 1.69);
    vec3 deep = vec3(.02, .34, .52);
    vec3 warm = mix(flame, amber, smoothstep(.115, .271, f));
    vec3 cold = mix(ice, deep, smoothstep(.546, .773, f));
    return vec3(.90185, 1.1642, .86358) *
           mix(mix(warm, jade, smoothstep(.32, .417, f)), cold, smoothstep(.402, .49, f));
}

float voice(float f, float travel, int channel) {
    float age = uNowRow + travel / 120. - (f < .405 ? 2. : .5);
    vec4 cell = textureLod(uHistory, vec2(f, (age + .5) / 256.), 0.);
    float tone = cell[channel + 2];
    float peak = max(0., 1. + .11 * log2(max(.0001, cell[channel])));
    return (.22 * tone * tone + .78 * peak * peak) * (.85 + .3 * f);
}

float delay(float d) { return (max(0., d) * .01 + .5 + (uLead >= .14 ? 2. : 0.)) / 150.; }

vec4 sound(float d) { return textureLod(packet, vec2(delay(d), .25), 0.); }

vec3 tone(float f, float d) {
    vec4 chord = textureLod(packet, vec2(delay(d), .75), 0.);
    float note = smoothstep(.19, .63, chord.y) * smoothstep(.14, .5, chord.w);
    float band = clamp(.365 + 1.74 * (chord.z - .4), .04, .83);
    return mix(dye(f), dye(band), note);
}

vec2 guide(Guide g, float t, float f, float side, int ch, out vec2 n) {
    vec2 axis = g.line.zw - g.line.xy;
    float run = length(axis);
    t = smoothstep(0., 1., t);
    vec2 pos = mix(g.line.xy, g.line.zw, t);
    n = axis.x > 0. ? vec2(0., 1.) : vec2(1., 0.);
    vec2 ends = run * vec2(t, 1. - t);
    vec2 arc = max(vec2(0.), abs(g.turn) - ends) / max(vec2(.001), abs(g.turn));
    vec2 bend = g.turn * arc * arc * .25;
    pos += n * (bend.x + bend.y) + n.yx * (abs(bend.x) - abs(bend.y));
    float d = pos.x + 2160. - pos.y;
    float knot = dot(g.knots, exp(-ends / (52. + .96 * g.gap)));
    float open = clamp(1. - knot, 0., 1.);
    float p = 2. * f - 1.;
    float z = 2. * hash(f * 197.) - 1.;
    float sway = .0032 * d + .55 * phase;
    float folded = sin(.0053 * d + .4 * sin(phase)) * (z < -.61 ? -.82 : 1.);
    float fan = p * .34 + .085 * z + .05 * side * wide + .07 * p * p;
    pos += n * g.gap * open * (.17 * sin(sway) + fan * folded);
    n = normalize(n + n.yx * dot(arc * sign(g.turn), vec2(1., -1.)));
    d += 78. * p;
    vec4 pulse = sound(d);
    float head = pulse.x * (.38 + .62 * pulse.x);
    float balance = mix(1., mix(.48, 3.1, smoothstep(.18, .69, f)), pressure);
    float gain = mix(.03, .008, pressure) + head * mix(2.15, .72, pressure);
    float weight = mix(.19, .62, smoothstep(14., 95., g.gap)) * (.45 + .55 * open + dot(arc, arc));
    float light = g.light * mix(.045, 1., tiled) * weight * (48. / float(rays));
    energy = tone(f, d) * voice(f, d, ch) * balance * gain * light * (1. + 1.8 * fill);
    return pos;
}

void refractPanes(vec2 origin, float travel, float f, inout vec2 pos, inout vec2 dir, inout vec3 hue) {
    for (int rank = 0; rank < uCount; rank++) {
        int i = traversal[rank];
        if (i >= uCount) continue;
        if (uWindowInfo[i].x == leadID || dir.x < .09) continue;
        vec4 box = uWindows[i] * (2160. / uSize.y) * uSize.xyxy;
        float toFace = max(0., box.x - origin.x) / dir.x;
        float depth = box.x + box.z - max(origin.x, box.x);
        if (depth < 0. || toFace >= travel) continue;
        vec2 a = origin + toFace * dir;
        float y = 2. * (a.y - box.y) / box.w - 1.;
        float amount = (1. - tiled) * uWindowInfo[i].y * smoothstep(0., 240., depth) *
                       (1. - smoothstep(.84, 1., abs(y)));
        if (amount <= 0.) continue;
        float incident = atan(dir.y, dir.x);
        float inside = mix(incident, .64 * incident - .23 * y, amount);
        vec2 ray = vec2(cos(inside), sin(inside));
        float h = y + 2. * depth * ray.y / (box.w * ray.x);
        float remaining = depth * (1. - .064 * min(1., h * h)) / ray.x;
        float border = ray.y > 0. ? box.y + box.w - a.y : a.y - box.y;
        remaining = min(remaining, max(0., border) / max(.001, abs(ray.y)));
        float tangent = 1.29 * inside - .425 * clamp(h, -1., 1.) - .27 * (f - .4);
        float outside = mix(incident, tangent, amount);
        vec2 beyond = vec2(cos(outside), sin(outside));
        float after = travel - toFace - remaining;
        vec2 b = a + remaining * ray;
        pos = b + min(0., after) * ray + max(0., after) * beyond;
        hue = min(vec3(8.), hue * (1. + amount * (5.3 * exp(-abs(after) * .011) - .12)));
        origin = b;
        travel = after;
        dir = after < 0. ? ray : beyond;
        if (after < 0.) break;
    }
}

void optic(float t, float f, float p, float side, out vec2 pos, out vec2 n, out float path,
           out vec3 hue) {
    vec2 nx = vec2(cos(tilt), sin(tilt)), ny = vec2(-nx.y, nx.x);
    float height = lens.w;
    float y = clamp((beamY - lens.y) / height, -.63, .63);
    float curve = mix(.92, .116, desk);
    vec2 a = lens.xy + ny * (height * y + side * 4.9 * wide) - nx * lens.z * (1. - curve * y * y);
    vec2 source = vec2(-20., a.y - (.43 + .064 * cos(.78 * phase)) * a.x + side * 23. * wide);
    float h = clamp(.91 * y + .622 * p * spread, -.96, .96);
    vec2 b = lens.xy + ny * h * height + nx * lens.z * (1. - curve * h * h);
    float angle = -.245 - .54 * y + .31 * desk + .088 * sin(.79 * phase) -
                  spread * (.87 * p + .61 * p * p + .13 * p * p * p + .069 * (f - .48)) +
                  .004 * side * wide;
    if (grip < 1.) source.y = mix(heightAt(source.x) + side * 7. * wide, source.y, grip);
    vec2 dir = vec2(cos(angle), sin(angle));
    vec2 ab;
    hue = vec3(1.);
    if (t < .25) {
        ab = a - source;
        pos = mix(source, a, t * 4.);
        hue = vec3(.91, .98, 1.) * .034;
        path = length(ab) * t * 4.;
    } else if (t < .5) {
        ab = b - a;
        pos = mix(a, b, t * 4. - 1.);
        path = length(a - source) + length(ab) * (t * 4. - 1.);
        hue = tone(f, path);
        hue *= .026 + .77 * exp(-abs(p + .06 * sin(phase)) * 24.) + .035 * pow(abs(p), 8.);
    } else {
        ab = dir;
        float len = (t * 2. - 1.) * 3540.;
        pos = b + dir * len;
        path = length(a - source) + length(b - a) + len;
        hue = tone(f, path);
        float pupil = 1. - smoothstep(.48, .87, abs(p - .025));
        float focus = 1300. * exp(-1.38 * p);
        float fog = .074 + 1.79 * exp(-abs(len - focus) * .002);
        hue *=
            pupil *
            (.24 + 2.12 * exp(-abs(p - .2 - .13 * sin(phase)) * 17.) + .83 * exp(-abs(p + .19) * 26.)) *
            fog;
        if (tiled < .999) refractPanes(b, len, f, pos, ab, hue);
    }
    vec4 pulse = sound(path);
    float packetHead = pulse.x * pulse.x;
    hue *= mix(.56 + 5.9 * packetHead, .008 + .24 * packetHead, pressure);
    hue *= mix(1., t < .25 ? .75 : .045, tiled);
    if (t >= .25)
        hue *= (.49 + .69 * spread) * (1. + 1.64 * fill + lift * .57);
    else
        hue *= 1. + .84 * fill;
    hue *= grip * grip;
    n = normalize(vec2(-ab.y, ab.x));
}

void main() {
    int i = uKind == 0 ? gl_InstanceID % rays : gl_InstanceID;
    int ch = i & 1;
    float side = ch == 0 ? 1. : -1.;
    dist = 2. * float(gl_VertexID & 1) - 1.;
    float halfWidth = 4.;
    vec2 pos, n;
    float path;
    if (uKind == 0) {
        int band = (19 * i + 10) % 48;
        float f = (float(band) + .5) / 48.;
        pos = guide(guides[gl_InstanceID / rays], float(gl_VertexID / 2) / 64., f, side, ch, n);
        halfWidth = 3.8 + 4.3 * hash(band);
    } else if (i < fanRays) {
        float f = (float(i / 2) + .5) / float(fanRays / 2);
        float p = 2. * fract(float(i / 2) * .618034 + .086 * hash(i / 2)) - 1.;
        float t = float(gl_VertexID / 2) / 48.;
        vec3 hue;
        optic(t, f, p, side, pos, n, path, hue);
        vec4 pulse = sound(path);
        float blur = 1. + shutter * smoothstep(.25, .68, t);
        halfWidth = (3.1 + 4.3 * hash(i)) * (.69 + .84 * pulse.z + .49 * pulse.x) * blur;
        energy = hue * voice(f, path, ch) * 1.16 / blur;
    } else {
        float f = (float(i - fanRays) + .5) / float(freeRays);
        float x = mix(-20., 2160. * uSize.x / uSize.y + 20., float(gl_VertexID / 2) / 48.);
        pos = vec2(x, heightAt(x) + (hash(i) - .5) * .014 * x + side * 7. * wide);
        n = vec2(0., 1.);
        vec4 pulse = sound(x);
        halfWidth = (4. + 3. * hash(i)) * (.8 + .75 * pulse.z);
        float light = (.42 + 2.8 * pulse.x * pulse.x) * (1. - grip) * (1. - grip);
        energy = vec3(.32, .39, .47) * voice(f, x, ch) * light;
    }
    float aa = max(1., 2160. / uSize.y * .45);
    pos += n * (halfWidth * aa * dist);
    energy /= aa;
    gl_Position = vec4((pos * (uSize.y / 2160.) / uSize) * 2. - 1., 0., 1.);
}
