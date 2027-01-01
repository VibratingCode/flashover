#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0, r32f) uniform readonly image3D P0;
layout(set = 0, binding = 1, r32f) uniform writeonly image3D P1;
layout(set = 0, binding = 2, r32f) uniform readonly image3D RHS;
layout(set = 0, binding = 3, rgba8) uniform readonly image3D FACE;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	if (any(lessThan(c.xz, ivec2(1))) || any(greaterThanEqual(c.xz, N.xz - 1)) || c.y >= N.y - 1) { imageStore(P1, c, vec4(0)); return; }
	const vec3 WT = vec3(1.0, 4.0, 1.0);
	vec3 o = imageLoad(FACE, c).xyz * WT;
	vec3 q = vec3(imageLoad(FACE, c + ivec3(1,0,0)).x, imageLoad(FACE, c + ivec3(0,1,0)).y, imageLoad(FACE, c + ivec3(0,0,1)).z) * WT;
	float s = o.x * imageLoad(P0, c - ivec3(1,0,0)).r + q.x * imageLoad(P0, c + ivec3(1,0,0)).r
			+ q.y * imageLoad(P0, c + ivec3(0,1,0)).r
			+ o.z * imageLoad(P0, c - ivec3(0,0,1)).r + q.z * imageLoad(P0, c + ivec3(0,0,1)).r;
	if (c.y > 0) s += o.y * imageLoad(P0, c - ivec3(0,1,0)).r;
	float w = dot(o, vec3(1)) + dot(q, vec3(1));
	float p = (s - imageLoad(RHS, c).r * 0.25) / (w + 0.0005);
	imageStore(P1, c, vec4(p));
}

