shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 dome_color : source_color = vec4(0.345, 0.608, 0.651, 0.42);
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 1.8);
	float grid = step(0.85, abs(sin(UV.x * 24.0))) + step(0.85, abs(sin(UV.y * 16.0)));
	float a = clamp(fresnel * 0.8 + grid * 0.18, 0.0, 1.0) * fade * dome_color.a;
	ALBEDO = dome_color.rgb;
	ALPHA = clamp(a, 0.0, 0.85);
}
