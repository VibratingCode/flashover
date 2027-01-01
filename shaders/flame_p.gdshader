shader_type particles;
// Reads the list of burning cells straight from the simulation, so flames appear wherever the fire is.
uniform sampler2D list_tex : filter_nearest;
uniform sampler3D face_tex : filter_nearest, repeat_disable;
uniform sampler3D surf_tex : filter_linear, repeat_disable;
uniform int count = 0;
uniform int spread = 160;       // below this many burning cells some particles rest
uniform bool embers = false;
uniform bool seat = false;      // only the burning things themselves: a joined-up body of flame at the origin
global uniform vec3 sim_o;
global uniform vec3 sim_s;
float r(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }
void start() {
	uint s = NUMBER ^ RANDOM_SEED;
	vec4 e = vec4(0.0);
	for (int t = 0; t < (seat ? 8 : 2); t++) { // of a few cells, take the one feeding the fire most
		int i = int(r(s) * float(max(count, spread)));
		vec4 q = i < min(count, 4096) ? texelFetch(list_tex, ivec2(i % 64, i / 64), 0) : vec4(0.0);
		if (seat && q.w < 2.0) continue;
		if (abs(q.w) > abs(e.w)) e = q;
	}
	float k = e.w >= 2.0 ? e.w - 2.0 : abs(e.w);
	bool gas = e.w < 0.0;
	CUSTOM = vec4(0.0, k * (0.7 + 0.5 * r(s)), r(s), gas ? 1.0 : (seat ? 2.0 : 0.0));
	vec3 j = vec3(r(s), r(s), r(s)) - 0.5;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = k > 0.0 ? e.xyz + sim_o + j * vec3(0.5, 0.2, 0.5) - vec3(0.0, 0.06, 0.0) : vec3(0.0, -50.0, 0.0);
	VELOCITY = gas ? j * vec3(2.4, 0.6, 2.4) : vec3(j.x * 0.35, 0.7 + 0.9 * r(s), j.z * 0.35);
	if (seat) { VELOCITY = vec3(j.x * 0.12, 0.25 + 0.35 * r(s), j.z * 0.12); TRANSFORM[3].y -= 0.05; }
	if (embers) VELOCITY = vec3(j.x * 1.2, 0.8 + 1.8 * r(s), j.z * 1.2);
}
void process() {
	CUSTOM.x += DELTA / LIFETIME;
	vec3 p = TRANSFORM[3].xyz;
	if (!embers) CUSTOM.x += DELTA * 1.6 * clamp(texture(surf_tex, (p - sim_o) / sim_s).b * 2.0, 0.0, 1.0); // water beats it down
	if (embers) {
		float t = TIME * 2.3 + CUSTOM.z * 40.0;
		VELOCITY += vec3(sin(t + p.y * 3.0), 0.25, cos(t * 1.3 + p.x * 2.0)) * DELTA * 1.6;
	}
	ivec3 c = ivec3(floor((p + vec3(0.0, 0.22, 0.0) - sim_o) / vec3(0.5, 0.25, 0.5)));
	if (all(greaterThanEqual(c, ivec3(0))) && all(lessThan(c, ivec3(sim_s / vec3(0.5, 0.25, 0.5) + 0.5) - ivec3(0, 1, 0)))) {
		float up = texelFetch(face_tex, c + ivec3(0, 1, 0), 0).g;
		int own = int(floor(p.y / 0.25));
		if (c.y > own) up = min(up, texelFetch(face_tex, c, 0).g); // already close enough to touch it
		if (up < 0.3 && VELOCITY.y > 0.0) { // flames roll out under the ceiling
			vec2 d = normalize(vec2(cos(CUSTOM.z * 40.0), sin(CUSTOM.z * 40.0)));
			VELOCITY = vec3(d.x, 0.0, d.y) * 1.3; CUSTOM.w = 1.0;
		}
	}
	TRANSFORM[3].xyz += VELOCITY * DELTA;
}
