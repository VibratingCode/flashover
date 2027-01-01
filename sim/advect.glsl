#[compute]
#version 450
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "common.glslinc"
layout(set = 0, binding = 0, rgba32f) uniform readonly image3D A1;
layout(set = 0, binding = 1, rgba32f) uniform writeonly image3D A0;
layout(set = 0, binding = 2, rgba16f) uniform readonly image3D W1;
layout(set = 0, binding = 3, rgba16f) uniform writeonly image3D W0;
layout(set = 0, binding = 4, rgba16f) uniform readonly image3D V;
layout(set = 0, binding = 5, rgba8) uniform readonly image3D FACE;
layout(set = 0, binding = 6, rgba32f) uniform readonly image3D B1;
layout(set = 0, binding = 7, rgba32f) uniform writeonly image3D B0;
const vec4 AMBA = vec4(AMB, 0.0, 1.0, 0.0);
// Hot gas lying over cooler gas is stable: turbulence does not carry across
// that boundary. This is why smoke hangs under a ceiling as a layer with clear
// air beneath it, fills a room from the top down, and only leaves when the
// layer has dropped to the head of a door or a window. `up` and `dn` are the
// temperatures above and below a horizontal face.
float calm(float up, float dn) { return 1.0 - 0.96 * smoothstep(0.4, 4.0, up - dn); }
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec4 a = imageLoad(A1, c), w = imageLoad(W1, c);
	vec4 da = vec4(0), dw = vec4(0);
	float sum = 0.0;
	vec3 vm = imageLoad(V, c).xyz * imageLoad(FACE, c).xyz;
	for (int ax = 0; ax < 3; ax++) {
		ivec3 e = ivec3(ax == 0, ax == 1, ax == 2);
		ivec3 m = c - e, p = c + e;
		float h = ax == 1 ? HS.y : HS.x, k = pc.dt / h, dm = 0.03 * pc.dt / (h * h);
		// flow entering through the minus face, plus a little turbulent mixing
		float mix0 = 0.0, inflow = max(pick(vm, ax), 0.0) * k;
		if (inside(m)) {
			float o = pick(imageLoad(FACE, c).xyz, ax);
			mix0 = o > 0.5 ? dm + 0.04 * abs(pick(vm, ax)) * k : 0.0;
			if (ax == 1) mix0 *= calm(a.x, imageLoad(A1, m).x);
			float t = min(inflow + mix0, 0.55);
			da += (imageLoad(A1, m) - a) * t; dw += (imageLoad(W1, m) - w) * t; sum += t;
		} else if (ax != 1) { float t = min(inflow, 0.3); da += (AMBA - a) * t; dw -= w * t; }
		if (inside(p)) {
			float o = pick(imageLoad(FACE, p).xyz, ax);
			float vp = pick(imageLoad(V, p).xyz, ax) * o;
			float mixp = o > 0.5 ? dm + 0.04 * abs(vp) * k : 0.0;
			if (ax == 1) mixp *= calm(imageLoad(A1, p).x, a.x);
			float t = min(max(-vp, 0.0) * k + mixp, 0.55);
			da += (imageLoad(A1, p) - a) * t; dw += (imageLoad(W1, p) - w) * t; sum += t;
		} else { da += (AMBA - a) * 0.1; dw -= w * 0.1; }
	}
	float lim = sum > 0.95 ? 0.95 / sum : 1.0;
	float mark = w.z;                    // spray marks a place, it does not drift with the air
	vec4 was = a;
	a += da * lim; w += dw * lim;
	// Carrying gas up or down one cell at a time smears a boundary a little on
	// every step. Where the air is layered, put back what that smearing took,
	// never past what the cells above and below held: the underside of a smoke
	// layer stays an edge you can see and crawl under.
	ivec3 up = c + ivec3(0, 1, 0), dn = c - ivec3(0, 1, 0);
	if (inside(up) && inside(dn) && imageLoad(FACE, c).y > 0.5 && imageLoad(FACE, up).y > 0.5) {
		vec4 hi = imageLoad(A1, up), lo = imageLoad(A1, dn);
		float t = min(0.5 * (abs(vm.y) + abs(imageLoad(V, up).y)) * pc.dt / HS.y, 0.5);
		float d = 0.5 * t * (1.0 - t) * 0.9 * smoothstep(0.4, 4.0, hi.x - lo.x);
		a = clamp(a - d * (hi - 2.0 * was + lo), min(min(min(hi, lo), was), a), max(max(max(hi, lo), was), a));
	}
	if (any(lessThan(c.xz, ivec2(2))) || any(greaterThanEqual(c.xz, N.xz - 2)) || c.y >= N.y - 2) { a = mix(a, AMBA, 0.2); w *= 0.8; }
	imageStore(A0, c, a);
	w.z = mark;
	imageStore(W0, c, w);
	imageStore(B0, c, imageLoad(B1, c));
}

