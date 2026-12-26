#version 430
in vec2 uv;
uniform sampler2D src;
uniform bool first;
out vec3 color;

void main() {
    vec3 c = texture(src, uv).rgb;
    if (first) {
        color = any(isnan(c)) || any(isinf(c)) ? vec3(0.0) : c;
        return;
    }
    vec2 h = 1.0 / vec2(textureSize(src, 0));
    color = (4.0 * c + texture(src, uv - h).rgb + texture(src, uv + h).rgb
             + texture(src, uv + vec2(h.x, -h.y)).rgb
             + texture(src, uv + vec2(-h.x, h.y)).rgb) / 8.0;
}
