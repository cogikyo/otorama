uniform vec3 color;
uniform float thickness, gap, right, reach;
uniform float low_taper, high_taper, exponent;
uniform float gradient, tip, contrast;

float level(float frequency, int channel) {
    float position = clamp(frequency * float(BANDS) - 0.5, 0.0, float(BANDS - 1));
    int i = int(position);
    float a = bands[max(i - 1, 0)][channel];
    float b = bands[i][channel];
    float c = bands[min(i + 1, BANDS - 1)][channel];
    float d = bands[min(i + 2, BANDS - 1)][channel];
    float t = fract(position);
    float curve = mix(b, c, smoothstep(0.0, 1.0, t));
    float height = curve + 0.5 * t * (1.0 - t) * mix(c - a, b - d, t);
    float sum = 0.0;
    for (int j = -7; j <= 8; j++) sum += bands[clamp(i + j, 0, BANDS - 1)][channel];
    float left = bands[max(i - 8, 0)][channel];
    float right = bands[min(i + 9, BANDS - 1)][channel];
    float neighborhood = (sum + mix(left, right, t)) / 17.0;
    return clamp(height + contrast * (0.8 * height - neighborhood), 0.0, 1.0);
}

vec4 paint(vec2 pixel) {
    float stroke = max(0.0, thickness);
    float pitch = max(1.0, stroke + max(gap, 0.0));
    float row = floor(pixel.y / pitch) * pitch;
    float coverage = clamp(row + stroke - pixel.y + 0.5, 0.0, 1.0);
    if (coverage == 0.0) return vec4(0.0);

    float axis = (row + stroke * 0.5) / resolution.y;
    float frequency = 1.0 - abs(2.0 * axis - 1.0);
    float low = frequency / max(low_taper, 0.0001);
    float high = (1.0 - frequency) / max(high_taper, 0.0001);
    float taper = pow(clamp(min(low, high), 0.0, 1.0), max(0.01, exponent));
    bool flipped = right >= 0.5;
    int channel = (axis < 0.5) != flipped ? 1 : 0;
    float height = level(frequency, channel);
    float travel = resolution.x * clamp(reach, 0.0, 1.0);
    float extent = travel * pow(height, 1.4) * taper;
    float depth = flipped ? resolution.x - pixel.x : pixel.x;
    float remaining = extent - depth;
    coverage *= clamp(remaining + 0.5, 0.0, 1.0);

    vec3 blue = color * (0.58 + gradient * depth / max(travel, 1.0));
    float strike = clamp(tip, 0.0, 1.0) * smoothstep(0.2, 0.8, hit) * smoothstep(2.0, 12.0, extent);
    float light = strike * (1.0 - smoothstep(0.0, 6.0, remaining));
    return vec4(mix(blue, vec3(1.0), 0.65 * light), coverage);
}
