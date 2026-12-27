shader_type canvas_item;

uniform vec4 bg_color : source_color = vec4(0.075, 0.098, 0.133, 1.0);
uniform vec4 dot_color : source_color = vec4(0.141, 0.188, 0.259, 0.55);
uniform float dot_scale : hint_range(10.0, 120.0) = 42.0;
uniform float dot_radius : hint_range(0.05, 0.48) = 0.22;
uniform float scroll_speed : hint_range(0.0, 2.0) = 0.18;

void fragment() {
	// 45-degree rotated Ben-Day halftone grid
	vec2 uv = UV + vec2(TIME * scroll_speed * 0.08, TIME * scroll_speed * 0.04);
	float c = 0.70710678;
	vec2 rot = vec2(uv.x * c - uv.y * c, uv.x * c + uv.y * c);
	vec2 cell = fract(rot * dot_scale) - vec2(0.5);
	float d = length(cell);
	float dot_mask = 1.0 - smoothstep(dot_radius - 0.04, dot_radius + 0.04, d);
	vec3 col = mix(bg_color.rgb, dot_color.rgb, dot_mask * dot_color.a);
	COLOR = vec4(col, bg_color.a);
}
