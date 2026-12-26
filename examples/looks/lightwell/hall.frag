#version 430
#include "light.glsl"
layout(early_fragment_tests) in;

in vec3 pos;
in vec2 tex;
flat in vec3 surface;
uniform sampler2D patina;
uniform sampler2D rack;
uniform sampler2DShadow shadow;
#include "motor.glsl"
out vec4 color;
const vec3 cool = vec3(0.29, 0.73, 1.0);
const vec3 iron = vec3(0.36, 0.60, 0.82);

float strip(float dist, float width, float aa) {
    return 1. - smoothstep(width - aa, width + aa, abs(dist));
}

void main() {
    vec3 e = normalize(vec3(0, 0, -2) - pos);
    vec3 face = normalize(cross(dFdy(pos), dFdx(pos)));
    vec3 scratches = texture(patina, tex * 1.65).rgb - 0.5;
    vec3 n = normalize(face + scratches * 0.16);
    vec3 r = reflect(-e, n);
    float edge = 1.0 - max(dot(n, e), 0.);
    float z = pos.z;
    vec3 rel = pos - vec3(1.34, 0.35, 3.8);
    rel.y = (rel.y - 0.095 * rel.x) / 0.70;
    rel.z -= 0.27 * rel.y;
    float theta = atan(rel.y, rel.x);
    float radius = length(rel.xy);
    vec4 arc = textureLod(rack, vec2(theta / 6.283185 + .5, .5), 0.);
    float key = arc.z;
    float floor = clamp(7.1 - z * 0.94, 0., 6.99);
    float charge = mix(lift[int(floor)], lift[int(floor) + 1], fract(floor));
    float beam = 0.026 + 0.83 * charge;
    float brake = 1. - 0.84 * drive.z;
    vec2 view = pos.xy / (2. + pos.z) * 2.;
    bool right = view.x > 0.31;
    float overhead = smoothstep(0.8, 1.065, view.y);
    float burst = arc.y;
    float direct = arc.x;
    float distToRail = min(abs(view.x - (right ? 2.125 : -1.328)), abs(view.y - 1.055));
    float topRail = (view.x + 1.26) * 0.279;
    float rail = (view.y + 0.854) * 0.5;
    vec2 side = textureLod(rack, vec2((rail + .15) / 1.3, 1. / 6.), 0.).xy;
    float upper = textureLod(rack, vec2((topRail + .15) / 1.3, 1. / 6.), 0.).z;
    float packets = mix(right ? side.y : side.x, upper, overhead);
    float reach = exp(-8. * distToRail);
    vec3 l = lamp - pos;
    float dz = max(0.001, l.z);
    vec3 test = vec3(0.5 - 0.42 * l.xy / dz, 1.025 - 0.205 / (dz - 0.028));
    float sun = texture(shadow, test) * smoothstep(0.23, 0.5, dz);
    l = normalize(l);
    float glossy = max(dot(r, l), 0.0);
    float wet = pow(glossy, 22.) * 0.28 + pow(glossy, 88.) * 1.16;
    float heat = max(dot(l, n), 0.) * (0.068 + edge * edge + wet * 1.25);
    heat *= (0.15 + 0.65 * key + 2.35 * sun) * beam;
    heat *= (0.14 + smoothstep(0.25, 5.1, z));
    float travelling = 0.5 + 0.5 * mix(cos(rail * 5.75 - steer.x * 3. + z * 1.82),
                                       cos(topRail * 5.75 - steer.x * 3. + z * 1.82), overhead);
    float furnace = reach * (0.042 + beam + packets) * pow(travelling, 12.);
    heat += (0.25 + edge * edge) * furnace * 1.2;
    vec3 k = normalize(vec3(-1.92, 1.48, -0.54) - pos);
    float cold = 0.004 + max(dot(n, k), 0.) * 0.015 + edge * edge * 0.014;
    cold += pow(max(dot(r, k), 0.0), 42.5) * (.79 - .54 * resonance.x);
    cold *= (0.83 + 0.34 * sin(pos.x * 3.1 + pos.y * 5.5 + z)) * brake;
    float sweep = arc.w;
    float rake = ((0.045 + drive.x * 0.46) * sweep + burst * (0.28 + drive.y)) * brake;
    float glints = reach * packets * (1.8 - 1.15 * resonance.x) * brake;
    if (distToRail < .46) {
        float addr = mix(rail, topRail, overhead);
        vec4 notes = textureLod(rack, vec2(addr, 5. / 6.), 0.);
        float strike = right ? notes.y : notes.x;
        float echo = right ? notes.w : notes.z;
        glints += reach * (.36 + .64 * resonance.w) * strike;
        heat += reach * echo * (.05 + .24 * resonance.w) * (.26 + edge);
    }
    float fall = 0.048 + 0.8 * edge * edge + 0.5 * pow(max(dot(r, k), 0.), 8.);
    float coldRim = (rake + glints) * fall;
    vec3 c = (iron * cold + cool * coldRim + amber * heat) * surface.x;
    c *= 1.0 + dot(scratches, vec3(0.83, 0.61, 0.18));
    float em = surface.y;
    if (surface.z == -3. && em > 0.) {
        float angle = atan(pos.z - 1.13, pos.x - 2.73) * 120.;
        float attenuation = 1. - smoothstep(1.4, 5.2, fwidth(angle));
        em *= .48 + .45 * attenuation * cos(angle);
    }
    if (em > 10.) {
        c = ((amber + vec3(0., .16, .045)) * 6.2 + amber * key * 6.4) * beam;
    } else if (em > 0.) {
        c += amber * (beam * (0.28 + key) + 0.095 * brake + 0.18 * drive.w * direct + furnace * 1.7) * em;
    } else {
        c += cool * (-em) * (0.095 + brake * (rake * 2.5 + glints * 7.3) + 0.97 * drive.w * direct);
    }
    if (surface.z >= 0.) {
        float front = radius - ignition * 17.;
        c += amber * exp(-front * front * 3.) * (0.05 + 2.4 * edge * edge);
        if (surface.x < 1.) {
            float ridge = tex.y + .2575 * tex.x - .024;
            float rail = tex.y - .18 * tex.x + .217;
            float aa = max(.001, fwidth(tex.y) + .28 * fwidth(tex.x));
            float zone = smoothstep(1.15, 1.27, tex.x);
            float rim = strip(ridge, .016, aa) + zone * strip(rail, .009, aa);
            vec3 shine = (amber * beam * (.11 + key) + cool * (.04 + .35 * rake)) * rim;
            float indicator = strip(tex.x - 1.55, .07, aa) * strip(tex.y + .094, .007, aa);
            c = c * (1. - .59 * zone * strip(rail - .073, .061, aa)) + shine +
                cool * indicator * (.17 + 2. * rake);
        } else {
            c *= smoothstep(.015, .16, dot(n, e)) * .73 + .27;
        }
    }
    float moon = resonance.w * (1. - smoothstep(.26, .70, open));
    if (moon > .01) {
        vec2 axis = lantern.xy;
        vec2 tangent = vec2(-axis.y, axis.x);
        vec2 mirror = rel.xy + (.5 + .5 * open) * reflect(-e, face).xy;
        vec2 dial = vec2(dot(mirror, axis), dot(mirror, tangent));
        float pitch = resonance.y - .4;
        vec2 lens = dial - vec2(3.44 + pitch * 2.6, .78 * lantern.z);
        float d = length(lens * vec2(1., .84)) - (2.32 + .62 * lantern.w) + .014 * scratches.x;
        d += .064 * cam.w * face.y + .022 * sin(8. * radius + 2. * theta);
        float fan = (.24 + .76 * smoothstep(-.7, 1.3, dial.y)) * (1. - smoothstep(2.9, 4.1, radius));
        float band = exp(-3.9 * abs(d));
        float groove = .5 + .5 * cos(41. * radius + 5. * d);
        float core = exp(-29. * abs(d + .021 * groove));
        vec4 registerLight = textureLod(rack, vec2(.44 + .18 * dial.y, 5. / 6.), 0.);
        float voice = .4 + registerLight.x * .81 + registerLight.w * .35;
        vec3 glass = mix(vec3(.049, .59, .68), vec3(.59, .89, 1.), core);
        float silk = band * (.14 + .54 * groove) + core * (1.64 + .67 * groove);
        c += glass * moon * fan * silk * voice * surface.x;
        c += amber * moon * fan * surface.x * exp(-12. * abs(d - .46)) * (.045 + .29 * registerLight.y);
    }
    float fog = 1.0 - exp(-0.0018 * z * z);
    vec3 air = mix(vec3(0.043, 0.082, 0.10), vec3(0.008, 0.019, 0.027), smoothstep(-2., 1.5, pos.x));
    float dist = max(0., radius - 1.55);
    float scatter = exp(-dist * dist * 0.24);
    air += beam * amber * scatter * (0.086 + key * 0.13) * smoothstep(0.2, 2.5, rel.z);
    c = mix(c, air, fog);
    color = vec4(c * (1. - 0.34 * steer.w), z);
}
