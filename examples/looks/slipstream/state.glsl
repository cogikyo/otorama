const int silkStock = 0;
const int cardStock = 1;
const int sunStock = 2;
const int etchedStock = 3;
const int woodStock = 4;

struct Inks {
    vec3 night;
    vec3 body;
    vec3 foil;
    vec3 edge;
    vec3 sheet;
};

layout(std430)
#ifndef WRITE_STATE
readonly
#endif
buffer Flight {
    vec4 flight;
    vec4 press;
    vec3 paper;
    float age;
    int stock;
    int head;
    double distanceFlown;
    float velocity;
    float cool;
    float energy;
    float surplus;
    float pressure;
    float loud;
    float weight;
    float vigor;
    int previous;
    int older;
    float evidence;
    float variation;
    vec3 fast;
    vec3 sustained;
    vec3 baseline;
    float occupied;
    float clearance;
    float rail;
    vec2 flutes[16];
    Inks inks;
    vec4 previousFlight;
    vec4 previousPaper;
    float registration;
    float fresh;
    int wipe;
    float working;
    double feed;
};
