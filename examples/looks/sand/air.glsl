#ifndef UPDATE
readonly
#endif
layout(std430) buffer Air {
    uint levels[4096];
    uint flight[];
};
uint band(float height) {
    return min(4095u,uint(height*16.));
}
