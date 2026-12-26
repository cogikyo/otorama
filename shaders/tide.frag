uniform vec3 color;
uniform float reach, fill;

const int knots = 16;
const int width = BANDS / knots;

vec2 knot(int i) {
    if (i < 0 || i >= knots) return vec2(0.0);
    vec2 level = vec2(0.0);
    for (int j = 0; j < width; j++) level = max(level, bands[i * width + j]);
    return level;
}

vec2 wave(float x) {
    float position = x * (0.52 + 0.48 * x) * float(knots + 2);
    int i = int(position);
    vec2 a = knot(i - 2);
    vec2 b = knot(i - 1);
    vec2 c = knot(i);
    float t = fract(position);
    float left = 0.5 * (1.0 - t) * (1.0 - t);
    float right = 0.5 * t * t;
    return left * a + (1.0 - left - right) * b + right * c;
}

vec4 paint(vec2 pixel) {
    vec2 level = wave(pixel.x / resolution.x);
    float height = max(0.0, resolution.y - 2.0) * clamp(reach, 0.0, 1.0);
    vec2 crest = height * pow(level, vec2(1.4)) * vec2(1.0, 0.74);
    float low = min(crest.x, crest.y);
    float high = max(crest.x, crest.y);
    float y = resolution.y - pixel.y;
    if (high == 0.0 || y < low - 1.6 || y > high + 1.6) return vec4(0.0);

    vec2 visible = smoothstep(0.0, 2.5, crest);
    vec2 side = smoothstep(-0.7, 0.7, crest - y) * visible;
    vec2 rim = (1.0 - smoothstep(0.25, 1.6, abs(crest - y))) * visible;
    float fold = side.x - side.y;
    float across = clamp((y - low) / max(1.0, high - low), 0.0, 1.0);
    float sheen = across * across;
    float glass = clamp(fill, 0.0, 1.0) * abs(fold) * (0.28 + 0.62 * sheen);
    vec3 dye = color * (0.66 + 0.46 * sheen + 0.12 * fold);
    vec3 light = mix(color, vec3(0.82, 0.97, 1.0), 0.28 + 0.42 * hit * level.x);
    vec3 ink = mix(mix(dye, color * 0.78, rim.y), light, rim.x);
    return vec4(ink, mix(glass, 1.0, max(rim.x, rim.y)));
}
