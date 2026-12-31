shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "world.gdshaderinc"
varying vec3 k;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	vec4 sm = smoke(CAMERA_POSITION_WORLD, c, 0.5, 5.0);
	k = COLOR.rgb * mix(sm.a, 1.0, 0.08);
	vec3 w = c + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y + INV_VIEW_MATRIX[2].xyz * 0.25) * s;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	float d = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = k * d * d * (0.8 + 0.2 * sin(TIME * 13.0)); ALPHA = 1.0;
}
