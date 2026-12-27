shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 beam_color : source_color = vec4(0.95, 0.76, 0.36, 0.92);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.86, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	float mask_along = step(along, progress);
	float core = smoothstep(0.55, 0.0, across);
	vec3 col = mix(beam_color.rgb, core_color.rgb, core * 0.85);
	float a = (smoothstep(1.0, 0.15, across) * 0.95 + core * 0.2) * mask_along * fade * beam_color.a;
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
