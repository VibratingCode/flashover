shader_type particles;
// Steam that bursts off hot surfaces where the stream lands.
uniform vec4 src[8];            // xyz place, w how hard it is boiling
uniform sampler3D face_tex : filter_nearest, repeat_disable;
global uniform vec3 sim_o;
global uniform vec3 sim_s;
float r(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }
void start() {
	uint s = NUMBER ^ RANDOM_SEED;
	vec4 e = src[int(r(s) * 7.99)];
	vec3 j = vec3(r(s), r(s), r(s)) - 0.5;
	CUSTOM = vec4(0.0, e.w > 0.08 ? e.w : 0.0, r(s), r(s));
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = CUSTOM.y > 0.0 ? e.xyz + j * vec3(0.5, 0.3, 0.5) : vec3(0.0, -50.0, 0.0);
	VELOCITY = vec3(j.x * 1.6, 0.8 + 1.0 * r(s), j.z * 1.6);
}
void process() {
	CUSTOM.x += DELTA / LIFETIME;
	VELOCITY *= 1.0 - 0.9 * DELTA;
	vec3 np = TRANSFORM[3].xyz + VELOCITY * DELTA;
	ivec3 a = ivec3(floor((TRANSFORM[3].xyz - sim_o) / vec3(0.5, 0.25, 0.5))), b = ivec3(floor((np + vec3(0.0, 0.15, 0.0) - sim_o) / vec3(0.5, 0.25, 0.5)));
	if (b.y > a.y && all(greaterThanEqual(b, ivec3(0))) && all(lessThan(b, ivec3(sim_s / vec3(0.5, 0.25, 0.5) + 0.5))) && texelFetch(face_tex, b, 0).g < 0.3) { VELOCITY.y = 0.0; np.y = TRANSFORM[3].y; }
	TRANSFORM[3].xyz = np;
}
