shader_type particles;
// Fine spray torn off the stream, and thrown up where it lands.
uniform vec3 nozzle; uniform vec3 aim; uniform float fog = 0.0; uniform float flow = 0.0;
float r(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }
void start() {
	uint s = NUMBER ^ RANDOM_SEED;
	vec3 j = vec3(r(s), r(s), r(s)) - 0.5; vec3 d = normalize(aim); float q = r(s);
	CUSTOM = vec4(0.0, flow > 0.05 ? mix(0.10, 0.34, fog) * flow : 0.0, r(s), r(s));
	TRANSFORM = mat4(1.0); TRANSFORM[3].xyz = flow > 0.05 ? nozzle + d * mix(0.9 + q * 2.6, 0.5 + q * 1.4, fog) + j * mix(0.10, 0.7, fog) * (0.3 + q) : vec3(0.0, -50.0, 0.0);
	VELOCITY = d * mix(2.2, 3.2, fog) + j * 0.7;
}
void process() { CUSTOM.x += DELTA / LIFETIME; VELOCITY *= 1.0 - 2.0 * DELTA; VELOCITY.y -= 0.35 * DELTA; TRANSFORM[3].xyz += VELOCITY * DELTA; }
