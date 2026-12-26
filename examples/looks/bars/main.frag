#version 430
#include "lab.glsl"
uniform sampler2D levels;
flat in int view;
flat in vec4 rect; // left, top, width, height in pixels, with y down
flat in vec3 tint;
flat in float gradient, tip, reach;
out vec4 color;

vec4 band(int i) { return texelFetch(levels, ivec2(clamp(i, 0, 95), view), 0); }

// Catmull-Rom between bands, so the bars follow a smooth curve through all 96.
vec2 spectrum(float frequency, float contrast) {
    float position = clamp(frequency * 96.0 - 0.5, 0.0, 95.0);
    int i = int(position);
    float t = fract(position);
    vec4 b = band(i), c = band(i + 1);
    vec2 slope = mix(c.xy - band(i - 1).xy, b.xy - band(i + 2).xy, t);
    vec2 height = mix(b.xy, c.xy, smoothstep(0.0, 1.0, t)) + 0.5 * t * (1.0 - t) * slope;
    vec2 mean = mix(b.zw, c.zw, t) / 17.0; // motion.comp sums 17 bands
    return clamp(height + contrast * (0.8 * height - mean), 0.0, 1.0);
}

vec4 paint(float depth, float travel, float extent, float coverage) {
    vec3 blue = tint * (0.58 + gradient * max(depth, 0.0) / max(travel, 1.0));
    float strike = clamp(tip, 0.0, 1.0) * smoothstep(0.2, 0.8, uHit) * smoothstep(2.0, 12.0, extent);
    float light = strike * (1.0 - smoothstep(0.0, 6.0, extent - depth));
    vec3 ink = clamp(mix(blue, vec3(1.0), 0.65 * light), 0.0, 1.0);
    return vec4(ink * coverage, coverage);
}

// How much of the pixel at `center` lies between 0 and `extent`.
float overlap(float center, float extent) {
    return max(0.0, min(center + 0.5, extent) - max(center - 0.5, 0.0));
}

vec4 strip(vec2 p) {
    bool right = view == 1;
    float width = max(0.0, right ? right_bar_width : left_bar_width);
    float gap = max(0.0, right ? right_gap : left_gap);
    float pitch = max(1.0, width + gap);
    float row = floor(p.y / pitch) * pitch;
    float coverage = overlap(p.y - row, width);
    if (coverage == 0.0) return vec4(0.0);

    float axis = (row + width * 0.5) / rect.w;
    float frequency = 1.0 - abs(2.0 * axis - 1.0); // bass at both ends, treble in the middle
    float low = frequency / max(right ? right_low_taper : left_low_taper, 0.0001);
    float high = (1.0 - frequency) / max(right ? right_high_taper : left_high_taper, 0.0001);
    float taper =
        pow(clamp(min(low, high), 0.0, 1.0), max(0.01, right ? right_exponent : left_exponent));
    // The left strip has the right channel on top. The right strip is the other way around.
    int channel = (axis < 0.5) != right ? 1 : 0;
    float height = spectrum(frequency, right ? right_contrast : left_contrast)[channel];
    float travel = rect.z * reach;
    float extent = travel * pow(height, 1.4) * taper; // 1.4 keeps quiet bars short
    float depth = right ? rect.z - p.x : p.x;
    coverage *= overlap(depth, extent);
    return paint(depth, travel, extent, coverage);
}

vec4 ring(vec2 p) {
    const float turn = 6.28318530718;
    float base = clamp(ring_radius, 0.0, ring_outer_radius);
    float distance = length(p);
    if (distance < base - 1.0 || distance > ring_outer_radius + 1.0 || distance == 0.0)
        return vec4(0.0);

    float count = round(clamp(ring_spokes, 3.0, 2048.0));
    float pitch = turn / count;
    float angle = mod(ring_rotation, turn);
    float index = round((atan(p.y, p.x) - angle) / pitch);
    float center = angle + index * pitch;
    vec2 axis = vec2(cos(center), sin(center));
    float depth = dot(p, axis) - base;
    float side = abs(dot(p, vec2(-axis.y, axis.x)));
    float frequency = abs(fract(index / count + 0.5) * 2.0 - 1.0);
    vec2 stereo = spectrum(frequency, 0.0);
    float travel = (ring_outer_radius - base) * reach;
    float extent = travel * pow(max(stereo.x, stereo.y), 1.4);
    float aa = 0.5 * (abs(axis.x) + abs(axis.y));
    float span = smoothstep(-aa, aa, depth) - smoothstep(extent - aa, extent + aa, depth);
    float coverage = smoothstep(0.0, 1.5, 0.5 * ring_spoke_width - side) * span;
    return paint(depth, travel, extent, coverage);
}

void main() {
    vec2 pixel = vec2(gl_FragCoord.x, uSize.y - gl_FragCoord.y) - rect.xy;
    color = view == 2 ? ring(pixel - 0.5 * rect.zw) : strip(pixel);
}
