shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
uniform sampler2D puff : filter_linear_mipmap;
varying vec4 cu; varying vec3 lit; varying float al;
void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 c = MODEL_MATRIX[3].xyz;
	float a = cu.z * 6.28 + cu.x * (cu.z - 0.5) * 3.0; float s = mix(0.9, 4.6, sqrt(cu.x)) * (0.7 + 0.6 * cu.z);
	mat2 R = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xy = R * VERTEX.xy * s;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	al = cu.y > 0.0 ? 0.55 * min(cu.y * 1.6, 1.0) * smoothstep(0.0, 0.1, cu.x) * pow(1.0 - cu.x, 1.4) : 0.0;
	float d2 = dot(fire_glow.xyz - c, fire_glow.xyz - c);
	lit = sky_light * 1.5 + vec3(1.0, 0.36, 0.1) * fire_glow.w * 2.4 / (d2 + 12.0) + (vec3(1.0, 0.05, 0.03) * flash.x + vec3(0.05, 0.15, 1.0) * flash.y) * 0.05 + vec3(0.8, 0.9, 1.0) * flash.z * 0.03;
	if (al <= 0.0) VERTEX = vec3(0.0);
}
void fragment() {
	vec4 p = texture(puff, UV);
	float a = p.a * al;
	ALBEDO = tonemap(lit * (0.12 + 0.5 * p.r)) * a; ALPHA = a;
}
