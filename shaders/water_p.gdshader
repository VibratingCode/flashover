shader_type particles;
uniform vec3 nozzle; uniform vec3 aim; uniform float fog = 0.0; uniform float half_a = 0.01; uniform float speed = 25.0; uniform float drag = 0.02; uniform float flow = 0.0; uniform vec3 carry;
uniform sampler3D face_tex : filter_nearest, repeat_disable;
uniform sampler3D mat_tex : filter_nearest, repeat_disable;
global uniform vec3 sim_o; global uniform vec3 sim_s; const vec3 HS = vec3(0.5, 0.25, 0.5);
float r(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }
bool ok(ivec3 c) { return all(greaterThanEqual(c, ivec3(0))) && all(lessThan(c, ivec3(sim_s / HS + 0.5))); }
void start() {
	uint s = NUMBER ^ RANDOM_SEED;
	vec3 z = normalize(aim), x = normalize(cross(z, vec3(0.03, 1.0, 0.02))), y = cross(x, z);
	float a = r(s) * 6.2831, q = tan(half_a) * mix(sqrt(r(s)), 0.25 + 0.75 * sqrt(r(s)), fog);
	vec3 d = normalize(z + (x * cos(a) + y * sin(a)) * q);
	float sp = speed * (0.88 + 0.2 * r(s));
	VELOCITY = d * sp + carry;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = flow > 0.05 ? nozzle + d * sp * r(s) * 0.016 : vec3(0.0, -80.0, 0.0);
	CUSTOM = vec4(0.0, flow > 0.05 ? 1.0 : 0.0, r(s), 0.0);
}
void process() {
	CUSTOM.x += DELTA / LIFETIME;
	if (CUSTOM.y > 0.0) {
		vec3 p = TRANSFORM[3].xyz;
		VELOCITY.y -= 9.8 * DELTA; VELOCITY /= 1.0 + drag * length(VELOCITY) * DELTA;
		vec3 np = p + VELOCITY * DELTA;
		bool hit = np.y < 0.03; vec3 nr = vec3(0.0, 1.0, 0.0);
		ivec3 a = ivec3(floor((p - sim_o) / HS)), b = ivec3(floor((np - sim_o) / HS));
		if (!hit && a != b && ok(a) && ok(b)) {
			if (b.x != a.x && texelFetch(face_tex, ivec3(max(a.x, b.x), a.y, a.z), 0).r < 0.3) { hit = true; nr = vec3(-sign(VELOCITY.x), 0.0, 0.0); }
			else if (b.z != a.z && texelFetch(face_tex, ivec3(b.x, a.y, max(a.z, b.z)), 0).b < 0.3) { hit = true; nr = vec3(0.0, 0.0, -sign(VELOCITY.z)); }
			else if (b.y != a.y && texelFetch(face_tex, ivec3(b.x, max(a.y, b.y), b.z), 0).g < 0.3) { hit = true; nr = vec3(0.0, -sign(VELOCITY.y), 0.0); }
			else if (CUSTOM.w < 0.5 && texelFetch(mat_tex, b, 0).a > 0.9) { hit = true; nr = vec3(0.0, 1.0, 0.0); }
		}
		if (hit) {
			if (CUSTOM.w > 0.5) { CUSTOM.y = 0.0; }
			else {
				uint s = NUMBER ^ 77u; vec3 j = vec3(r(s), r(s), r(s)) - 0.5;
				VELOCITY = reflect(VELOCITY, nr) * 0.10 + (j * 3.0 + nr * 1.2); CUSTOM.w = 1.0; CUSTOM.x = max(CUSTOM.x, 0.72);
			}
		} else TRANSFORM[3].xyz = np;
		vec3 y = normalize(VELOCITY + vec3(0.0, 1e-4, 0.0)), x = normalize(cross(y, abs(y.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))); // streaks lie along their flight
		TRANSFORM[0].xyz = x; TRANSFORM[1].xyz = y; TRANSFORM[2].xyz = cross(x, y);
	}
}
