shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.949, 0.718, 0.020, 1.0);
uniform float selected_amount : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float burn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float emp_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cloak_amount : hint_range(0.0, 1.0) = 0.0;
uniform float shield_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	float a = tex.a;

	// Crisp selection outline pulse
	if (selected_amount > 0.01 && a < 0.2) {
		vec2 px = TEXTURE_PIXEL_SIZE * 3.0;
		float nb = max(
			max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		if (nb > 0.5) {
			float pulse = 0.75 + 0.25 * sin(TIME * 7.0);
			col = outline_color.rgb * pulse;
			a = selected_amount * outline_color.a;
		}
	}

	// Hit flash
	col = mix(col, vec3(1.0, 0.965, 0.84), hit_flash);

	// Burn ember rim
	if (burn_amount > 0.01 && a > 0.2) {
		float flick = 0.65 + 0.35 * sin(TIME * 14.0 + UV.y * 12.0);
		col = mix(col, vec3(0.95, 0.38, 0.16), burn_amount * flick * 0.45);
	}

	// EMP horizontal scan-tear glitches
	if (emp_amount > 0.01 && a > 0.2) {
		float band = step(0.72, fract(UV.y * 18.0 + TIME * 8.0));
		col = mix(col, vec3(0.298, 0.788, 0.941), band * emp_amount * 0.7);
	}

	// Shield subtle cyan/gold hex overlay
	if (shield_amount > 0.01 && a > 0.2) {
		float grid = step(0.82, abs(sin(UV.x * 26.0))) + step(0.82, abs(sin(UV.y * 26.0)));
		col = mix(col, vec3(0.298, 0.788, 0.941), clamp(grid, 0.0, 1.0) * shield_amount * 0.35);
	}

	// Cloaked translucent louver stripes
	if (cloak_amount > 0.01) {
		float louver = step(0.4, fract(FRAGCOORD.y * 0.18 + TIME * 1.5));
		a *= mix(1.0, 0.3 + louver * 0.3, cloak_amount);
	}

	COLOR = vec4(col, a);
}
