#version 430
in vec2 uv;
uniform sampler2D src, base;
out vec3 color;

void main() {
    vec2 h = 1.0 / vec2(textureSize(src, 0));
    vec3 c = texture(src, uv + vec2(-2.0*h.x, 0)).rgb + texture(src, uv + vec2(2.0*h.x, 0)).rgb
           + texture(src, uv + vec2(0, 2.0*h.y)).rgb + texture(src, uv + vec2(0, -2.0*h.y)).rgb;
    c += 2.0 * (texture(src, uv + vec2(-h.x, h.y)).rgb + texture(src, uv + h).rgb
              + texture(src, uv + vec2(h.x, -h.y)).rgb + texture(src, uv - h).rgb);
    color = texture(base, uv).rgb + c * (0.8 / 12.0);
}
