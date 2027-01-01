// Shared look for the whole game: light field, headlamp, scene lights, raymarched smoke, tonemapping.
// Everything is unshaded for the engine and lit here, which keeps the headset to one cheap forward pass.
uniform sampler3D surf_tex : filter_linear, repeat_disable;   // char, temperature, wet, soot stain
uniform sampler3D light_tex : filter_linear, repeat_disable;  // rgb lamps and sky, a firelight
uniform sampler3D vol_tex : filter_linear, repeat_disable;    // rgb scattered light, a extinction
uniform sampler3D flow_tex : filter_linear, repeat_disable;   // which way the air is moving, metres a second
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform vec3 lamp_pos;
global uniform vec3 lamp_dir;
global uniform float lamp_on;
global uniform vec4 fire_glow;      // xyz centre, w strength of the fire seen from outside
global uniform vec4 flash;          // red, blue, flood lights, exposure
global uniform vec3 sky_light;
global uniform vec3 moon_dir;
global uniform vec3 truck_pos;
global uniform float smoke_steps;
global uniform float fx_level;      // 0 headset and handheld, 1 balanced, 2 high
global uniform vec4 seat_a;         // the two strongest fires: xyz, w strength with flicker
global uniform vec4 seat_b;
global uniform vec3 sim_o;
global uniform vec3 sim_s;
#define SIM_S sim_s

vec3 tonemap(vec3 x) {
	x *= flash.w;
	return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}
bool in_box(vec3 u) { return all(greaterThan(u, vec3(0.0))) && all(lessThan(u, vec3(1.0))); }

float cone(vec3 p) { // headlamp intensity at a point
	vec3 d = p - lamp_pos; float r2 = dot(d, d) + 0.12;
	float c = dot(d, lamp_dir) / sqrt(r2);
	return lamp_on * (smoothstep(0.80, 0.97, c) * 1.0 + smoothstep(0.975, 0.995, c) * 1.6 + smoothstep(0.4, 0.85, c) * 0.10) * 9.5 / (r2 + 6.0);
}

// The fine grain of smoke: curls and holes smaller than the simulation's cells.
float curl(vec3 q, float t) {
	return textureLod(noise_tex, q.xy * 0.21 + vec2(q.z * 0.13, t * 0.045), 0.0).r + textureLod(noise_tex, q.zy * 0.34 + vec2(q.x * 0.11, t * 0.08), 0.0).g;
}

// Smoke between the eye and a point. rgb: light added, a: how much of the background survives.
vec4 smoke(vec3 ro, vec3 p, float jit, float steps) {
	vec3 rd = p - ro; float len = length(rd); rd /= max(len, 1e-4);
	vec3 inv = 1.0 / (rd + vec3(1e-5));
	vec3 a = (sim_o - ro) * inv, b = (sim_o + SIM_S - ro) * inv;
	vec3 mn = min(a, b), mx = max(a, b);
	float t0 = max(max(mn.x, mn.y), max(mn.z, 0.0));
	float t1 = min(min(mx.x, mx.y), min(mx.z, len));
	if (t1 <= t0 + 0.02) return vec4(0.0, 0.0, 0.0, 1.0);
	float n = clamp(ceil((t1 - t0) * (fx_level > 1.5 ? 2.6 : 1.4)), 2.0, steps);   // on high, fine enough to draw the underside of a layer cleanly
	float ds = (t1 - t0) / n;
	vec3 acc = vec3(0.0); float T = 1.0;
	float t = t0 + ds * jit;
	// two copies of the grain, each carried along by the air for a couple of seconds and then swapped for the other
	float pa = fract(TIME * 0.42), pb = fract(TIME * 0.42 + 0.5);
	float wa = 1.0 - abs(pa * 2.0 - 1.0);
	for (float i = 0.0; i < n; i += 1.0) {
		vec3 q = ro + rd * t;
		vec3 uvw = (q - sim_o) / SIM_S;
		vec4 v = texture(vol_tex, uvw);
		if (fx_level > 1.5 && v.a > 0.02) {
			// The grain rides the air that carries the smoke: out under the head of a
			// door, along a ceiling, up a stairwell, out of the top of a window. You
			// can read which way a fire is breathing from the way its smoke moves.
			vec3 fl = clamp(texture(flow_tex, uvw).xyz, vec3(-2.6), vec3(2.6)) * 2.1;
			float c = mix(curl(q - fl * pb, TIME * 0.25), curl(q - fl * pa, TIME * 0.25), wa);
			v *= clamp(0.12 + (c - 0.62) * 2.9, 0.15, 2.1);
		} else if (fx_level > 0.5 && v.a > 0.02) { // the same grain, simply drifting upward
			float c = curl(q, TIME);
			v *= clamp(0.12 + (c - 0.62) * 2.3, 0.15, 2.1);
		}
		float x = v.a * ds;
		float tr = exp(-x);
		vec3 s = v.rgb + v.a * vec3(0.20, 0.21, 0.23) * cone(q);
		acc += T * s * (v.a > 0.001 ? (1.0 - tr) / v.a : ds);
		T *= tr;
		if (T < 0.02) break;
		t += ds;
	}
	return vec4(acc, T);
}
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

float ggx(vec3 n, vec3 v, vec3 l, float r) {
	vec3 h = normalize(v + l); float a = r * r; a *= a;
	float nh = max(dot(n, h), 0.0); float d = nh * nh * (a - 1.0) + 1.0;
	return a / (3.1416 * d * d + 1e-4) * 0.25;
}

// Yard, street and truck lights: only for things that stand outside.
void outside(vec3 p, vec3 n, vec3 v, float r, inout vec3 dif, inout vec3 spc) {
	float nl = max(dot(n, moon_dir), 0.0);
	vec3 moon = sky_light * 2.5;
	dif += moon * nl + sky_light * (0.55 + 0.45 * n.y);
	spc += moon * nl * ggx(n, v, moon_dir, r);
	// street lamps
	for (int i = 0; i < 2; i++) {
		vec3 d = vec3(i == 0 ? -16.0 : 14.0, 5.8, 20.4) - p; float r2 = dot(d, d); vec3 l = d / sqrt(r2);
		vec3 c = vec3(1.0, 0.66, 0.34) * 13.0 / (r2 + 2.0) * smoothstep(0.25, 0.75, l.y) * max(dot(n, l), 0.0);
		dif += c; spc += c * ggx(n, v, l, r);
	}
	// truck flood lights on the house front
	{ vec3 d = truck_pos + vec3(-1.0, 3.4, -1.2) - p; float r2 = dot(d, d); vec3 l = d / sqrt(r2);
	  float k = smoothstep(0.35, 0.8, dot(-l, normalize(vec3(0.12, -0.2, -1.0))));
	  vec3 c = vec3(0.86, 0.93, 1.0) * flash.z * 30.0 / (r2 + 20.0) * k * max(dot(n, l) * 0.9 + 0.1, 0.0);
	  dif += c; spc += c * ggx(n, v, l, r); }
	// beacons
	for (int i = 0; i < 2; i++) {
		vec3 d = truck_pos + vec3(3.3, 3.4, i == 0 ? -0.8 : 0.8) - p; float r2 = dot(d, d); vec3 l = d / sqrt(r2);
		vec3 c = (i == 0 ? vec3(1.0, 0.05, 0.03) * flash.x : vec3(0.06, 0.16, 1.0) * flash.y) * 30.0 / (r2 + 8.0) * (0.25 + 0.75 * max(dot(n, l), 0.0));
		dif += c; spc += c * ggx(n, v, l, r);
	}
	// the fire itself
	{ vec3 d = fire_glow.xyz - p; float r2 = dot(d, d); vec3 l = d / sqrt(r2);
	  vec3 c = vec3(1.0, 0.40, 0.12) * fire_glow.w * 14.0 / (r2 + 14.0) * max(dot(n, l) * 0.8 + 0.2, 0.0);
	  dif += c; spc += c * ggx(n, v, l, r); }
}
