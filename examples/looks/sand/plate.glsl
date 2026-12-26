struct Grain { vec4 pos; vec4 vel; vec4 facet; };
#ifndef UPDATE
readonly
#endif
layout(std430) buffer Plate { Grain g[]; };
