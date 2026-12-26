#version 430
in vec2 uv;
uniform sampler2D src, uWall;
out vec4 color;
void main() {
    vec4 layer = texelFetch(src, ivec2(gl_FragCoord.xy), 0);
    color = vec4(layer.rgb + (1.0-layer.a)*texture(uWall, uv).rgb, 1.0);
}
