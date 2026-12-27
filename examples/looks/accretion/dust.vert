#version 430
#include "lab.glsl"
#include "sprite.glsl"

void main() {
    int id = limit - 1 - gl_InstanceID;
    if (uKind == 0) {
        int rank = gl_InstanceID;
        int tile = 0;
        for (; tile < tiles - 1; ++tile) {
            int n = int(totals[tile]);
            if (rank < n) break;
            rank -= n;
        }
        id = indices[address(tile, rank)];
    }
    drawSprite(Sprite(axes[id], tints[id]), false);
}
