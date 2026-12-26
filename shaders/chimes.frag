uniform vec3 color, pearl;
uniform float lift, radius;

const int notes = 12;
const int width = BANDS / notes;

vec4 paint(vec2 pixel) {
    float pitch = resolution.x / float(notes);
    int i = min(int(pixel.x / pitch), notes - 1);
    float lane = float(i % 3) - 1.0;
    float root = (float(i) + 0.5 - 0.15 * lane) * pitch;
    float x = pixel.x - root;
    float sway = 0.15 * pitch * pixel.y / resolution.y;
    float r = min(max(radius, 1.0), 0.16 * pitch);
    if (abs(x) > sway + r + 1.0) return vec4(0.0);

    vec2 live = vec2(0.0);
    vec2 held = vec2(0.0);
    for (int j = 0; j < width; j++) {
        live = max(live, bands[i * width + j]);
        held = max(held, peaks[i * width + j]);
    }
    vec2 level = vec2(max(live.x, live.y), max(held.x, held.y));
    if (level.y == 0.0) return vec4(0.0);

    x -= sway * clamp(2.5 * (live.y - live.x), -1.0, 1.0);
    float frequency = (float(i) + 0.5) / float(notes);
    float hang = 0.98 - 0.27 * frequency - 0.20 * abs(lane) + 0.06 * lane;
    float rest = (resolution.y - r - 1.0) * hang;
    vec2 drop = rest * (1.0 - clamp(lift, 0.0, 0.8) * pow(level, vec2(1.4)));
    vec2 dy = pixel.y - drop;
    vec2 visible = smoothstep(0.0, 0.38, level);

    vec2 thread = clamp(0.5 - dy, 0.0, 1.0) * visible;
    float silk = clamp(1.15 - abs(x), 0.0, 1.0) * max(0.52 * thread.x, 0.76 * thread.y);
    float pin = clamp(0.60 * r + 0.65 - abs(x) - abs(dy.y), 0.0, 1.0) * visible.y;
    vec3 ink = mix(color, pearl, 0.2 * pin);

    vec2 p = vec2(x, dy.x);
    float distance = length(p);
    float bead = clamp(r + 0.5 - distance, 0.0, 1.0) * visible.x;
    float face = 1.0 - smoothstep(0.55, 1.0, distance / r);
    float glint = 1.0 - smoothstep(0.14, 0.72, length(p / r + vec2(0.19, 0.24)));
    vec3 glass = mix(color * (0.58 + 0.62 * face), pearl, glint * (0.78 + 0.22 * hit));
    return vec4(mix(ink, glass, bead), max(max(silk, pin), bead));
}
