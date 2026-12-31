shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
// A master stream: a rope of water thrown thirty metres, solid at the gun,
// tearing into ropes and then rain by the time it lands. The mesh is a ribbon
// built along the path the water actually takes; UV.y is metres from the tip.
uniform float flow = 0.0; uniform float len = 20.0; uniform float foam = 0.0;
varying vec3 lit; varying vec3 pw;
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 u = (pw - sim_o) / SIM_S;
	vec4 l = in_box(u) ? textureLod(light_tex, u, 0.0) : vec4(sky_light * 2.0 + vec3(0.8, 0.9, 1.0) * flash.z * 0.3, fire_glow.w * 0.03);
	lit = l.rgb * 1.2 + vec3(1.0, 0.45, 0.15) * l.a * 1.3 + vec3(0.9, 0.95, 1.0) * min(cone(pw), 2.0) * 0.32 + 0.05;
}
void fragment() {
	float d = UV.y, along = d / max(len, 1.0), across = abs(UV.x * 2.0 - 1.0);
	float sp = TIME * 9.0;
	float n = texture(noise_tex, vec2(UV.x * 0.9, d * 0.16 - sp)).r * 0.6 + texture(noise_tex, vec2(UV.x * 1.7 + 0.3, d * 0.42 - sp * 1.6)).g * 0.4;
	float core = 1.0 - smoothstep(0.25, 0.95, across);
	float solid = core * (1.0 - smoothstep(0.1, 0.75, along)) * 0.8;
	float ropes = smoothstep(0.36 + 0.3 * along, 0.72, n) * (1.0 - smoothstep(0.55, 1.0, across)) * mix(0.9, 0.5, along);
	float al = clamp(solid + ropes, 0.0, 1.0) * smoothstep(0.0, 0.3, d) * (1.0 - smoothstep(0.88, 1.0, along)) * flow;
	vec3 body = mix(vec3(0.75, 0.82, 0.88), vec3(1.0), foam * 0.8);
	ALBEDO = tonemap(lit * body * (0.8 + 1.4 * smoothstep(0.5, 0.8, n) + foam * 0.6)); ALPHA = al * mix(1.0, 1.15, foam);
}
