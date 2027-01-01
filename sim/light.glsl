#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
// rgb: lamps and sky, a: firelight. Spreads through openings, stopped by walls, dimmed by smoke.
layout(set = 0, binding = 0, rgba16f) uniform readonly image3D L0;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image3D L1;
layout(set = 0, binding = 2, rgba32f) uniform readonly image3D A0;
layout(set = 0, binding = 3, rgba32f) uniform readonly image3D B0;
layout(set = 0, binding = 4, rgba16f) uniform readonly image3D W0;
layout(set = 0, binding = 5, rgba8) uniform readonly image3D FACE;
layout(set = 0, binding = 6, rgba8) uniform readonly image3D EMIT;
layout(set = 0, binding = 7, rgba8) uniform readonly image3D M;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec4 a = imageLoad(A0, c), b = imageLoad(B0, c), f = imageLoad(FACE, c);
	vec4 self = imageLoad(L0, c);
	vec4 s = vec4(0.0);
	for (int i = 0; i < 6; i++) {
		int ax = i / 2;
		ivec3 e = ivec3(ax == 0, ax == 1, ax == 2);
		ivec3 n = i % 2 == 0 ? c - e : c + e;
		float wt = ax == 1 ? 2.0 : 1.0;
		if (!inside(n)) { s += self * wt * 0.9; continue; }
		float op = smoothstep(0.1, 0.6, pick(i % 2 == 0 ? f.xyz : imageLoad(FACE, n).xyz, ax));
		s += mix(self * 0.78, imageLoad(L0, n), op) * wt;
	}
	float hot = max(a.x - 380.0, 0.0) / 600.0;
	vec4 w = imageLoad(W0, c);
	float E = (b.w * 1.6 + w.y * 1.1 + hot * hot * min(a.y, 1.0) * 0.12) * (1.0 - 0.6 * w.z);
	float absorb = 0.985 - 0.07 * min(a.y, 2.0);
	if (imageLoad(M, c).w > 0.75) absorb -= 0.10;
	vec4 r = s / 8.0 * absorb + vec4(imageLoad(EMIT, c).rgb * 1.6, E * 0.6);
	if (f.a > 0.5) r.rgb = mix(r.rgb, pc.sky.rgb, 0.35);
	imageStore(L1, c, min(r, vec4(12.0)));
}

