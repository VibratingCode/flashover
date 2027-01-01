#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0, rgba16f) uniform readonly image3D V1;
layout(set = 0, binding = 1, r32f) uniform readonly image3D DIVT;
layout(set = 0, binding = 2, r32f) uniform writeonly image3D RHS;
layout(set = 0, binding = 3, rgba8) uniform readonly image3D FACE;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec3 v = imageLoad(V1, c).xyz * imageLoad(FACE, c).xyz;
	float hx = 0.0, hy = 0.0, hz = 0.0;
	ivec3 n = c + ivec3(1,0,0); if (inside(n)) hx = imageLoad(V1, n).x * imageLoad(FACE, n).x;
	n = c + ivec3(0,1,0); if (inside(n)) hy = imageLoad(V1, n).y * imageLoad(FACE, n).y;
	n = c + ivec3(0,0,1); if (inside(n)) hz = imageLoad(V1, n).z * imageLoad(FACE, n).z;
	float d = (hx - v.x) / HS.x + (hy - v.y) / HS.y + (hz - v.z) / HS.z - imageLoad(DIVT, c).r;
	imageStore(RHS, c, vec4(d));
}

