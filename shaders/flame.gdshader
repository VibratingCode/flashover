shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable; // 8 x 4 looping frames baked in Blender
varying vec4 cu; varying float fade;
void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD - c; float dist = length(eye);
	vec3 f = normalize(vec3(eye.x, 0.0, eye.z) + 1e-4), r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	float s = mix(0.45, 1.0, cu.y) * (0.75 + 0.5 * cu.z) * smoothstep(0.0, 0.22, cu.x) * (1.0 - 0.35 * cu.x);
	bool seat = cu.w > 1.5;
	if (seat) s = mix(0.55, 1.1, cu.y) * (0.8 + 0.4 * cu.z) * smoothstep(0.0, 0.18, cu.x);
	vec2 sz = seat ? vec2(1.45, 2.2) : (cu.w > 0.5 ? vec2(1.7, 0.6) : vec2(0.80, 1.35));
	vec3 up = mix(vec3(0.0, 1.0, 0.0), normalize(cross(f, r)), 0.0);
	if (abs(eye.y) / dist > 0.8) up = normalize(cross(normalize(eye), r));
	vec3 w = c + (r * VERTEX.x * sz.x + up * (VERTEX.y + 0.28) * sz.y) * s;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	vec4 sm = smoke(CAMERA_POSITION_WORLD, c, 0.5, 4.0);
	fade = (1.0 - smoothstep(0.55, 1.0, cu.x)) * mix(sm.a, 1.0, 0.12) * smoothstep(0.25, 0.9, dist);
	if (cu.y <= 0.0) VERTEX = vec3(0.0);
}
vec4 frame(float f, vec2 uv) { f = mod(floor(f), 32.0); return texture(sheet, (vec2(mod(f, 8.0), floor(f / 8.0)) + clamp(uv, 0.004, 0.996)) / vec2(8.0, 4.0)); }
void fragment() {
	if (cu.w < 0.5 || cu.w > 1.5) { // simulated fire, played from the sheet
		bool seat = cu.w > 1.5;
		float t = TIME * (seat ? 22.0 : 27.0) + cu.z * 32.0; vec2 uv = vec2(fract(cu.z * 17.0) > 0.5 ? UV.x : 1.0 - UV.x, UV.y);
		vec4 n = texture(noise_tex, vec2(cu.z * 3.0 + UV.x * 0.3, UV.y * 0.3 + TIME * 0.45));
		uv.x += (n.r - 0.5) * 0.30 * (1.0 - UV.y);
		vec4 s = mix(frame(t, uv), frame(t + 1.0, uv), fract(t));
		float foot = 1.0 - smoothstep(0.58, 0.90, UV.y + (n.g - 0.5) * 0.35 + 0.25 * abs(UV.x - 0.5));
		float h = clamp(max(s.r, s.g) * 1.12, 0.0, 1.0); h = pow(h, 2.4) * (0.30 + 0.85 * s.g) * (0.55 + 0.9 * n.b);
		vec3 c = mix(vec3(0.40, 0.028, 0.003), vec3(0.95, 0.24, 0.02), smoothstep(0.03, 0.32, h));
		c = mix(c, vec3(1.0, 0.56, 0.13), smoothstep(0.34, 0.80, h)); c = mix(c, vec3(1.0, 0.86, 0.50), smoothstep(0.80, 1.20, h));
		float al = smoothstep(0.03, 0.42, h) * smoothstep(0.02, 0.4, s.a) * foot * fade;
		ALBEDO = c * al * 0.95; ALPHA = al * (seat ? 0.80 : 0.50);
	} else {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	vec2 q = vec2(UV.x * 0.42 + cu.z * 7.0, UV.y * 0.36 + TIME * 0.35 + cu.z * 3.0);
	vec4 a = texture(noise_tex, q), b = texture(noise_tex, q * 2.1 + 0.37);
	float n = a.r * 0.62 + b.g * 0.38;
	float body;
	body = 1.0 - length(vec2(p.x + (n - 0.5) * 0.5, (p.y - 0.5) * 2.0));
	float d = smoothstep(0.12, 0.75, body * 1.05 + (n - 0.5) * 1.5);
	float hot = clamp(d * 1.25 - p.y * 0.35 - cu.x * 0.3, 0.0, 1.0);
	vec3 c = mix(vec3(0.75, 0.09, 0.008), vec3(1.0, 0.36, 0.045), smoothstep(0.05, 0.5, hot));
	c = mix(c, vec3(1.0, 0.72, 0.30), smoothstep(0.5, 1.0, hot));
	ALBEDO = c * d * fade * 0.95;
	ALPHA = d * fade * 0.42;
	}
}
