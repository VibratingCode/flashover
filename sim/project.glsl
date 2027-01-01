#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0, rgba16f) uniform readonly image3D V1;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image3D V0;
layout(set = 0, binding = 2, r32f) uniform readonly image3D P;
layout(set = 0, binding = 3, rgba8) uniform readonly image3D FACE;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec3 o = imageLoad(FACE, c).xyz;
	vec3 v = imageLoad(V1, c).xyz;
	float p = imageLoad(P, c).r;
	if (c.x > 0) v.x -= (p - imageLoad(P, c - ivec3(1,0,0)).r) / HS.x;
	if (c.y > 0) v.y -= (p - imageLoad(P, c - ivec3(0,1,0)).r) / HS.y;
	if (c.z > 0) v.z -= (p - imageLoad(P, c - ivec3(0,0,1)).r) / HS.z;
	v = clamp(v, vec3(-3.6), vec3(3.6)) * smoothstep(vec3(0.0), vec3(0.004), o);
	imageStore(V0, c, vec4(v, 0.0));
}

