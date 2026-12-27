shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 hatch_color : source_color = vec4(0.431, 0.137, 0.137, 0.55);
uniform vec4 bg_color : source_color = vec4(0.24, 0.07, 0.07, 0.22);
uniform float stripe_density : hint_range(1.0, 32.0) = 6.0;
uniform float stripe_width : hint_range(0.05, 0.9) = 0.36;
uniform float border_width : hint_range(0.01, 0.2) = 0.04;

void fragment() {
	vec2 uv = UV;
	float diag = fract((uv.x + uv.y) * stripe_density);
	float stripe = step(diag, stripe_width);

	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float border = step(edge, border_width);

	vec4 c = mix(bg_color, hatch_color, max(stripe, border));
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
