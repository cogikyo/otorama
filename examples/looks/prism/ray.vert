#version 430
#include "light.glsl"
#include "state.glsl"
uniform sampler2D packet;
out vec3 energy;
out float dist;

const float pi = 3.14159265;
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

vec2 guide(int branch, float s, float f, float side, int ch, out vec2 n) {
    float entry = clamp(beamY, lens.y - .63 * lens.w, lens.y + .63 * lens.w);
    float gap = clamp(2160. - route.y, 12., 106.);
    float r = min(route.x * .4, gap * .44);
    float roof = route.y + gap * .51;
    vec2 elbow = vec2(route.x - 10., roof - r);
    float from = route.x + max(0., elbow.y - entry);
    float x = s - 88.;
    float p = 2. * f - 1.;
    float z = hash(gl_InstanceID / 2) * 2. - 1.;
    float d, weight;
    vec2 pos;
    float colour = 1.;
    if (branch == 0) {
        float u = min(1., s / 60.);
        float turn = clamp((s - 60.) / 28., 0., 1.);
        float run = max(0., x) / 104. * (2160. * uSize.x / uSize.y - elbow.x + 12.);
        d = mix(route.x, from, u) + r * turn * 1.57 + run;
        n = vec2(-cos(turn * 1.5708), sin(turn * 1.5708));
        pos = vec2(elbow.x + run, mix(entry, elbow.y, u)) + n * r;
        float launch = 1. - u;
        pos.x += launch * (r + 10.);
        float facet = sin(pi * u);
        float bend = .55 + .21 * sin(phase * .82) + .63 * z * facet + .42 * z * z;
        float ghost = float(z < -.65);
        float mirrored = -.64 * r * sin(2. * pi * u) * ghost;
        pos += n * (r * .78 * facet * bend + 5. * side * wide * (1. - turn) + mirrored);
        colour = smoothstep(.03, .88, turn);
        float a = run * .0031;
        float shape =
            sin(a + .63 * phase) * .21 + (.31 * p + .095 * z) * cos(a * .64 + .4 * phase) + .105 * p * p;
        float knot = 1. - .86 * fork * exp(-abs(route.z - pos.x) * .007);
        float fan = .39 * p - .13 * z + .073 * z * z;
        float lensing = sin(.006 * run + .23 * sin(phase)) * (.95 - 2. * ghost);
        float folded = fan * lensing + .12 * ghost;
        shape = mix(shape, folded, exp(-run * .0013));
        pos.y += gap * shape * (1. - exp(-run * .012)) * knot;
        pos += n * gap * .094 * sin(pi * turn) * (z - .4 * z * z);
        d += p * min(86., .067 * run);
        float focus =
            1. + 2.6 * pow(sin(pi * turn) * sin(pi * turn), 3.) + .62 * exp(-abs(run - 470.) * .012);
        weight = mix(.095, .34, colour) * (.58 + .52 * knot) * focus;
    } else {
        float bend = branch == 1 ? fork : split;
        float start = from + r * 1.57 + route.z - elbow.x;
        float length = branch == 1 ? roof : 2160. * uSize.x / uSize.y - route.z;
        float run = length * s / 192.;
        d = start + (branch == 1 ? 0. : roof - route.w) + run;
        n = branch == 1 ? vec2(1., 0.) : vec2(0., 1.);
        pos =
            vec2(route.z, branch == 1 ? roof : route.w) + (branch == 1 ? vec2(0., -run) : vec2(run, 0.));
        pos += n * (p * 6. + 1.4 * z + 1.6 * sin(run * .006 + phase + p));
        weight = .08 * bend * smoothstep(1., 48., run);
        if (branch == 1) weight *= 1. - .59 * split * exp(-abs(pos.y - route.w) * .018);
    }
    vec4 pulse = sound(d);
    float head = pulse.x * pulse.x;
    float balance = mix(1., mix(.48, 3.1, smoothstep(.18, .69, f)), pressure * colour);
    float gain = (mix(.006, .00035, pressure) + head * (3.3 - 2.7 * pressure)) * balance;
    energy = mix(vec3(.68, .9, 1.), tone(f, d), colour) * weight * voice(f, d, ch) * gain * tiled *
             (1. + fill * 1.4);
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
        hue *= 1. + amount * (5.3 * exp(-abs(after) * .011) - .12);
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
    n = normalize(vec2(-ab.y, ab.x));
}

void main() {
    int i = uKind == 0 ? gl_InstanceID % 96 : gl_InstanceID;
    int ch = i & 1;
    float side = ch == 0 ? 1. : -1.;
    dist = 2. * float(gl_VertexID & 1) - 1.;
    float halfWidth = 4.;
    vec2 pos, n;
    float path;
    if (uKind == 0) {
        float f = (float(i / 2) + .5) / 48.;
        pos = guide(gl_InstanceID / 96, float(gl_VertexID / 2), f, side, ch, n);
        halfWidth = 3. + 3.32 * hash(i);
    } else {
        float f = (float(i / 2) + .5) / 448.;
        float p = 2. * fract(float(i / 2) * .618034 + .086 * hash(i / 2)) - 1.;
        float t = float(gl_VertexID / 2) / 48.;
        vec3 hue;
        optic(t, f, p, side, pos, n, path, hue);
        vec4 pulse = sound(path);
        float blur = 1. + shutter * smoothstep(.25, .68, t);
        halfWidth = (3.1 + 4.3 * hash(i)) * (.69 + .84 * pulse.z + .49 * pulse.x) * blur;
        energy = hue * voice(f, path, ch) * 1.16 / blur;
    }
    float aa = max(1., 2160. / uSize.y * .45);
    pos += n * (halfWidth * aa * dist);
    energy /= aa;
    gl_Position = vec4((pos * (uSize.y / 2160.) / uSize) * 2. - 1., 0., 1.);
}
