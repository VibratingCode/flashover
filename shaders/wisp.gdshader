shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
uniform sampler2D puff : filter_linear_mipmap;
// Loose curls of smoke that wrap around the viewer; they only show where the simulation says there is smoke.
varying vec4 tint; varying float sd;
void vertex() {
	sd = INSTANCE_CUSTOM.x;
	vec3 cell = vec3(3.2, 2.4, 3.2);
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 drift = vec3(TIME * 0.12, sin(TIME * 0.3 + sd * 20.0) * 0.1, TIME * 0.05);
	vec3 c = CAMERA_POSITION_WORLD + (fract(seed + (drift - CAMERA_POSITION_WORLD) / cell) - 0.5) * cell;
	vec3 u = (c - sim_o) / SIM_S;
	vec4 v = in_box(u) ? textureLod(vol_tex, u, 0.0) : vec4(0.0);
	float dist = length(c - CAMERA_POSITION_WORLD);
	float dens = clamp(v.a * 0.22, 0.0, 0.34) * smoothstep(0.35, 0.9, dist) * smoothstep(1.75, 1.1, dist);
	vec3 l = v.rgb / max(v.a, 0.05) + vec3(0.17, 0.18, 0.2) * cone(c);
	tint = vec4(tonemap(l * 1.25), dens);
	float a = sd * 6.28 + TIME * (seed.y - 0.5) * 0.3; mat2 R = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec2 q = R * VERTEX.xy * (0.7 + 0.7 * seed.z);
	vec3 w = c + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = dens > 0.004 ? (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz : vec3(0.0);
}
void fragment() {
	vec4 p = texture(puff, UV);
	float a = p.a * tint.a;
	ALBEDO = tint.rgb * a * (0.55 + 0.9 * p.r); ALPHA = a;
}
