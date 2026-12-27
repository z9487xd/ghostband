shader_type canvas_item;

uniform float tilt_amount : hint_range(-0.3, 0.3) = 0.08;
uniform float smear_amount : hint_range(0.0, 0.08) = 0.015;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	// Subtle 2.5D perspective keystone / Dutch tilt
	float center_y = uv.y - 0.5;
	uv.x = (uv.x - 0.5) * (1.0 + center_y * tilt_amount) + 0.5;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 base = texture(TEXTURE, uv);
		vec4 smear_r = texture(TEXTURE, clamp(uv + vec2(smear_amount, 0.0), vec2(0.0), vec2(1.0)));
		vec4 smear_b = texture(TEXTURE, clamp(uv - vec2(smear_amount, 0.0), vec2(0.0), vec2(1.0)));
		vec3 col = vec3(
			mix(base.r, smear_r.r, 0.35),
			base.g,
			mix(base.b, smear_b.b, 0.35)
		);
		col = mix(col, vec3(1.0, 0.965, 0.84), flash_amount);
		COLOR = vec4(col, base.a);
	}
}
