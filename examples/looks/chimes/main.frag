#version 430
#include "lab.glsl"
uniform sampler2D notes;
flat in vec4 rect;
flat in float clearance;
out vec4 light;

void main() {
    vec2 pixel = vec2(gl_FragCoord.x, uSize.y - gl_FragCoord.y) - rect.xy;
    float spacing = rect.z / 12.0;
    int i = clamp(int(pixel.x / spacing), 0, 11);
    vec4 note = texelFetch(notes, ivec2(i, 0), 0); // left level, right level, left peak, right peak
    vec2 level = max(note.xz, note.yw); // level and peak of the louder channel
    float lane = float(i % 3) - 1.0; // staggers the chimes in threes
    float root = (float(i) + 0.5 - 0.15 * lane) * spacing;
    float strand = smoothstep(8.0, 32.0, rect.w); // 0 when too short for threads
    // Lean toward the louder channel.
    float sway = 0.15 * spacing * pixel.y / rect.w * strand;
    float x = pixel.x - root - sway * clamp(2.5 * (note.y - note.x), -1.0, 1.0);
    float r = min(max(radius, 1.0), min(0.16 * spacing, 0.35 * rect.w));
    float pitch = (float(i) + 0.5) / 12.0;
    float hang = 0.98 - 0.27 * pitch - 0.20 * abs(lane) + 0.06 * lane;
    float rest = (rect.w - r - 1.0) * hang;
    vec2 drop = rest * (1.0 - clamp(lift, 0.0, 0.8) * pow(level, vec2(1.4)));
    vec2 dy = min(pixel.y - drop, pixel.y - r - 0.5);
    dy = mix(dy, vec2(pixel.y - 0.5 * rect.w), 1.0 - strand);
    vec2 visible = smoothstep(0.0, 0.38, level);
    // `rect` eases after `clearance`, so hide any bead a window has already reached.
    vec2 margin = clearance - (pixel.y - dy) - r;
    visible *= smoothstep(0.0, min(6.0, 0.1 * rect.w), margin);

    vec2 thread = clamp(0.5 - dy, 0.0, 1.0) * visible;
    float silk = clamp(1.15 - abs(x), 0.0, 1.0) * max(0.52 * thread.x, 0.76 * thread.y);
    float pin = clamp(0.60 * r + 0.65 - abs(x) - abs(dy.y), 0.0, 1.0) * visible.y;
    vec3 ink = mix(color, pearl, 0.2 * pin);

    vec2 p = vec2(x, dy.x);
    float distance = length(p);
    float bead = clamp(r + 0.5 - distance, 0.0, 1.0) * visible.x;
    float face = 1.0 - smoothstep(0.55, 1.0, distance / r);
    float glint = 1.0 - smoothstep(0.14, 0.72, length(p / r + vec2(0.19, 0.24)));
    vec3 glass = mix(color * (0.58 + 0.62 * face), pearl, glint * (0.78 + 0.22 * uHit));
    vec3 tint = clamp(mix(ink, glass, bead), 0.0, 1.0);
    float coverage = max(strand * max(silk, pin), bead);
    light = vec4(tint * coverage, coverage);
}
