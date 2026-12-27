shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 arc_color : source_color = vec4(0.45, 0.82, 0.90, 0.95);
uniform float flicker_speed : hint_range(1.0, 40.0) = 24.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float jitter = 0.5 + 0.5 * sin(UV.x * 28.0 + TIME * flicker_speed);
	float across = abs(UV.y - 0.5) * 2.0;
	float bolt = smoothstep(0.95, 0.1, across);
	vec3 col = mix(arc_color.rgb, vec3(0.92, 0.98, 1.0), jitter * 0.45 * bolt);
	ALBEDO = col;
	ALPHA = clamp(bolt * (0.65 + 0.35 * jitter) * fade * arc_color.a, 0.0, 1.0);
}
