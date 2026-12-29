shader_type canvas_item;

uniform vec4 col_core : source_color = vec4(1.0, 0.975, 0.90, 1.0);
uniform vec4 col_main : source_color = vec4(0.95, 0.24, 0.36, 1.0);
uniform vec4 col_shadow : source_color = vec4(0.28, 0.06, 0.14, 1.0);
uniform vec4 col_accent : source_color = vec4(0.98, 0.76, 0.12, 1.0);
uniform vec4 col_ink : source_color = vec4(0.025, 0.035, 0.055, 1.0);
uniform float halftone_scale : hint_range(2.0, 24.0) = 9.0;
uniform float flash_white : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float cel_v = tex.r;
	float ink_m = tex.g;
	float acc_m = tex.b;
	float a = tex.a * alpha_mult * COLOR.a;

	// 3-stop 2XKO cel-ramp with comic halftone dot pattern inside shadow band
	vec2 cell = fract(FRAGCOORD.xy / halftone_scale) - vec2(0.5);
	float dot_d = step(length(cell), 0.28);
	vec3 shadow_col = mix(col_shadow.rgb, col_ink.rgb, dot_d * 0.42);

	vec3 base_col = shadow_col;
	if (cel_v > 0.78) {
		base_col = col_core.rgb;
	} else if (cel_v > 0.38) {
		base_col = col_main.rgb;
	}

	// Accent flare / spark blend
	base_col = mix(base_col, col_accent.rgb, acc_m * 0.72);
	// Crisp sumi-ink outline & negative-space dry-brush ink cuts
	base_col = mix(base_col, col_ink.rgb, clamp(ink_m * 1.15, 0.0, 1.0));
	// Hit-stop white flash boost
	base_col = mix(base_col, vec3(1.0, 0.98, 0.92), flash_white);

	COLOR = vec4(base_col, clamp(a, 0.0, 1.0));
}
