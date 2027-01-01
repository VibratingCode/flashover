#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0, rgba32f) uniform readonly image3D A0;   // T soot O2 fuelgas
layout(set = 0, binding = 1, rgba32f) uniform writeonly image3D A1;
layout(set = 0, binding = 2, rgba32f) uniform readonly image3D B0;   // fuel Ts wet burn
layout(set = 0, binding = 3, rgba32f) uniform writeonly image3D B1;
layout(set = 0, binding = 4, rgba16f) uniform readonly image3D W0;   // steam flame spray CO(percent)
layout(set = 0, binding = 5, rgba16f) uniform writeonly image3D W1;
layout(set = 0, binding = 6, rgba16f) uniform readonly image3D L0;
layout(set = 0, binding = 7, rgba8) uniform readonly image3D M;      // capacity ignition strength kind
layout(set = 0, binding = 8, rgba8) uniform readonly image3D FACE;   // open x- y- z-, outdoor
layout(set = 0, binding = 9, r32f) uniform writeonly image3D DIVT;
struct Dep { vec4 p; vec4 v; };                                      // xyz radius (negative: it is foam) | water gascool heat blast
layout(set = 0, binding = 10, std430) readonly buffer DEP { Dep d[]; } dep;

void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec4 a = imageLoad(A0, c);
	vec4 b = imageLoad(B0, c);
	vec4 w = imageLoad(W0, c);
	vec4 m = imageLoad(M, c);
	vec4 f = imageLoad(FACE, c);
	float L = imageLoad(L0, c).a;
	float dt = pc.dt;
	vec3 wp = (vec3(c) + 0.5) * HS;
	float divt = 0.0;
	float T0 = a.x;

	// --- player water, ignition sources, blasts
	float water = 0.0, foam = 0.0, cool = 0.0, heat = 0.0, blast = 0.0;
	for (int i = 0; i < pc.ndep; i++) {
		vec4 dp = dep.d[i].p;
		float q = length(wp - dp.xyz) / max(abs(dp.w), 0.05);
		if (q < 1.0) {
			float k = 1.0 - q * q;
			vec4 v = dep.d[i].v * k;
			if (dp.w < 0.0) foam += v.x; else water += v.x;
			cool += v.y; heat += v.z; blast += v.w;
		}
	}
	// where spray is landing right now: builds in a moment, fades over a second or two
	float hit = 1.0 - exp(-((water + foam) * 0.30 + cool * 0.45));
	w.z = hit > w.z ? mix(w.z, hit, min(1.0, dt * 7.0)) : w.z * (1.0 - min(1.0, dt * 0.8));
	if (cool > 0.0 && a.x > 60.0) {
		float k = 1.0 - exp(-cool * dt);
		float drop = (a.x - 60.0) * k;
		a.x -= drop;
		w.x += drop * 0.0016;
		a.y *= 1.0 - k * 0.12;
		divt -= drop / (a.x + 293.0) / dt * 0.35;
	}
	if (blast > 0.0) { a.x = min(1100.0, a.x + blast * dt * 900.0); w.y += blast * dt * 4.0; divt += blast * 10.0; }

	// --- neighbours
	const ivec3 dirs[6] = ivec3[6](ivec3(-1,0,0), ivec3(1,0,0), ivec3(0,-1,0), ivec3(0,1,0), ivec3(0,0,-1), ivec3(0,0,1));
	float flameIn = 0.0, wallCond = 0.0, nbF = 0.0;
	for (int i = 0; i < 6; i++) {
		ivec3 n = c + dirs[i];
		if (!inside(n)) continue;
		int ax = i / 2;
		float open = pick((i % 2 == 0) ? f.xyz : imageLoad(FACE, n).xyz, ax);
		vec4 bn = imageLoad(B0, n);
		float wt = i == 2 ? 1.25 : (i == 3 ? 0.18 : 0.5);
		if (open > 0.5) {
			flameIn += bn.w * wt;
			nbF = max(nbF, max(imageLoad(W0, n).y, bn.w * 0.8));
		} else if (bn.x > 0.0) {
			wallCond += max(bn.y - b.y, 0.0);
		}
	}

	// --- solid surface
	float cap = m.x;
	float burn = b.w;
	if (cap > 0.0) {
		float Tig = m.y * 1000.0;
		float str = m.z;
		// Water wets a surface as far as it will hold, 1.6, and the rest runs off.
		// Foam clings: it builds a blanket on top of that, up to 3.2, which lasts
		// far longer and keeps air off what is underneath. Burning liquid is the
		// other way about. Water goes straight through it and sits underneath
		// doing nothing but throwing the fire about; only a blanket shuts it.
		bool liquid = m.w > 0.2 && m.w < 0.3;
		if (!liquid) b.z = max(b.z, min(b.z + water * dt, 1.6));
		b.z = min(b.z + foam * dt * 1.6, 3.2);
		if (liquid && water > 0.0 && burn > 0.1) { a.x = min(a.x + water * dt * 240.0, 1150.0); w.y = max(w.y, min(water * 0.5, 1.0)); }
		float wetk = liquid ? max(b.z - 1.1, 0.0) : b.z;   // how far the surface is actually protected
		b.y += heat * dt;
		float grow = pc.pad;                 // mission pacing: slows heating of fuel, never cooling
		float hc = m.w > 0.75 ? 0.055 : 0.04;
		b.y += (a.x - b.y) * hc * (a.x > b.y ? grow : 1.0) * dt;
		b.y += min(L, 5.0) * 9.0 * grow * dt;
		// The layer of hot smoke under a ceiling radiates down on everything
		// beneath it. That, more than touching flame, is what brings a whole room
		// to the point of catching at once. Look up through open air only: a floor
		// or a shelf overhead is shade.
		float over = 0.0;
		for (int k = 1; k <= 6; k++) {
			ivec3 u = c + ivec3(0, k, 0);
			if (!inside(u) || imageLoad(FACE, u).y < 0.5) break;
			if ((k & 1) == 0) { vec4 au = imageLoad(A0, u); over = max(over, au.x * min(au.y * 3.0 + 0.25, 1.0)); }
		}
		b.y += max(over - b.y, 0.0) * 0.0045 * grow * dt;
		b.y += min(flameIn, 2.2) * 16.0 * grow * dt * (1.0 - smoothstep(0.03, 0.25, wetk));
		b.y += wallCond * 0.0035 * dt;
		b.y -= max(b.y - AMB, 0.0) * 0.012 * dt;
		if (b.y > 100.0 && b.z > 0.0) {
			float e = min(b.z, (b.y - 90.0) * 0.012 * dt + 0.0005);
			b.z -= e;
			b.y -= e * 620.0;
			w.x += e * 2.6;
			divt += e / dt * 1.4;                // water boiled off a hot surface swells 1700 times and pushes gas out
			a.x = max(60.0, a.x - e * 260.0);
		}
		b.z = max(0.0, b.z - 0.006 * dt * (1.0 + min(b.z, 1.6)));  // a blanket breaks down no faster for being thick
		float target = smoothstep(Tig * 0.86, Tig * 1.12, b.y)
			* smoothstep(0.08, 0.40, a.z)
			* smoothstep(0.0, 0.18, b.x)
			* (1.0 - smoothstep(0.04, 0.35, wetk)) * str;
		// starved fires smoulder: they keep themselves hot and wait for air
		if (b.y > Tig * 0.72 && b.x > 0.1 && wetk < 0.08) { target = max(target, 0.028); b.y += max(Tig * 1.06 - b.y, 0.0) * 0.10 * dt; }
		burn += (target - burn) * min(1.0, dt * (target > burn ? 0.9 : 3.0));
		if (burn < 0.004) burn = 0.0;
		b.y = min(b.y + burn * 150.0 * dt * (1.0 - smoothstep(560.0, 800.0, b.y)), 950.0);
		// pc.sky.a is how fast this building burns away: a heavily loaded house lasts longer at the same heat
		b.x = max(0.0, b.x - burn * dt * 0.0072 / max(cap, 0.05) * (liquid ? 0.22 : 1.0) * pc.sky.a);   // a pool burns from the top down, for a long time
		// pyrolysis: hot fuel starved of air gives off flammable gas instead of flame
		float pyro = smoothstep(210.0, 480.0, b.y) * smoothstep(0.0, 0.2, b.x) * (1.0 - smoothstep(0.05, 0.4, wetk)) * str;
		if (liquid) pyro = max(pyro, smoothstep(40.0, 160.0, b.y) * smoothstep(0.0, 0.2, b.x) * (1.0 - smoothstep(0.05, 0.4, wetk)) * 0.5);   // fuel gives off vapour long before wood would
		float starved = 1.0 - smoothstep(0.25, 0.75, a.z);
		a.w += pyro * (0.016 + 0.10 * starved) * max(0.0, 1.0 - a.w * 1.4) * dt;
		a.y += (pyro * 0.03 + pyro * starved * 0.03) * dt;
		b.x = max(0.0, b.x - pyro * starved * dt * 0.0008 / max(cap, 0.05));
		// surface combustion
		float q = burn * dt;
		a.x += q * 1500.0;
		a.z = max(0.0, a.z - q * 0.17);
		a.y += q * 0.5;
		w.w += q * (0.05 + 1.1 * starved) + pyro * starved * 0.03 * dt; // short of air it makes carbon monoxide
		divt += burn * 1500.0 / (a.x + 293.0) * 0.22;
		a.x += (b.y - a.x) * 0.10 * dt;
		b.w = burn;
	}

	// --- gas phase combustion: rollover, flashover, backdraft
	if (a.w > 0.035 && a.z > 0.12 && (a.x > 430.0 || nbF > 0.14 || w.y > 0.14)) {
		float r = min(a.w, a.z * 0.7) * min(1.0, 7.0 * dt);
		a.w -= r; a.z -= r * 0.18;
		a.x += r * 1700.0;
		a.y += r * 0.22;
		w.w += r * (0.25 + 1.6 * (1.0 - smoothstep(0.25, 0.75, a.z)));
		w.y = max(w.y, min(r / dt * 0.55, 1.6));
		divt += r / dt * 1700.0 / (a.x + 293.0) * 0.5;
	}

	// --- losses
	a.x -= max(a.x - AMB, 0.0) * (0.022 + 0.00000009 * a.x * a.x * (0.3 + min(a.y, 1.5))) * dt;
	if (f.a > 0.5) {
		// Out of doors the gas cools and thins, but not at once: what leaves the
		// top of a window stays hot enough to climb the wall above it, and you can
		// see from the street which openings a fire is breathing out of.
		a.x += (AMB - a.x) * 0.20 * dt;
		a.y *= 1.0 - 0.06 * dt;
		a.z += (1.0 - a.z) * 0.8 * dt;
		a.w *= 1.0 - 0.5 * dt;
		w.x *= 1.0 - 0.6 * dt;
		w.w *= 1.0 - 0.6 * dt;
	}
	a.y *= 1.0 - 0.004 * dt;
	w.x *= 1.0 - 0.10 * dt;
	w.y *= 1.0 - min(1.0, 4.5 * dt);
	a.x = clamp(a.x, AMB, 1150.0);
	a.y = clamp(a.y, 0.0, 3.0);
	a.z = clamp(a.z, 0.0, 1.0);
	a.w = clamp(a.w, 0.0, 1.0);
	w.x = clamp(w.x, 0.0, 2.0);
	w.w = clamp(w.w, 0.0, 6.0);
	imageStore(A1, c, a);
	imageStore(B1, c, b);
	imageStore(W1, c, w);
	imageStore(DIVT, c, vec4(clamp(divt, -6.0, 14.0)));
}

