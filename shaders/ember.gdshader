shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying vec4 cu;
void vertex() {
	cu = INSTANCE_CUSTOM;
	float s = (0.006 + 0.012 * cu.z) * step(0.001, cu.y);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= s;
}
void fragment() {
	float d = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	float tw = 0.6 + 0.4 * sin(TIME * 20.0 + cu.z * 60.0);
	ALBEDO = vec3(1.0, 0.45, 0.10) * d * 3.0 * tw * (1.0 - cu.x); ALPHA = 1.0;
}
