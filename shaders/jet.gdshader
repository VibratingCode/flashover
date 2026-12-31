shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
// Solid water leaving the tip, breaking into ropes and then drops. The mesh is a unit tube, laid along -Z here.
uniform float flow = 0.0; uniform float foam = 0.0; uniform float fog = 0.0; uniform float half_a = 0.01; uniform float speed = 25.0;
varying float z; varying vec3 lit; varying vec3 nw; varying vec3 pw;
void vertex() {
	z = 0.5 - VERTEX.y; vec2 ring = VERTEX.xz; float len = mix(3.4, 1.0, fog);
	float rad = mix(0.013 + 0.040 * z * z, 0.03 + tan(half_a) * z, fog) * (1.0 + 0.12 * sin(z * 34.0 - TIME * 60.0));
	VERTEX = vec3(ring * rad, -z * len) * step(0.03, flow);
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; pw.y -= 4.9 / max(speed * speed, 4.0) * z * z * len * len; nw = normalize((MODEL_MATRIX * vec4(ring, 0.0, 0.0)).xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(pw, 1.0)).xyz;
	vec3 u = (pw - sim_o) / SIM_S; vec4 l = in_box(u) ? textureLod(light_tex, u, 0.0) : vec4(sky_light * 2.0 + vec3(0.8, 0.9, 1.0) * flash.z * 0.25, fire_glow.w * 0.02);
	lit = l.rgb * 1.2 + vec3(1.0, 0.45, 0.15) * l.a * 1.3 + vec3(0.9, 0.95, 1.0) * min(cone(pw), 2.0) * 0.32 + 0.03;
}
void fragment() {
	float a = UV.x * 2.0, sp = TIME * mix(5.5, 4.0, fog);
	float n = texture(noise_tex, vec2(a, z * 0.55 - sp)).r * 0.6 + texture(noise_tex, vec2(a * 2.0 + 0.3, z * 1.6 - sp * 1.7)).g * 0.4;
	vec3 v = normalize(CAMERA_POSITION_WORLD - pw); float rim = pow(1.0 - abs(dot(v, nw)), 2.0);
	float solid = mix(0.62, 0.20, fog) * (1.0 - smoothstep(0.35, 1.0, z));
	float al = clamp(solid + smoothstep(0.42 + 0.25 * z, 0.75, n) * mix(0.75, 0.42, fog), 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, z)) * smoothstep(0.0, 0.04, z) * flow;
	al *= mix(1.0, 0.45 * smoothstep(0.05, 0.6, abs(dot(v, nw))), fog); // the wide cone is a veil, with no outline
	ALBEDO = tonemap(lit * (0.75 + 1.5 * smoothstep(0.5, 0.8, n) + rim * 1.2 + foam * 1.1)); ALPHA = min(al * (1.0 + foam * 0.5), 1.0);
}
