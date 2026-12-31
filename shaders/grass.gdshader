shader_type spatial;
render_mode unshaded, cull_disabled;
#include "world.gdshaderinc"
varying vec3 lit;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += UV.y * 0.02 * sin(TIME * 1.8 + wp.x * 1.3 + wp.z * 0.7);
	float v = fract(sin(dot(floor(wp.xz * 3.0), vec2(12.9, 78.2))) * 43758.5);
	vec3 base = mix(vec3(0.012, 0.02, 0.006), mix(vec3(0.05, 0.10, 0.025), vec3(0.11, 0.12, 0.04), v), UV.y);
	vec3 d = vec3(0.0), s = vec3(0.0);
	outside(wp, vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 1.0, d, s);
	vec3 u = (wp + vec3(0.0, 0.2, 0.0) - sim_o) / SIM_S;
	if (in_box(u)) d += vec3(1.0, 0.4, 0.115) * textureLod(light_tex, u, 0.0).a * 1.5;
	d += cone(wp) * 0.6;
	lit = tonemap(base * d * 1.6);
}
void fragment() { ALBEDO = (CAMERA_VISIBLE_LAYERS & uint(1 << 19)) != uint(0) ? vec3(0.2) : lit; }
