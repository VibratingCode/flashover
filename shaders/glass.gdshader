shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never;
#include "world.gdshaderinc"
uniform vec3 inward = vec3(0.0, 0.0, -1.0);
uniform float crack = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float stain = texture(surf_tex, (wp + inward * 0.2 - sim_o) / SIM_S).a;
	vec4 l = texture(light_tex, (wp + inward * 0.5 - sim_o) / SIM_S);
	vec4 nz = texture(noise_tex, UV * 1.3 + wp.xz * 0.1);
	float line = smoothstep(0.06, 0.0, abs(nz.r - 0.5)) * smoothstep(0.45, 0.6, nz.g + crack * 0.4) * step(0.05, crack);
	float f = 0.05 + 0.9 * pow(1.0 - abs(dot(V, inward)), 4.0);
	float out_side = step(0.0, dot(V, -inward));
	vec3 refl = mix(l.rgb, sky_light * 3.0 + vec3(1.0, 0.05, 0.03) * flash.x * 0.4 + vec3(0.05, 0.15, 1.0) * flash.y * 0.4, out_side) * f;
	float a = clamp(0.06 + stain * 0.85 + line * 0.4, 0.0, 0.97);
	vec3 c = refl + (vec3(1.0, 0.38, 0.10) * l.a * 0.5 + l.rgb * 0.12) * stain * (0.6 + nz.a) + line * (l.rgb + sky_light * 2.0) * 0.6;
	c += vec3(0.4) * cone(wp) * (0.02 + line * 0.5);
	ALBEDO = tonemap(c); ALPHA = a;
	if ((CAMERA_VISIBLE_LAYERS & uint(1 << 19)) != uint(0)) { ALBEDO = vec3(0.25); ALPHA = 1.0; }
}
