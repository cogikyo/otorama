const int fanRays = 896;
const int freeRays = 64;

struct Guide {
    vec4 line;
    vec2 knots, turn;
    float gap, light;
};

layout(std430)
#ifndef UPDATE
    readonly
#else
    coherent
#endif
    buffer Optics {
    vec4 lens;
    float tilt, desk, beamY, spread;
    float wide, phase, strike, exitPulse;
    float shutter, lift, fill, activeGain;
    float tiled, grip, leadID;
    int rays;
    float loud, pressure, solo;
    float key, noteAge, prominence;
    int traversal[16];
    vec4 body, speed;
    double angleSum;
    float tension, hit, silent, fast, slow, cool, release;
    float stereo[64];
    vec4 paths[150];
    vec4 spectrum[150];
    Guide guides[576];
};

float heightAt(float x) { return beamY + .19 * (x - 440.); }
