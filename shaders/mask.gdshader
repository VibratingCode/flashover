shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
uniform float hurt = 0.0; uniform float heat = 0.0; uniform float fade = 0.0; uniform float mask = 0.0; uniform float beat = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p * vec2(0.86, 0.92));
	float rim = smoothstep(0.92, 1.18, r) * mask;
	float h = smoothstep(0.45, 1.25, r) * clamp(heat * 1.1 - 0.35, 0.0, 1.0) * (0.55 + 0.25 * beat);
	float b = smoothstep(0.25, 1.2, r) * hurt * (0.5 + 0.4 * beat);
	vec3 c = vec3(1.0, 0.25, 0.04) * h + vec3(0.35, 0.0, 0.0) * b;
	float a = clamp(max(max(rim * 0.9, h * 0.6), b * 0.8), 0.0, 1.0);
	ALBEDO = mix(c / max(a, 0.02) * (1.0 - rim), vec3(0.0), fade); ALPHA = mix(a, 1.0, fade);
}
