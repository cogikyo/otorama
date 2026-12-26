#version 430
#include "lab.glsl"
layout(std430) readonly buffer Bed { uvec2 deposits[]; };
out vec4 color;
void main() {
    ivec2 cell=ivec2(gl_FragCoord.xy);
    int i=cell.x+960*cell.y;
    float mass=0.;
    ivec4 taps=clamp(cell.x+ivec4(-2,-1,1,2),0,959);
    for(int j=-2;j<=2;j++) {
        int p=960*clamp(cell.y+j,0,539);
        uint line=deposits[p+taps.x].x+deposits[p+taps.w].x
                 +4u*(deposits[p+taps.y].x+deposits[p+taps.z].x)
                 +6u*deposits[p+cell.x].x;
        mass+=float(line)*(abs(j)==2 ? 1.:j==0 ? 6.:4.);
    }
    color=vec4(mass*.584/(2048.*256.),float(deposits[i].y)/2048.,0.,0.);
}
