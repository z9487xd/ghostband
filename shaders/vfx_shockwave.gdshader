shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 ring_color : source_color = vec4(0.86, 0.42, 0.20, 0.85);
uniform float radius_t : hint_range(0.0, 1.0) = 0.5;
uniform float thickness : hint_range(0.02, 0.45) = 0.14;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float outer = smoothstep(radius_t + 0.02, radius_t - 0.02, r);
	float inner = smoothstep(radius_t - thickness - 0.02, radius_t - thickness + 0.02, r);
	float ring = outer * inner;
	ALBEDO = ring_color.rgb;
	ALPHA = clamp(ring * fade * ring_color.a, 0.0, 1.0);
}
