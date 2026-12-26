#include "state.glsl"
uniform sampler2D record;

const float tau = 6.2831853;
const float needle = .138;
const int directEnd = 152000;
const int echoEnd = 172000;
const int knotEnd = 175000;

float roll(inout uint seed) {
    seed = seed * 747796405u + 2891336453u;
    uint word = ((seed >> ((seed >> 28u) + 4u)) ^ seed) * 277803737u;
    return float((word >> 22u) ^ word) * (1. / 4294967296.);
}

float bell(float d, float s) { return exp2(-d * d / (s * s)); }

float year(float t) { return 4.22 + 35.78 * pow(max(t, 0.), 4.4); }

float bandRadius(float t) { return hole + .035 + 1.18 * t * t; }

float writeOffset(float t) { return bell(t - .83, .048) * (.01 + .018 * rush - .012 * treble); }

vec2 project(float radius, float az, float lift, bool echo) {
    vec2 ring = vec2(-cos(az), -sin(az));
    float z = ring.y * sqrt(1. - incline * incline);
    float r = radius - .035 - .125 * hole * exp2(-max(radius - hole - .035, 0.) * 12.);
    vec2 q = vec2(ring.x, ring.y * incline);
    float b = sqrt(r * r * dot(q, q) + .34 * hole * r * (1. + z) * (1. + z)) / (1. + .305 * z * r);
    float back = smoothstep(-.18, .67, z);
    float edge = hole + .006 + max(radius - hole - .035, 0.) * .25;
    b += lift * back * .57;
    float gap = b - edge;
    vec2 p = normalize(q) * (b + .5 * back * (sqrt(gap * gap + .00021) - gap));
    p.y += lift * (1. - back);
    if (echo) p = ring * (hole + 0.005 + (radius - hole - .035) * 0.058 + lift * 0.18);
    p = mat2(cos(bank), sin(bank), -sin(bank), cos(bank)) * p;
    p.x -= .26 * tilt * smoothstep(.29, 1.1, p.x);
    return p;
}

bool expose(int id, bool silk, float sampleArc, out Sprite star, out bool soft) {
    uint seed = uint(id) * 1699u + (silk ? 1501u : 53003u);
    bool blast = id >= knotEnd;
    bool knot = id >= echoEnd && !blast;
    bool echo = (id < echoEnd && id >= directEnd) || (silk && id < 20);

    float lane = roll(seed);
    float arc = silk ? sampleArc : roll(seed);
    float scatter = roll(seed);
    float luck = roll(seed);
    float mass = roll(seed);
    if (!silk && id < echoEnd && mass < .40) return false;
    float flick = roll(seed);
    float phase = roll(seed);
    if (id % 4 == 0) lane = 0.842 + (lane - 0.5) * 0.082;
    float t = lane;
    if (scatter > 0.44) t = floor(lane * 117.) / 117. + (flick - 0.5) * 0.0009;
    if (knot) t = 0.559 + (lane - 0.5) * 0.006;

    if (silk && id >= 24) t = (float((id - 24) / 4) + 0.37 + 0.26 * mass) / 48.;
    float period = year(t);
    float phaseNow = float(fract(driftTime / double(period)));
    if (!silk) arc = fract(arc + phaseNow);
    float age = arc * period;
    float az = arc * tau + needle;
    float drift = az - tau * phaseNow;
    float tail = luck * luck;
    if (knot) az = needle + tau * since / period - 0.81 * tail + (phase - 0.5) * 0.039;
    if (blast) az = arc * tau + 1.27 * since;

    float row = min(roundEven(turn), turn - age * 60.);
    vec4 note = texture(record, vec2(t, (row + 0.5) / float(textureSize(record, 0).y)));
    float side = mix(-1., 1., step(0.5, phase));
    float signal = mix(note.x, note.y, 0.5 + side * 0.5);
    float height = signal * signal;
    float residual = abs(note.x - note.y);
    float fresh = exp2(-age * 6.);
    float hit = note.z;
    float scar = note.w;

    float radius = bandRadius(t);
    int band = clamp(int(t * 48.), 0, 47);
    float lanePower = held[band];
    float prominence = lanePower - .5 * (held[max(0, band - 2)] + held[min(47, band + 2)]);
    float rise = smoothstep(.36, .88, lanePower + .97 * prominence);
    float pulse = sin(az * 2. + rise * 4. + t * 9.);
    radius += writeOffset(t);
    radius += .018 * rise * rise * (.3 + .7 * pulse) * smoothstep(.10, .45, t);
    float front = hole + 0.029 + since * 0.55;
    float sweep = bell(radius - front, 0.037) * speed;
    float wave = smoothstep(0., 0.065, age) * smoothstep(0., 0.18, period - age);
    float pluck = hit * smoothstep(0., 0.16, age) * exp2(-age * 1.75);
    if (!silk && !knot) radius += pluck * 0.036 * (0.45 - phase) - height * wave * 0.017 * (1. - t);
    float thickness = mix(0.003, 0.054, pow(1. - scatter, 5.)) * (0.6 + radius);
    float fold = sin(az * 3. + radius * 21.) * 0.71 + sin(5. * az - 32. * radius) * 0.29;
    float lift = (flick + phase - 1.) * thickness + fold * (0.003 + 0.011 * radius);
    lift += 0.005 * radius * sin(7. * az + lane * 87.);
    lift += .016 * rise * side * sin(az * 3. + t * 34.) * smoothstep(.17, .42, t);
    lift *= .58 + .42 * smoothstep(.05, .56, abs(sin(az)));
    lift += wave * side * (0.021 * height + 0.036 * residual + 0.029 * scar + 0.016 * sweep) *
            (silk ? 0.19 : 1.);
    if (!silk) lift += wave * (flick - 0.5) * (0.029 * hit + 0.055 * height) * t;
    if (!silk) lift += pluck * (0.045 + 0.019 * scatter) * t;
    if (knot) {
        radius = bandRadius(t);
        lift = (flick + phase - 1.) * (0.007 + 0.034 * tail);
        lift += side * (0.005 + 0.018 * tail) * sin(4.5 * tail);
    }
    if (blast) {
        radius = front + (phase + lane - 1.) * (0.008 + 0.032 * since);
        lift = (scatter - 0.5) * 0.008 + 0.006 * sin(7. * az + since * 2.);
    }

    vec2 p = project(radius, az, lift, echo);
    vec2 pos = centre + p * (uSize.y / uSize);
    float visibility = 1.;
    if (!silk) {
        const float margin = .052;
        if (any(greaterThan(abs(pos - .5), vec2(.5 + margin)))) return false;
        if (echo && sin(az) < .31) return false;
        if (sin(az) < 0. && dot(p, p) < hole * hole) return false;
        for (int i = 0; i < uCount; ++i) {
            vec4 box = uWindows[i];
            vec2 dist = (box.zw * .5 - abs(pos - box.xy - .5 * box.zw)) * uSize / uSize.y;
            float inside = min(dist.x, dist.y);
            if (uWindowInfo[i].y >= .99 && inside > margin) return false;
            visibility *=
                1. - smoothstep(.85, .99, uWindowInfo[i].y) * smoothstep(.034, margin, inside);
        }
    }
    vec2 v = project(radius, az + 0.003, lift, echo) - p;
    vec2 dir = normalize(v);
    float near = max(sin(az), 0.) * radius;
    float blur = smoothstep(0.48, 1.45, near);
    float weight = 0.38 + 0.74 * mass * mass + 1.2 * pow(mass, 18.);
    float width = weight + blur * (3. + 9. * pow(luck, 3.));
    if (knot) width = (1.2 * weight + 1.42 * bell(tail, 0.059)) * (0.84 + 0.16 * sin(az));
    float stop = (0.006 + 0.014 * strength + shutter * shutter * 0.099) * speed;
    float length4k = silk ? 0. : min(63., length(v) * 720000. * (0.00072 + stop * tail * tail));
    if (knot) length4k = 5. + scatter * 14.;
    if (blast) length4k = 3. + mass * 8.;
    float px = max(0.66, width * (uSize.y / 2160.));
    star.axis = vec4(pos, dir * px);
    star.tint.w = length4k * (uSize.y / 2160.) / px;
    soft = px >= 3.;

    vec3 warm = mix(vec3(1., 0.76, 0.52), vec3(1., 0.157, 0.03), smoothstep(0.065, 0.23, t));
    vec3 slate = mix(vec3(0.071, 0.22, 0.40), vec3(0.48, 0.84, 1.), phase * phase);
    vec3 hue = mix(warm, slate, smoothstep(0.27, 0.47, t));
    float ember = bell(t - 0.815, 0.0085);
    hue = mix(hue, vec3(1., 0.136, 0.024), ember);
    float dust = 0.009 + 0.34 * pow(mass, 5.) + 4.1 * pow(mass, 68.);
    float beam = 0.18 + 3.1 * bell(t - 0.09, 0.098) + 1.35 * bell(t - 0.24, 0.066) +
                 2.6 * bell(t - 0.49, 0.028) + 1.77 * ember + 2.2 * bell(t - 0.84, 0.017);
    float waves = sin(4. * drift + 14. * radius) + 0.7 * sin(7. * drift - 33. * radius) +
                  0.21 * cos(11. * drift + 128. * radius);
    float spark = 0.35 + 0.28 * waves + 0.16 * waves * waves;
    float lightSide = 0.75 + 0.49 * cos(az);
    lightSide *= 1. + 2.4 * pow(max(-sin(az), 0.), 6.);
    hue.gb *= 1. + vec2(.16, .28) * cos(az);
    lightSide *= 1. + 2.7 * bell(az - 1.27, 0.95) * bell(t - 0.19, 0.15);
    if (echo) lightSide *= smoothstep(0.31, 0.8, sin(az)) * 0.96;
    if (silk) {
        dust = 0.023 + 1.82 * pow(flick, 4.) *
                           pow(0.5 + 0.5 * sin(drift * (1. + floor(phase * 6.)) + lane * 326.), 2.);
    }

    float gas = 0.16 + 0.31 * strength + wave * height * 1.91;
    gas *= 1. - scar * 0.93;
    gas += fresh * (4.6 * height + 6. * hit);
    vec3 flame = mix(hue, vec3(1.), sweep * 0.69);
    vec3 light = flame * beam * (spark * gas + 1.35 * sweep) * lightSide * dust * (weight / width);
    float chorus = rise * rise * smoothstep(.24, .43, t);
    if (silk && id >= 24) {
        float node = .5 + .5 * cos(drift * 2. + t * 47.);
        light += mix(slate, vec3(.85, .95, 1.), rise * .4) * chorus * (.71 + 1.8 * height) *
                 (.32 + flick) * node * node * (.31 + .69 * smoothstep(.01, .45, abs(sin(az))));
    } else
        light *= 1. + chorus * 1.85;
    float firing = hit * hit * exp2(-age * 0.6) * (0.37 + 1.08 * t);
    firing += pluck * bell(t - 0.829, 0.038) * 1.27;
    if (!echo)
        light +=
            mix(hue, vec3(0.62, 0.83, 1.), 0.22) * firing * (dust + 0.046) * 17. * (weight / width);
    light *= 1. - 0.87 * smoothstep(0.85, 0.96, t);

    if (knot) {
        float shade = 0.23 + 0.77 * smoothstep(-0.94, 0.18, sin(az));
        float cut = smoothstep(0., 0.12, since) * (1. - smoothstep(6.8, 8.5, since));
        light = mix(vec3(1., 0.058, 0.003), vec3(1., 0.68, 0.24), bell(tail, 0.032));
        light *= 2.2 * shade * cut * (0.065 + mass * mass) * (1. - tail) * speed;
    }
    if (blast) {
        float cut = smoothstep(0., 0.12, since) * (1. - smoothstep(0.52, 1.98, since));
        light = vec3(1., 0.94, 0.84) * cut * speed * (0.016 + mass * mass * 1.8);
    }
    if (veil > 0.) {
        float heat = .16 + .84 * smoothstep(.2, .37, t);
        if (echo || knot || blast)
            heat *= .13;
        else {
            float quiet = 1. - smoothstep(.21, .71, strength);
            float outer = smoothstep(.54, .78, t);
            float middle = smoothstep(.24, .46, t) * (1. - outer);
            float turnLight = smoothstep(.65, .96, pos.x);
            light *=
                1. + veil * ((1.6 * quiet + turnLight * 4.) * outer + middle * (1. + 2.3 * quiet));
            float fill = (.072 + quiet * .088 + .09 * rush) * (.32 + spark) * mass * mass;
            light += veil * beam * fill * (middle + (.27 + 1.47 * turnLight) * outer) * hue;
        }
        light *= mix(1., .018 + .982 * heat * smoothstep(.125, .37, length(p)), veil);
    }
    light *= visibility * exposure;
    light *= min(1., width * (uSize.y / 2160.) / px);
    star.tint.rgb = light;
    return silk || any(greaterThan(light, vec3(.0001)));
}
