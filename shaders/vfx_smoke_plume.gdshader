shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 smoke_color : source_color = vec4(0.52, 0.54, 0.50, 0.58);
uniform float density : hint_range(0.0, 1.0) = 0.85;
uniform float drift_speed : hint_range(0.0, 3.0) = 0.65;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float dist = length(p);
	float swirl = 0.5 + 0.5 * sin(p.x * 5.0 + TIME * drift_speed) * cos(p.y * 5.0 - TIME * drift_speed * 0.7);
	float body = smoothstep(1.0, 0.18, dist + (swirl - 0.5) * 0.22);
	ALBEDO = smoke_color.rgb * (0.85 + 0.15 * swirl);
	ALPHA = clamp(body * density * smoke_color.a, 0.0, 0.82);
}
