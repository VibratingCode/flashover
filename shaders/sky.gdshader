shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
#include "world.gdshaderinc"
uniform vec3 zenith = vec3(0.012, 0.018, 0.04);
uniform vec3 horizon = vec3(0.09, 0.075, 0.085);
uniform float stars = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec3 d = normalize(wp - CAMERA_POSITION_WORLD);
	float e = max(d.y, 0.0);
	vec3 c = mix(horizon, zenith, pow(e, 0.42));
	vec2 p = d.xz / (e + 0.25);
	vec4 n = texture(noise_tex, p * 0.16 + TIME * 0.0012), n2 = texture(noise_tex, p * 0.4 + 0.3 - TIME * 0.002);
	float cl = smoothstep(0.45, 0.8, n.a * 0.65 + n2.r * 0.45) * smoothstep(0.02, 0.25, e);
	vec2 g = p * 60.0; vec2 i = floor(g); float s = h(i);
	c += vec3(0.8, 0.85, 1.0) * step(0.985, s) * smoothstep(0.12, 0.0, length(fract(g) - 0.5)) * (s - 0.98) * 45.0 * stars * (1.0 - cl) * smoothstep(0.05, 0.3, e);
	float m = dot(d, moon_dir);
	c += vec3(0.9, 0.93, 1.0) * (smoothstep(0.9993, 0.9996, m) * 1.4 + pow(max(m, 0.0), 300.0) * 0.25) * stars * (1.0 - cl * 0.8);
	c = mix(c, horizon * 0.75 + zenith + vec3(0.5, 0.55, 0.7) * pow(max(m, 0.0), 8.0) * 0.06, cl * 0.75);
	c += vec3(1.0, 0.35, 0.1) * fire_glow.w * 0.012 * pow(max(dot(d, normalize(fire_glow.xyz + vec3(0.0, 6.0, 0.0) - CAMERA_POSITION_WORLD)), 0.0), 5.0);
	vec4 sm = smoke(CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD + d * 60.0, ign(FRAGCOORD.xy), smoke_steps);
	ALBEDO = (CAMERA_VISIBLE_LAYERS & uint(1 << 19)) != uint(0) ? vec3(0.08) : tonemap(c * sm.a + sm.rgb);
}
