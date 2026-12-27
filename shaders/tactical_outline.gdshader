shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.055, 0.068, 0.062, 1.0);
uniform float outline_width : hint_range(0.002, 0.06) = 0.014;

void vertex() {
	vec3 clip_pos = (PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist_scale = clamp(length(clip_pos) * 0.12, 0.6, 2.2);
	VERTEX += normalize(NORMAL) * outline_width * dist_scale;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
