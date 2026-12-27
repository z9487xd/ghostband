shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(0.957, 0.635, 0.380, 0.72);
uniform int mode : hint_range(0, 2) = 0; // 0=noise_border, 1=df_sector, 2=shrink_hatch
uniform float pulse_speed : hint_range(0.0, 8.0) = 3.2;

void fragment() {
	vec2 uv = UV;
	float a = 0.0;
	if (mode == 0) {
		float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
		float border = step(edge, 0.07);
		float pulse = 0.75 + 0.25 * sin(TIME * pulse_speed);
		a = (border * 0.92 + (1.0 - border) * 0.14) * pulse;
	} else if (mode == 1) {
		vec2 p = (uv - vec2(0.5)) * 2.0;
		float r = length(p);
		float ang = abs(atan(p.x, -p.y));
		float in_wedge = step(ang, 0.392699) * step(r, 0.98) * step(0.06, r);
		float sweep = 0.6 + 0.4 * sin(r * 16.0 - TIME * pulse_speed * 2.0);
		a = in_wedge * sweep * 0.45;
	} else {
		float diag = fract((uv.x + uv.y) * 6.0);
		float stripe = step(diag, 0.38);
		a = mix(0.18, 0.62, stripe);
	}
	COLOR = vec4(tint_color.rgb, clamp(a * tint_color.a, 0.0, 0.9));
}
