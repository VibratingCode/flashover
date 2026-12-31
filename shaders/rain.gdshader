shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 box = vec4(-7.4, -5.4, 7.4, 5.4); uniform float roof_y = 6.0;
global uniform vec4 flash; global uniform vec3 sky_light; global uniform vec4 fire_glow;
varying float vis;
void vertex() {
	vec3 S = vec3(16.0, 8.0, 16.0);
	vec3 r = INSTANCE_CUSTOM.xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 vel = vec3(0.7, -8.5 - r.x * 2.0, 0.3);
	vec3 p = mod(r * S + vel * TIME - cam, S) - S * 0.5 + cam;
	vec3 dir = normalize(vel);
	vec3 side = normalize(cross(dir, cam - p));
	vec3 w = p + dir * VERTEX.y * 0.42 + side * VERTEX.x * 0.0045;
	vis = 1.0;
	if (p.x > box.x && p.x < box.z && p.z > box.y && p.z < box.w && p.y < roof_y) vis = 0.0;
	if (p.y < 0.0) vis = 0.0;
	vis *= smoothstep(8.0, 5.0, length(p.xz - cam.xz)) * smoothstep(0.4, 1.2, length(p - cam));
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(vis > 0.0 ? w : vec3(0.0, -999.0, 0.0), 1.0));
}
void fragment() {
	ALBEDO = (sky_light * 1.5 + vec3(0.10, 0.11, 0.12) * flash.z + vec3(0.25, 0.02, 0.01) * flash.x + vec3(0.02, 0.05, 0.3) * flash.y + vec3(0.2, 0.08, 0.02) * fire_glow.w * 0.3) * vis;
}
