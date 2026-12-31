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
			float t = min(inflow + mix0, 0.55);
			da += (imageLoad(A1, m) - a) * t; dw += (imageLoad(W1, m) - w) * t; sum += t;
		} else if (ax != 1) { float t = min(inflow, 0.3); da += (AMBA - a) * t; dw -= w * t; }
		if (inside(p)) {
			float o = pick(imageLoad(FACE, p).xyz, ax);
			float vp = pick(imageLoad(V, p).xyz, ax) * o;
			float t = min(max(-vp, 0.0) * k + (o > 0.5 ? dm + 0.04 * abs(vp) * k : 0.0), 0.55);
			da += (imageLoad(A1, p) - a) * t; dw += (imageLoad(W1, p) - w) * t; sum += t;
		} else { da += (AMBA - a) * 0.1; dw -= w * 0.1; }
	}
	float lim = sum > 0.95 ? 0.95 / sum : 1.0;
	vec2 fixed_w = w.zw;                 // spray marks a place, it does not drift with the air
	a += da * lim; w += dw * lim;
	if (any(lessThan(c.xz, ivec2(2))) || any(greaterThanEqual(c.xz, N.xz - 2)) || c.y >= N.y - 2) { a = mix(a, AMBA, 0.2); w *= 0.8; }
	imageStore(A0, c, a);
	w.zw = fixed_w;
	imageStore(W0, c, w);
	imageStore(B0, c, imageLoad(B1, c));
}
