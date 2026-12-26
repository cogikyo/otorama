#version 430
#include "light.glsl"
#include "motor.glsl"
uniform sampler2D rack, scene;
flat in vec4 joint;
in vec2 coord;
out vec4 color;

float ridge(float d, float h, float aa) { return 1. - smoothstep(h - aa, h + aa, abs(d)); }

void main() {
    vec2 p = gl_FragCoord.xy / uSize;
    bool vertical = joint.y > 0.;
    float along = vertical ? p.y : p.x;
    float x = coord.x;
    float z = min(1., min(x * 2.45, (1. - x) * 3.75));
    float y = joint.w + (along - joint.w) * (1. - .048 * z);
    float steps = vertical ? 17. : 27.;
    float level = y * steps;
    float foot = fract(level);
    float width = min(.09, fwidth(level));
    float aa = fwidth(x);
    float gantry = ridge(foot - .68, .076, width);
    float back = ridge(x - .57, .12, aa);
    float guide = ridge(x - .26, .046, aa);
    float sill = ridge(x - .79, .052, aa);
    float lamp = ridge(fract(level * 2.) - .47, .15, width * 1.8);
    float mask = texture(scene, p).a;
    vec3 pulse = texture(rack, vec2((along + .15) / 1.3, 1. / 6.)).rgb;
    vec4 notes = texture(rack, vec2(y, 5. / 6.));
    float note = vertical ? notes.x : notes.y;
    float echo = vertical ? notes.w : notes.z;
    float pass = vertical ? lantern.z : lantern.w;
    float pool = 1. / (1. + 345. * (y - pass) * (y - pass));
    float flash = vertical ? pulse.x : pulse.z;
    float source = pool * (.68 + resonance.w) + 1.15 * flash + note * (.34 + .37 * resonance.w);
    float hot = .042 + .56 * echo + lift[5] * (.15 + .91 * flash);
    float bay = fract(.618 * floor(level));
    float steel = (.09 + .3 * z) * (1. - .92 * gantry);
    vec3 glow = vec3(.26, .75, 1.) * source * (steel * .15 + lamp * guide * 2.8 + .06 * sill);
    glow += amber * hot * (.038 * z + back * (.31 + lamp * 2.2)) * (1. - .94 * gantry) * (.52 + bay);
    glow += vec3(.04, .065, .1) * gantry * (.1 + guide + pool);
    glow *= smoothstep(.01, .17, z) * (.75 + .25 * smoothstep(.1, 3., mask));
    float strut = fract(along * steps * .5 - .093 * x);
    glow *= 1. - .9 * ridge(strut - .66, .054, .014);
    glow += vec3(.63, .84, 1.) * source * guide * ridge(strut - .601, .013, .012) * 2.;
    float opacity = joint.z * smoothstep(3., 11., joint.x) * (1. - smoothstep(27., 104., joint.x));
    color = vec4(glow * opacity * activeLight * activeLight, .25 * opacity * activeLight);
}
