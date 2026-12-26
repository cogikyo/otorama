#version 430
#include "light.glsl"
#include "state.glsl"
in float lateral, depth;
flat in float weight;
flat in vec4 state;
flat in vec3 material;
flat in float spread;
flat in vec2 roll;
out vec4 color;

void main() {
    float scale = 2160. / uSize.y;
    float extent = state.x, width = state.y, height = state.z, heat = state.w;
    if (uKind == 2) {
        float age = state.x, lift = state.y, group = state.z, strand = state.w;
        float shape = clamp(.5 + (1. - abs(lateral)) / scale, 0., min(1., 2. / scale));
        float tail = sin(depth * 3.14159265);
        float fire = smoothstep(.32, .75, tail - .21 * group);
        vec3 tint = mix(glass.body * .56 + .21 * glass.sky, glass.fire * .76, fire);
        float grain = .5 + .5 * cos(depth * 1244. + material.x * 11.);
        float front = exp2(-64. * pow(abs(age * 1.67 - depth - .25 * strand), 2.));
        float intensity =
            lift * tail * shape * awake * (.07 + pow(material.z, 3.) * .67) * (.22 + .78 * grain);
        intensity *= mix(.19, 1., free);
        float shade = mix(.25 * intensity, shape * lift * tail * awake * mix(.11, .68, free), paper());
        intensity *= 1. - .38 * paper();
        color = vec4((tint + (.76 * glass.gold + .75 * glass.pearl) * front) * intensity, shade) * weight;
        return;
    }
    if (uKind == 1 || uKind == 5) {
        float shape =
            clamp(.5 + (extent - length(vec2(lateral, depth))) / scale, 0., min(1., 2. * extent / scale));
        float spark = .047 + pow(material.x, 9.);
        vec3 grain = mix(glass.body * .27 + .22 * glass.sky, glass.fire * .72, heat);
        float opacity = shape * height * exp2(-3.1 * width) * (.75 - .47 * material.y);
        color =
            vec4((grain * spark + glass.gold * material.z * 4.) * opacity, opacity * .22) * awake * weight;
        return;
    }
    float s = clamp(depth / max(12., extent), 0., 1.);
    float rake = roll.x + 1.27 * (1. - s * s);
    if (rake < 0.) rake *= .62;
    heat = mix(roll.y * exp2(-rake * rake), heat, spread);
    float end = extent - depth;
    float a = clamp((width - abs(lateral)) / scale + .5, 0., min(1., 2. * width / scale));
    float cut = clamp(.5 + min(end, depth) / scale, 0., 1.);
    a *= cut;
    float light = smoothstep(.04, .68, height);
    vec3 blue = glass.body * mix(.014, 1., smoothstep(.08, .5, s));
    vec3 sky = mix(blue, glass.sky, smoothstep(.59 - .11 * tension, .8, s));
    float tip = (1. - smoothstep(1., 3.5, abs(end))) * smoothstep(6., 18., extent);
    vec3 tint = mix(sky, glass.fire * s * s, smoothstep(.06, .76, heat));
    tint += (.64 * glass.pearl + .12 * glass.gold) * s * heat * (1. - heat) * 1.93;
    float flash = .5 + 1.5 * material.z * material.z;
    float luma = (.5 + .5 * light) * mix(.6 + .76 * material.x, .065 + 1.17 * pow(material.x, 4.), spread);
    float vein = .5 + .5 * cos(1.3 * depth + material.z * 22.);
    luma *= mix(.67 + .33 * smoothstep(-.86, .77, lateral / width), .12 + .96 * vein * vein, spread);
    float caustic = exp2(-pow(abs(s - material.y) * 12., 2.));
    luma *= 1. + spread * caustic * 1.5;
    tint *= luma;
    tint += mix(glass.sky * .78 + glass.pearl * .25, glass.gold * .55, heat) * luma * caustic * spread;
    tint += mix(glass.pearl, glass.gold, heat) * tip * (.4 + .6 * light) * flash;
    float bevel =
        (1. - spread) * exp2(-pow(abs(s - .61 + .23 * heat) * 19., 2.)) * smoothstep(16., 48., extent);
    tint += bevel * mix(.16 * glass.pearl, 1.25 * glass.gold, heat) * flash;
    float shade = a * (.94 - .62 * spread);
    if (paper() > 0.) {
        float ink = clamp(.5 + (width + inkWidth(spread) - abs(lateral)) / scale, 0., 1.) * cut;
        shade = mix(shade, mix(ink, a, .32) * (1. - .21 * spread), paper());
        tint *= mix(1., .08 + .64 * s * s, paper());
    }
    color = vec4(tint * a, shade) * awake * weight;
    if (uKind == 3) color *= material.y * .19;
}
