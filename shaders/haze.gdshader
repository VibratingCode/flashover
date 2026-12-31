shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
varying float k;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz); k = COLOR.r;
	vec3 w = c + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y * 1.4) * s;
	VERTEX = k > 0.01 ? (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz : vec3(0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float m = smoothstep(1.0, 0.2, length(p)) * k;
	vec2 n = vec2(texture(noise_tex, UV * vec2(0.5, 0.35) + vec2(0.0, TIME * 0.42)).r, texture(noise_tex, UV * vec2(0.4, 0.3) + vec2(0.4, TIME * 0.35)).g) - 0.5;
	ALBEDO = texture(screen, SCREEN_UV + n * m * 0.022).rgb; ALPHA = smoothstep(0.0, 0.15, m);
}
