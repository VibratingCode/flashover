shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Edge definition: a fine dark line wherever one surface ends against another
// or two meet at a corner, found from the depth of what has been drawn. It
// gives every frame, sill, step and tool a drawn edge, so shapes read in the
// dark and at a glance. Smoke hides it exactly as it hides the thing itself.
#include "world.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float strength = 0.5;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 px = max(1.0, floor(VIEWPORT_SIZE.y / 900.0 + 0.5)) / VIEWPORT_SIZE;
	float d = texture(depth_tex, SCREEN_UV).r;
	float l = texture(depth_tex, SCREEN_UV - vec2(px.x, 0.0)).r, r = texture(depth_tex, SCREEN_UV + vec2(px.x, 0.0)).r;
	float u = texture(depth_tex, SCREEN_UV - vec2(0.0, px.y)).r, b = texture(depth_tex, SCREEN_UV + vec2(0.0, px.y)).r;
	// Depth as stored runs straight across any flat surface, so on a wall or a
	// floor this is nothing at all, whatever angle it is seen from.
	float bend = (abs(l + r - 2.0 * d) + abs(u + b - 2.0 * d)) / max(max(d, max(l, r)), 1e-7);
	float pix = 2.0 * px.y / PROJECTION_MATRIX[1][1];          // the angle one step covers
	float e = smoothstep(pix * 1.1, pix * 4.0, bend);
	if (e < 0.02) discard;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(d, max(l, r)), 1.0);
	vec3 vp = v.xyz / v.w;
	float dist = length(vp);
	e *= 1.0 - smoothstep(16.0, 34.0, dist);
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz;
	float clear = smoke(CAMERA_POSITION_WORLD, wp, 0.5, 6.0).a;
	ALBEDO = vec3(0.0);
	ALPHA = e * strength * clear * clear;
}
