#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0, rgba32f) uniform readonly image3D A0;
layout(set = 0, binding = 1, rgba32f) uniform readonly image3D B0;
layout(set = 0, binding = 2, rgba16f) uniform readonly image3D W0;
layout(set = 0, binding = 3, rgba16f) uniform readonly image3D L0;
layout(set = 0, binding = 4, rgba8) uniform readonly image3D M;
layout(set = 0, binding = 5, rgba8) uniform readonly image3D FACE;
layout(set = 0, binding = 6, rgba16f) uniform writeonly image3D VOL;   // rgb light scattered towards the eye per metre, a extinction per metre
layout(set = 0, binding = 7, rgba16f) uniform writeonly image3D SURF;  // char Ts wet stain
layout(set = 0, binding = 8, rgba16f) uniform image3D HIST;            // scorch stain - -
layout(set = 0, binding = 9, rgba32f) uniform writeonly image2D LIST;  // burning cells
layout(set = 0, binding = 10, rgba32f) uniform writeonly image2D PLUME; // smoky cells leaving the top/outside
layout(set = 0, binding = 11, std430) buffer HDR { uint burnN; uint plumeN; uint burnSum; uint hotN; uint lostSum; uint capSum; uint gasMax; uint flameSum; uint pad[24]; } hdr;
layout(set = 0, binding = 12, std430) buffer BLK { uint v[]; } blk;     // per block: T S burn Tsmax L O G steam+CO (fixed point)
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec4 a = imageLoad(A0, c), b = imageLoad(B0, c), w = imageLoad(W0, c), m = imageLoad(M, c);
	vec4 h = imageLoad(HIST, c);
	vec4 f = imageLoad(FACE, c);
	vec4 LL = imageLoad(L0, c);
	float L = LL.a;
	h.y = min(1.0, h.y + a.y * smoothstep(60.0, 300.0, a.x) * 0.012 * pc.dt);
	if (m.x > 0.0) h.x = max(h.x, max(1.0 - b.x, smoothstep(170.0, 420.0, b.y) * 0.72));
	imageStore(HIST, c, h);
	vec4 s = m.x > 0.0 ? vec4(h.x, b.y, b.z, h.y) : vec4(0.0, a.x * 0.8, 0.0, h.y);
	float wz = w.z;
	if (m.x <= 0.0) {
		const ivec3 dirs[6] = ivec3[6](ivec3(-1,0,0), ivec3(1,0,0), ivec3(0,-1,0), ivec3(0,1,0), ivec3(0,0,-1), ivec3(0,0,1));
		for (int i = 0; i < 6; i++) {
			ivec3 n = c + dirs[i];
			if (!inside(n) || imageLoad(M, n).x <= 0.0) continue;
			float op = pick(i % 2 == 0 ? f.xyz : imageLoad(FACE, n).xyz, i / 2);
			if (op < 0.5) continue;
			vec4 bn = imageLoad(B0, n);
			s.x = max(s.x, imageLoad(HIST, n).x); s.y = max(s.y, bn.y); s.z = max(s.z, bn.z);
			wz = max(wz, imageLoad(W0, n).z);
		}
	}
	// spray knocks the glow off a surface at once, even while the fire behind it keeps it hot
	float hotk = smoothstep(120.0, 380.0, max(a.x, s.y));
	s.y = mix(s.y, min(s.y, 130.0), 0.85 * wz);
	s.z = max(s.z, wz * 0.35);
	imageStore(SURF, c, s);
	vec3 ed = min(vec3(c) + 0.5, vec3(N) - vec3(c) - 0.5) * HS;
	float edge = f.a > 0.5 ? smoothstep(0.2, 1.4, min(ed.x, ed.z)) * smoothstep(0.1, 1.0, (float(N.y - c.y) - 0.5) * HS.y) : 1.0;
	float soot = a.y * a.y / (a.y + 0.06) * 2.3 * edge, steam = (w.x * 1.5 + w.z * hotk * 0.45) * edge;
	vec3 lit = LL.rgb + vec3(1.0, 0.40, 0.11) * L * 1.5;
	vec3 sc = lit * (soot * vec3(0.17, 0.16, 0.15) + steam * 0.75);
	sc += (vec3(1.0, 0.33, 0.05) * w.y * 3.0 + vec3(1.0, 0.2, 0.02) * max(a.x - 520.0, 0.0) / 600.0 * min(a.y, 1.0) * 0.9) * (1.0 - 0.7 * w.z);
	float knock = 1.0 - 0.65 * w.z;      // flames sit lower under the spray
	imageStore(VOL, c, vec4(sc, soot + steam));
	if (b.w > 0.03) {                    // listed as 2 and up: things that feed the fire
		uint i = atomicAdd(hdr.burnN, 1u);
		if (i < 4096u) imageStore(LIST, ivec2(i % 64u, i / 64u), vec4((vec3(c) + 0.5) * HS, m.w > 0.75 ? 2.0 + b.w * knock : b.w * 0.6 * knock));
		atomicAdd(hdr.burnSum, uint(b.w * 100.0));
	}
	if (w.y > 0.12) {
		uint i = atomicAdd(hdr.burnN, 1u);
		if (i < 4096u) imageStore(LIST, ivec2(i % 64u, i / 64u), vec4((vec3(c) + 0.5) * HS, -min(w.y, 1.0) * knock));
		atomicAdd(hdr.flameSum, uint(w.y * 100.0));
	}
	if (f.a > 0.5 && a.y > 0.05 && c.y > 22) {
		uint i = atomicAdd(hdr.plumeN, 1u);
		if (i < 4096u) imageStore(PLUME, ivec2(i % 64u, i / 64u), vec4((vec3(c) + 0.5) * HS, a.y));
	}
	if (m.x > 0.0) {
		if (b.y > m.y * 700.0 && b.x > 0.08) atomicAdd(hdr.hotN, 1u);
		atomicAdd(hdr.capSum, uint(m.x * 100.0));
		atomicAdd(hdr.lostSum, uint(m.x * 100.0 * h.x));
	}
	atomicMax(hdr.gasMax, uint(a.w * 1000.0));
	ivec3 q = c / 2;
	uint bi = uint(q.x + q.y * (N.x / 2) + q.z * (N.x / 2) * (N.y / 2)) * 8u;
	atomicAdd(blk.v[bi], uint(a.x));
	atomicAdd(blk.v[bi + 1u], uint(a.y * 1000.0));
	atomicAdd(blk.v[bi + 2u], uint((b.w + w.y) * 1000.0));
	atomicMax(blk.v[bi + 3u], m.x > 0.0 ? uint(b.y) : 0u);
	atomicAdd(blk.v[bi + 4u], uint(L * 1000.0));
	atomicAdd(blk.v[bi + 5u], uint(a.z * 1000.0));
	atomicAdd(blk.v[bi + 6u], uint(a.w * 1000.0));
	atomicAdd(blk.v[bi + 7u], uint(w.x * 1000.0) | (uint(w.w * 1000.0) << 16)); // steam low, carbon monoxide high
}

