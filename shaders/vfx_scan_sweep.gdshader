shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 sweep_color : source_color = vec4(0.345, 0.65, 0.72, 0.70);
uniform float sweep_angle : hint_range(0.0, 6.28318) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float diff = mod(ang - sweep_angle + 6.28318, 6.28318);
	float arc = smoothstep(1.3, 0.0, diff) * smoothstep(0.98, 0.90, r) * smoothstep(0.05, 0.12, r);
	float ring = smoothstep(0.97, 0.94, r) * smoothstep(0.88, 0.91, r) * 0.4;
	ALBEDO = sweep_color.rgb;
	ALPHA = clamp((arc + ring) * fade * sweep_color.a, 0.0, 0.9);
}
