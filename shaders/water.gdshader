shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
uniform float fog = 0.0;
varying float al; varying vec3 lit;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM; vec3 c = MODEL_MATRIX[3].xyz;
	vec3 u = (c - sim_o) / SIM_S;
	vec4 l = in_box(u) ? textureLod(light_tex, u, 0.0) : vec4(sky_light * 2.0 + vec3(0.8, 0.9, 1.0) * flash.z * 0.25, fire_glow.w * 0.02);
	lit = l.rgb * 1.3 + vec3(1.0, 0.42, 0.13) * l.a * 1.2 + vec3(0.9, 0.95, 1.0) * min(cone(c), 2.5) * 0.30 + 0.02;
	float age = cu.x; float spl = cu.w;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - c);
	vec3 up = spl > 0.5 ? vec3(0.0, 1.0, 0.0) : normalize(MODEL_MATRIX[1].xyz);
	vec3 r = normalize(cross(up, eye) + 1e-4);
	float w = spl > 0.5 ? 0.022 : mix(0.024 + age * 0.05, 0.030 + age * 0.05, fog);
	float len = spl > 0.5 ? 0.03 : mix(0.55, 0.16, fog);
	vec3 p = c + r * VERTEX.x * w + up * VERTEX.y * len;
	VERTEX = cu.y > 0.0 ? (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz : vec3(0.0);
	al = (spl > 0.5 ? 0.5 : mix(0.42, 0.26, fog)) * (1.0 - smoothstep(0.7, 1.0, age)) * (spl > 0.5 ? smoothstep(0.5, 1.6, length(CAMERA_POSITION_WORLD - c)) : 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = (1.0 - p.x * p.x) * (1.0 - p.y * p.y);
	float core = a * a; ALBEDO = tonemap(lit * (1.3 + 1.6 * core)); ALPHA = a * al * (0.7 + 0.6 * core);
}
