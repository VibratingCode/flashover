shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
uniform sampler2D puff : filter_linear_mipmap;
varying vec4 tint; varying float ag; varying float sd; varying vec2 upv;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM; vec3 c = MODEL_MATRIX[3].xyz;
	ag = cu.x; sd = cu.z;
	float age = cu.x, dist = length(c - CAMERA_POSITION_WORLD);
	vec3 u = (c - sim_o) / SIM_S;
	vec4 l = in_box(u) ? textureLod(light_tex, u, 0.0) : vec4(sky_light * 2.0, 0.0);
	vec3 lit = l.rgb * 1.1 + vec3(1.0, 0.50, 0.22) * l.a * 0.9 + vec3(0.9, 0.95, 1.0) * min(cone(c), 2.0) * 0.35 + 0.03;
	float al = 0.30 * cu.y * smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.25, 1.0, age)) * smoothstep(0.35, 1.1, dist);
	tint = vec4(tonemap(lit * 1.3), al);
	float a = cu.z * 6.28 + age * (cu.w - 0.5) * 2.0; mat2 R = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	upv = vec2(sin(a), cos(a)); vec2 q = R * VERTEX.xy * mix(0.35, 1.45, sqrt(age)) * (0.75 + 0.5 * cu.w);
	vec3 w = c + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = al > 0.003 ? (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz : vec3(0.0);
}
void fragment() {
	float t = ag * 30.0, f = floor(t); // plays once: burst, roll, thin out
	vec4 p = mix(texture(puff, (vec2(mod(f, 8.0), floor(f / 8.0)) + UV) / vec2(8.0, 4.0)), texture(puff, (vec2(mod(f + 1.0, 8.0), floor((f + 1.0) / 8.0)) + UV) / vec2(8.0, 4.0)), fract(t));
	vec2 e = UV * 2.0 - 1.0; // tear the edges, and light the top more than the underside
	float n = texture(noise_tex, UV * 0.32 + vec2(sd * 7.0, sd * 3.0 + ag * 0.12)).r * 0.6 + texture(noise_tex, UV * 0.85 + vec2(sd * 5.0, -ag * 0.2)).g * 0.4;
	float d = p.a / mix(1.0, 0.5, ag);
	float a = smoothstep(0.05, 0.95, d * (0.25 + 1.5 * n) - 0.30 * dot(e, e)) * tint.a;
	float top = dot(vec2(e.x, -e.y), upv);
	ALBEDO = tint.rgb * a * clamp(0.72 + 0.30 * top + 0.9 * (n - 0.5), 0.25, 1.25); ALPHA = a;
}
