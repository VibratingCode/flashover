shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D view : source_color, filter_linear;
uniform float peak = 20.0;
uniform float on = 1.0;
void fragment() {
	float v = texture(view, UV).r;
	vec3 c = vec3(v * 0.85);
	c = mix(c, vec3(1.0, 0.85, 0.1), smoothstep(0.70, 0.76, v));
	c = mix(c, vec3(1.0, 0.45, 0.02), smoothstep(0.80, 0.86, v));
	c = mix(c, vec3(1.0, 0.06, 0.02), smoothstep(0.90, 0.95, v));
	vec2 p = abs(UV - 0.5);
	float x = step(max(p.x * 1.33, p.y), 0.05) * step(0.028, max(p.x * 1.33, p.y)) * step(min(p.x * 1.33, p.y), 0.004);
	c = mix(c, vec3(0.2, 1.0, 0.4), x);
	float bar = step(0.95, UV.x) * step(0.1, UV.y) * step(UV.y, 0.9);
	float g = 1.0 - (UV.y - 0.1) / 0.8;
	c = mix(c, mix(vec3(g), vec3(1.0, 1.1 - g * 0.9, 0.05), step(0.7, g)), bar);
	ALBEDO = c * on * (0.93 + 0.07 * step(0.5, fract(UV.y * 90.0)));
}
