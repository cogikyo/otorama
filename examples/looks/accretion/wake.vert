#version 430
#include "lab.glsl"
#define FIBER
#include "sprite.glsl"
#include "orbit.glsl"

void main() {
    Hit e = events[gl_InstanceID / spray];
    uint seed = uint(gl_InstanceID % spray) * 1699u + uint(e.seed) * 211u;
    float t = .14 + .72 * roll(seed);
    float fold = roll(seed);
    float scatter = roll(seed);
    float heat = roll(seed);
    float stream = roll(seed);
    float age = e.age;
    bool point = gl_InstanceID % spray < 184;
    if (point) t = .811 + .009 * (t - .5);
    float radius = bandRadius(t) + writeOffset(t);
    float winding = .84 * smoothstep(0., .45, age);
    float az = needle + tau * (age - .24 * stream * stream) / year(t) + winding * bell(t - .528, .185);
    float arch = sin(t * 8. + e.seed * .15 + age * 3.);
    float lift = (scatter + heat - 1.) * (.009 + .023 * age) + arch * .017;
    lift += .024 * smoothstep(0., .18, age) * sin(t * 11. + age * 3. + fold * .35);
    float rim = bell(t - .83, .05);
    if (point) {
        az = needle + .63 * age - .22 * stream * stream;
        lift = (scatter + heat - 1.) * (.006 + .019 * age);
    }
    vec2 p = project(radius, az, lift, false);
    float ahead = needle + tau * (age - .24 * stream * stream) / year(t + .003) +
                  winding * bell(t + .003 - .528, .185);
    vec2 other = point ? project(radius, az + .003, lift, false)
                       : project(radius + .00708 * t, ahead, lift, false);
    vec2 dir = normalize(other - p);
    float px = max(.68, (.58 + 1.32 * heat * heat) * uSize.y / 2160.);
    float trail = (1. + 11. * stream * stream) * uSize.y / 2160.;
    vec3 hue = mix(vec3(.28, .68, 1.), vec3(1., .27, .05), e.heat);
    hue = mix(hue, vec3(1., .85, .66), pow(heat, 5.));
    float level = exp2(-2.67 * age) * (1. - smoothstep(1.2, 1.78, age)) * e.size * speed;
    level *= (.12 + 4. * heat * heat) * (.8 + .48 * arch) * (.13 + .62 * rim + bell(t - .594, .134)) *
             exposure;
    if (point) {
        hue = mix(vec3(.44, .89, 1.), vec3(1., .26, .038), e.heat);
        level *= 1.52 * (1. - smoothstep(.35, .91, age));
    } else
        level *= .08 + .92 * smoothstep(0., .09, age);
    Sprite star = Sprite(vec4(centre + p * (uSize.y / uSize), dir * px), vec4(hue * level, trail / px));
    drawSprite(star, false);
}
