#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0) uniform sampler3D V0;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image3D V1;
layout(set = 0, binding = 2, rgba32f) uniform readonly image3D A1;
layout(set = 0, binding = 3, rgba8) uniform readonly image3D FACE;
struct Fan { vec4 p; vec4 d; };
layout(set = 0, binding = 4, std430) readonly buffer FAN { Fan f[]; } fan;
float buoy(ivec3 c) { vec4 a = imageLoad(A1, c); return 14.0 * (a.x - AMB) / (a.x + 273.0) - a.y * 0.12; }
vec3 vat(vec3 g) { // g = position in grid units; each component lives on its own minus face
	vec3 s = 1.0 / vec3(N);
	return vec3(textureLod(V0, (g + vec3(0.5, 0.0, 0.0)) * s, 0.0).x,
				textureLod(V0, (g + vec3(0.0, 0.5, 0.0)) * s, 0.0).y,
				textureLod(V0, (g + vec3(0.0, 0.0, 0.5)) * s, 0.0).z);
}
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec4 f = imageLoad(FACE, c);
	vec3 k = pc.dt / HS;
	vec3 g = vec3(c) + 0.5;
	vec3 v;
	vec3 gx = g - vec3(0.5, 0, 0), gy = g - vec3(0, 0.5, 0), gz = g - vec3(0, 0, 0.5);
	v.x = vat(gx - vat(gx) * k).x;
	v.y = vat(gy - vat(gy) * k).y;
	v.z = vat(gz - vat(gz) * k).z;
	if (c.y > 0) v.y += 0.5 * (buoy(c) + buoy(c - ivec3(0, 1, 0))) * pc.dt;
	v *= 1.0 - 0.28 * pc.dt;
	if (f.a > 0.5) v.xz += (pc.wind - v.xz) * min(1.0, 0.6 * pc.dt);
	for (int i = 0; i < pc.nfan; i++) {
		vec3 d = g * HS - fan.f[i].p.xyz;
		float ax = dot(d, fan.f[i].d.xyz);
		float r = length(d - ax * fan.f[i].d.xyz);
		float R = fan.f[i].p.w * (1.0 + max(ax, 0.0) * 0.22);
		if (ax > -0.3 && ax < 3.2 && r < R) {
			vec3 tv = fan.f[i].d.xyz * fan.f[i].d.w * (1.0 - r / R * 0.5);
			v += (tv - v) * min(1.0, 7.0 * pc.dt) * (1.0 - max(ax, 0.0) / 3.4);
		}
	}
	v = clamp(v, vec3(-3.6), vec3(3.6));
	v *= smoothstep(vec3(0.0), vec3(0.004), f.xyz);
	imageStore(V1, c, vec4(v, 0.0));
}

