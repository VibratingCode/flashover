shader_type particles;
uniform sampler2D plume_tex : filter_nearest;
uniform int count = 0;
uniform vec2 wind = vec2(0.4, 0.15);
const vec3 SIM_O = vec3(-9.0, 0.0, -7.0);
float r(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }
void start() {
	uint s = NUMBER ^ RANDOM_SEED;
	int i = int(r(s) * float(max(count, 40)));
	vec4 e = i < min(count, 4096) ? texelFetch(plume_tex, ivec2(i % 64, i / 64), 0) : vec4(0.0);
	CUSTOM = vec4(0.0, min(e.w, 1.2), r(s), 0.0);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = e.w > 0.0 ? e.xyz + SIM_O : vec3(0.0, -60.0, 0.0);
	VELOCITY = vec3((r(s) - 0.5) * 0.4, 1.3 + 0.8 * r(s), (r(s) - 0.5) * 0.4);
}
void process() {
	CUSTOM.x += DELTA / LIFETIME;
	VELOCITY.xz += (wind * 2.2 - VELOCITY.xz) * DELTA * 0.35; VELOCITY.y *= 1.0 - 0.07 * DELTA;
	TRANSFORM[3].xyz += VELOCITY * DELTA;
}
