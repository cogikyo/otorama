uniform vec3 color;
uniform float radius, spokes, thickness, rotation, reach;
uniform float gradient, tip;

const float turn = 6.28318530718;

float level(float fraction) {
    float frequency = abs(fract(fraction + 0.5) * 2.0 - 1.0);
    float position = clamp(frequency * float(BANDS) - 0.5, 0.0, float(BANDS - 1));
    int i = int(position);
    vec2 a = bands[max(i - 1, 0)];
    vec2 b = bands[i];
    vec2 c = bands[min(i + 1, BANDS - 1)];
    vec2 d = bands[min(i + 2, BANDS - 1)];
    float t = fract(position);
    vec2 curve = mix(b, c, smoothstep(0.0, 1.0, t));
    vec2 stereo = clamp(curve + 0.5 * t * (1.0 - t) * mix(c - a, b - d, t), 0.0, 1.0);
    return max(stereo.x, stereo.y);
}

float span(float x, float start, float end, float aa) {
    return smoothstep(start - aa, start + aa, x) - smoothstep(end - aa, end + aa, x);
}

vec4 paint(vec2 pixel) {
    vec2 p = pixel - 0.5 * resolution;
    float outer = 0.5 * min(resolution.x, resolution.y);
    float base = clamp(radius, 0.0, outer);
    float distance = length(p);
    if (distance < base - 1.0 || distance > outer + 1.0 || distance == 0.0) return vec4(0.0);

    float count = round(clamp(spokes, 3.0, 2048.0));
    float pitch = turn / count;
    float angle = mod(rotation, turn);
    float index = round((atan(p.y, p.x) - angle) / pitch);
    float center = angle + index * pitch;
    vec2 axis = vec2(cos(center), sin(center));
    float depth = dot(p, axis) - base;
    float side = abs(dot(p, vec2(-axis.y, axis.x)));
    float height = level(index / count);
    float travel = (outer - base) * clamp(reach, 0.0, 1.0);
    float extent = travel * pow(height, 1.4);

    float aa = 0.5 * (abs(axis.x) + abs(axis.y));
    float halfWidth = 0.5 * max(thickness, 0.0);
    float coverage = smoothstep(0.0, 1.5, halfWidth - side) * span(depth, 0.0, extent, aa);

    vec3 blue = color * (0.58 + gradient * max(depth, 0.0) / max(travel, 1.0));
    float strike = clamp(tip, 0.0, 1.0) * smoothstep(0.2, 0.8, hit) * smoothstep(2.0, 12.0, extent);
    float light = strike * (1.0 - smoothstep(0.0, 6.0, extent - depth));
    return vec4(mix(blue, vec3(1.0), 0.65 * light), coverage);
}
