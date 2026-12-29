shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration : hint_range(0.0, 0.04) = 0.0;
uniform float zoom_blur : hint_range(0.0, 0.03) = 0.0;
uniform float invert_mix : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.32;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float dist = length(dir);
	vec2 offset = dir * aberration * (0.4 + dist * 1.6);

	// Chromatic RGB split + lightweight 3-tap radial zoom punch
	float r = texture(screen_tex, uv + offset).r;
	float g = texture(screen_tex, uv).g;
	float b = texture(screen_tex, uv - offset).b;
	vec3 col = vec3(r, g, b);

	if (zoom_blur > 0.0005) {
		vec3 z1 = texture(screen_tex, uv - dir * zoom_blur).rgb;
		vec3 z2 = texture(screen_tex, uv - dir * zoom_blur * 2.0).rgb;
		col = col * 0.56 + z1 * 0.28 + z2 * 0.16;
	}

	// Optional high-contrast inverted impact frame solarization
	if (invert_mix > 0.01) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 mono = (lum > 0.42) ? vec3(0.03, 0.04, 0.06) : vec3(0.99, 0.97, 0.91);
		col = mix(col, mono, invert_mix);
	}

	// Fighting-game dramatic vignette
	float vig = 1.0 - smoothstep(0.42, 0.96, dist) * vignette;
	col *= vig;
	COLOR = vec4(col, 1.0);
}
