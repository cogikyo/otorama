vec3 lin(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 enc(vec3 c) {
    return mix(12.92 * c, 1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 oklab(vec3 c) {
    vec3 m = pow(max(vec3(dot(c, vec3(0.4122, 0.5363, 0.0514)),
                          dot(c, vec3(0.2119, 0.6807, 0.1074)),
                          dot(c, vec3(0.0883, 0.2817, 0.6300))), 0.0), vec3(1.0 / 3.0));
    return vec3(dot(m, vec3(0.2105, 0.7936, -0.0041)),
                dot(m, vec3(1.9780, -2.4286, 0.4506)),
                dot(m, vec3(0.0259, 0.7828, -0.8087)));
}

vec3 unlab(vec3 c) {
    vec3 m = vec3(dot(c, vec3(1.0, 0.3963, 0.2158)),
                  dot(c, vec3(1.0, -0.1056, -0.0639)),
                  dot(c, vec3(1.0, -0.0895, -1.2915)));
    m *= m * m;
    return vec3(dot(m, vec3(4.0767, -3.3077, 0.2310)),
                dot(m, vec3(-1.2684, 2.6098, -0.3413)),
                dot(m, vec3(-0.0042, -0.7034, 1.7076)));
}

vec3 blend(vec3 a, vec3 b, float t) {
    return max(unlab(mix(oklab(a), oklab(b), t)), 0.0);
}

vec3 gradient(vec3 a, vec3 b, float t) {
    return blend(lin(a), lin(b), t);
}

int otoramaBand(float pitch, int offset) {
    return clamp(int(floor(clamp(pitch, 0.0, 1.0) * 48.0 - 0.5)) + offset, 0, 47);
}

vec2 otoramaSpline(float pitch, vec2 a, vec2 b, vec2 c, vec2 d) {
    float t = fract(clamp(pitch, 0.0, 1.0) * 48.0 - 0.5), s = 1.0 - t;
    vec4 w = vec4(s*s*s, 4.0 - 6.0*t*t + 3.0*t*t*t, 4.0 - 6.0*s*s + 3.0*s*s*s, t*t*t);
    return (a*w.x + b*w.y + c*w.z + d*w.w) / 6.0;
}

#define curve(b,p) otoramaSpline(p, b[otoramaBand(p,-1)], b[otoramaBand(p,0)], b[otoramaBand(p,1)], b[otoramaBand(p,2)])
