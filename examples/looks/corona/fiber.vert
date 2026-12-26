#version 430
#include "light.glsl"
#include "rim.glsl"
#include "state.glsl"
uniform sampler2D bands, notes, distanceMap;
out float lateral, depth;
flat out vec4 state;
flat out vec3 material;
flat out float spread;
flat out vec2 roll;
flat out float weight;

float exposure(vec2 p) { return 1. - smoothstep(27., 56., texture(distanceMap, p / screen).r); }

vec2 direction(vec2 v) { return dot(v, v) > 0. ? normalize(v) : vec2(0.); }

float seed(uint i) {
    i = (i ^ (i >> 16)) * 2246822519u;
    i = (i ^ (i >> 13)) * 3266489917u;
    return float(i ^ (i >> 16)) / 4294967295.;
}

vec2 levels(sampler2D src, float f, float row) {
    vec2 size = vec2(textureSize(src, 0));
    float x = f * (size.x - 1.);
    float a = fract(x);
    vec2 p = (vec2(floor(x), row) + .5) / size;
    vec2 dx = vec2(1. / size.x, 0.);
    vec2 v0 = texture(src, p - dx).xy, v1 = texture(src, p).xy;
    vec2 v2 = texture(src, p + dx).xy, v3 = texture(src, p + 2. * dx).xy;
    return v1 +
           .5 * a * (v2 - v0 + a * (2. * v0 - 5. * v1 + 4. * v2 - v3 + a * (3. * (v1 - v2) + v3 - v0)));
}

vec2 arch(float s, float group, float strand, float scatter, float lift, out float visible) {
    float dir = group < .5 ? -1. : 1.;
    float offset = group < 1.5 ? folded(dir * flight.y) : .289;
    float theta = pi * s;
    float spread = sin(theta);
    float span = mix(.124, 1., room);
    float u = offset + dir * span * ((.102 + .059 * strand) * (-cos(theta)) + .061 * spread * lift);
    if (group > 1.5) u += .032 * spread * span;
    vec2 normal;
    vec2 origin = rim(u, box, radius, arc, halfLength, normal);
    visible = exposure(origin);
    vec2 tangent = vec2(normal.y, -normal.x);
    vec2 gaps = mix(box.xy - box.zw, screen - box.xy - box.zw, step(vec2(0), normal));
    float reach = mix(clamp(dot(normal * normal, gaps) - 3., 4., 510.), 531., free);
    float apex = group < .5 ? 1.37 : group < 1.5 ? .86 : .91;
    float fold = (.81 + .28 * strand + .08 * sin(theta * 3. + flight.x * 7. + strand * 3.));
    float rise = reach * lift * apex * spread * fold * mix(.76, 1., free);
    float twist = .25 * cos(theta * 2. + strand * 2. - flight.x * 4.) + .065 * scatter;
    vec2 pos = origin + rise * (normal + tangent * twist);
    return mix(pos, box.xy + direction(pos - box.xy) * (length(origin - box.xy) + rise), free * free);
}

void main() {
    int id = gl_InstanceID;
    weight = 1.;
    Root root;
    if (uKind >= 4) {
        root = roots[id];
        id = root.seed;
    }
    vec4 seam;
    float opacity;
    if (uKind == 3) {
        int a = 0, b = seamCount - 1;
        for (int j = 0; j < 7 && a < b; j++) {
            int k = (a + b) / 2;
            if (id < seams[k].end)
                b = k;
            else
                a = k + 1;
        }
        if (a > 0) id -= seams[a - 1].end;
        seam = seams[a].rect;
        opacity = seams[a].opacity;
    }
    bool echoes = uKind == 1 || uKind == 5;
    float u = uKind >= 4 ? root.u : fract(float(id) / fibers);
    float row = uKind == 5 ? 1. : echoes ? 1. + floor(float(id) / fibers) : 0.;
    float noise = seed(uint(id));
    float extra = seed(uint(id) + 13423u);
    float t = float(gl_VertexID / 2) / 16.;
    float theta = u * (2. * pi);
    float signX = float(2 * (gl_VertexID & 1) - 1);
    spread = free;
    roll = vec2(0.);
    if (uKind == 2) {
        float s = float(gl_VertexID / 2) / 120.;
        float group = floor(float(gl_InstanceID) / 28.);
        float strand = float(gl_InstanceID % 28) / 27.;
        float age = clamp((flight.x - .071 * group - .052 * strand) * 1.24, 0., 1.);
        float lift = sin(age * pi);
        float unused;
        vec2 pos = arch(s, group, strand, noise, lift, weight);
        vec2 v = arch(s + .0005, group, strand, noise, lift, unused) - pos;
        float scale = 2160. / uSize.y;
        lateral = signX * (1.05 + scale * .55);
        depth = s;
        state = vec4(age, lift, group, strand);
        material = vec3(extra, 0., noise);
        pos += lateral * direction(vec2(v.y, -v.x));
        gl_Position = vec4(2. * pos / screen - 1., 0., 1.);
        return;
    }
    vec2 dir;
    vec2 origin = rim(u, box, radius, arc, halfLength, dir);
    vec2 gaps = mix(box.xy - box.zw, screen - box.xy - box.zw, step(vec2(0), dir));
    float reach = mix(clamp(dot(dir * dir, gaps) - 3., 4., 510.), 527., free);
    if (uKind >= 4) {
        origin = root.position;
        dir = root.normal;
        reach = root.reach;
        weight = root.weight;
    } else if (uKind != 3)
        weight = 1. - recess;
    vec2 crossDir = vec2(dir.y, -dir.x);
    spread = mix(.96 * smoothstep(110., 466., reach), 1., free);
    float transmission = 1.;
    if (uKind == 3) {
        float along = (floor(seam.z / 5.5) + 1. + float(id)) * 5.5;
        float lane = mod(round(along / 5.5), 2.);
        vec2 root = vec2(seam.x + mix(1., seam.y - 1., lane), along);
        origin = mix(root, root.yx, seam.w);
        dir = mix(vec2(1., 0.), vec2(0., 1.), seam.w) * (1. - 2. * lane);
        crossDir = dir.yx;
        reach = min(17., seam.y - 2.);
        u = fract(mix(1. - along / 2160., along / 3840., seam.w) * .5 * (1. - 2. * lane));
        t = float(gl_VertexID / 2);
        transmission = opacity * (1. - smoothstep(20., 42., seam.y));
        spread = 0.;
    }
    float freq = 2. * min(u, 1. - u);
    vec2 level = levels(bands, freq, row);
    float amp = mix(level.y, level.x, step(.5, u));
    float wind = .46 * sin(theta * 5. + phase) + .34 * cos(theta * 9. - phase * .54) +
                 .18 * sin(theta * 17. - 1.8 * phase);
    float secondary = float(id & 1) * spread;
    float h = amp * (.71 + .29 * smoothstep(0., .08, freq));
    if (spread < 1. && row < 2.) {
        float side = mix(1. - vertical, vertical, step(.5, u));
        float pitch = uKind == 3 ? freq : min(freq / side, (1. - freq) / (1. - side));
        vec2 crest = levels(notes, pitch, row);
        float note = max(0., mix(crest.y, crest.x, step(.5, u)));
        h = mix(.14 * h + .87 * note, h, spread);
    }
    h *= .92 + .10 * wind + spread * .08 * wind;
    float extent = reach * h * (1. + (noise - .5) * (.025 + .055 * spread)) * (1. - .2 * secondary);
    float scale = 2160. / uSize.y;
    float width = mix(1.35, 1.02, spread) * (.9 + .2 * extra);
    lateral = (width + .6 * scale + inkWidth(spread)) * signX;
    depth = t * (extent + scale) - .5 * scale;
    float z = depth / reach;
    float bend = mix(.19, 1., spread);
    float shear = (.16 + .53 * wind + secondary * .49 + tension * .27) * bend;
    float wave = 7. * z + phase + theta * 7. + .6 * wind;
    float curve = shear * z + .21 * bend * sin(wave) +
                  spread * (.09 * sin(theta * 13. - phase + z * 8.) + .075 * (noise - .5));
    vec2 p = origin + dir * depth + crossDir * (lateral + depth * curve);
    if (uKind != 3)
        p = mix(p, box.xy + direction(p - box.xy) * (length(origin - box.xy) + depth), free * free * free);
    gl_Position = vec4(2. * p / screen - 1., 0., 1.);
    float hot = 0.;
    float focus = 0.;
    for (int i = 0; i < 6; i++) {
        float delta = fract(u - heat[i].x + .5) - .5;
        float dist = delta / max(.001, heat[i].z);
        float lead = dist * heat[i].w;
        if (lead < 0.) dist *= .53;
        float spark = heat[i].y * exp2(-dist * dist);
        if (spark > hot) {
            hot = spark;
            roll = vec2(lead, heat[i].y);
        }
        focus = max(focus, heat[i].y * exp2(-160. * dist * dist));
    }
    state = vec4(extent, width, h, hot);
    material = vec3(extra, secondary, noise);
    if (echoes) {
        float age = row / 7.;
        float spark = focus * (1. - spread);
        float size = 1.12 + 1.78 * pow(extra, 8.) * spread + spark * 2.2;
        float trail = age * .54 * spread + .017 + .16 * age * (noise - .5);
        float d = extent + reach * trail;
        float b = extent / reach;
        float fold = shear * b + .21 * bend * sin(7. * b + phase + theta * 7. + .6 * wind - .75 * age);
        vec2 c = origin + dir * d + crossDir * (d * fold + .29 * trail * reach);
        lateral = signX * (size + scale * .5);
        depth = (float(gl_VertexID / 2) * 2. - 1.) * (size + scale * .5);
        gl_Position = vec4(2. * (c + vec2(lateral, depth)) / screen - 1., 0., 1.);
        state = vec4(size, age, h * (row > 1. ? spread : 1.), hot);
        material.z = spark;
    } else if (uKind == 3)
        material.y = transmission;
    else {
        material.y = .57 + .14 * sin(9. * theta + phase) + .1 * wind + .09 * secondary;
    }
}
