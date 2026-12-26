#version 430
#include "lab.glsl"
uniform sampler2D levels;
flat in int view;
flat in vec4 rect; // left, top, width, height in pixels, with y down
flat in vec3 tint;
flat in float gradient, tip, reach;
flat in float scale;
out vec4 color;

vec4 band(int i) { return texelFetch(levels, ivec2(clamp(i, 0, 95), view), 0); }

// Catmull-Rom between bands, so the bars follow a smooth curve through all 96.
vec2 spectrum(float pitch, float contrast) {
    float position = clamp(pitch * 96.0 - 0.5, 0.0, 95.0);
    int i = int(position);
    float t = fract(position);
    vec4 b = band(i), c = band(i + 1);
    vec2 slope = mix(c.xy - band(i - 1).xy, b.xy - band(i + 2).xy, t);
    vec2 height = mix(b.xy, c.xy, smoothstep(0.0, 1.0, t)) + 0.5 * t * (1.0 - t) * slope;
    vec2 mean = mix(b.zw, c.zw, t) / 17.0; // motion.comp sums 17 bands
    return clamp(height + contrast * (0.8 * height - mean), 0.0, 1.0);
}

vec4 paint(float depth, float travel, float extent, float coverage) {
    vec3 body = tint * (0.58 + gradient * max(depth, 0.0) / max(travel, scale));
    float strike = clamp(tip, 0.0, 1.0) * smoothstep(0.2, 0.8, uHit)
                 * smoothstep(2.0 * scale, 12.0 * scale, extent);
    float light = strike * (1.0 - smoothstep(0.0, 6.0 * scale, extent - depth));
    vec3 ink = clamp(mix(body, vec3(1.0), 0.65 * light), 0.0, 1.0);
    return vec4(ink * coverage, coverage);
}

// How much of the pixel at `center` lies between 0 and `extent`.
float overlap(float center, float extent) {
    return max(0.0, min(center + 0.5, extent) - max(center - 0.5, 0.0));
}

vec4 strip(vec2 p) {
    bool right = view == 1;
    float width = max(0.0, right ? right_bar_width : left_bar_width) * scale;
    float gap = max(0.0, right ? right_gap : left_gap) * scale;
    float spacing = max(scale, width + gap);
    float row = floor(p.y / spacing) * spacing;
    float coverage = overlap(p.y - row, width);
    if (coverage == 0.0) return vec4(0.0);

    float axis = (row + width * 0.5) / rect.w;
    float pitch = 1.0 - abs(2.0 * axis - 1.0); // bass at both ends, treble in the middle
    float low = pitch / max(right ? right_low_taper : left_low_taper, 0.0001);
    float high = (1.0 - pitch) / max(right ? right_high_taper : left_high_taper, 0.0001);
    float taper =
        pow(clamp(min(low, high), 0.0, 1.0), max(0.01, right ? right_taper_curve : left_taper_curve));
    // The left strip has the right channel on top. The right strip is the other way around.
    int channel = (axis < 0.5) != right ? 1 : 0;
    float height = spectrum(pitch, right ? right_contrast : left_contrast)[channel];
    float travel = rect.z * reach;
    float extent = travel * pow(height, 1.4) * taper; // 1.4 keeps quiet bars short
    float depth = right ? rect.z - p.x : p.x;
    coverage *= overlap(depth, extent);
    return paint(depth, travel, extent, coverage);
}

vec4 ring(vec2 p) {
    const float turn = 6.28318530718;
    float outer = ring_outer_radius * scale;
    float base = clamp(ring_radius * scale, 0.0, outer);
    float distance = length(p);
    if (distance < base - 1.0 || distance > outer + 1.0 || distance == 0.0)
        return vec4(0.0);

    float count = round(clamp(ring_spokes, 3.0, 2048.0));
    float spacing = turn / count;
    float angle = mod(ring_rotation, turn);
    float index = round((atan(p.y, p.x) - angle) / spacing);
    float center = angle + index * spacing;
    vec2 axis = vec2(cos(center), sin(center));
    float depth = dot(p, axis) - base;
    float side = abs(dot(p, vec2(-axis.y, axis.x)));
    float pitch = abs(fract(index / count + 0.5) * 2.0 - 1.0);
    vec2 stereo = spectrum(pitch, 0.0);
    float travel = (outer - base) * reach;
    float extent = travel * pow(max(stereo.x, stereo.y), 1.4);
    float aa = 0.5 * (abs(axis.x) + abs(axis.y));
    float span = smoothstep(-aa, aa, depth) - smoothstep(extent - aa, extent + aa, depth);
    float coverage = smoothstep(0.0, 1.5 * scale, 0.5 * ring_spoke_width * scale - side) * span;
    return paint(depth, travel, extent, coverage);
}

void main() {
    vec2 pixel = vec2(gl_FragCoord.x, uSize.y - gl_FragCoord.y) - rect.xy;
    color = view == 2 ? ring(pixel - 0.5 * rect.zw) : strip(pixel);
}
