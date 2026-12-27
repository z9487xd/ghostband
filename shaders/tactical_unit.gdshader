shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.31, 0.36, 0.25, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.84;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.15;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;
uniform float burn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float emp_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cloak_amount : hint_range(0.0, 1.0) = 0.0;
uniform float shield_amount : hint_range(0.0, 1.0) = 0.0;
uniform float selected_amount : hint_range(0.0, 1.0) = 0.0;

float hash31(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float grain = (hash31(floor(VERTEX * 48.0)) - 0.5) * grain_strength;
	float cavity = clamp(0.75 + 0.25 * NORMAL.y, 0.0, 1.0);
	vec3 col = albedo_color.rgb * cavity + vec3(grain);

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.5);

	// Selected warm brass edge rim
	if (selected_amount > 0.01) {
		vec3 brass_rim = vec3(0.86, 0.72, 0.36);
		col = mix(col, brass_rim, fresnel * selected_amount * 0.75);
	}

	// Burn warm ember rim
	if (burn_amount > 0.01) {
		float flicker = 0.7 + 0.3 * sin(TIME * 12.0 + VERTEX.y * 8.0);
		vec3 ember = vec3(0.88, 0.36, 0.14);
		col = mix(col, ember, fresnel * burn_amount * flicker * 0.85);
	}

	// EMP horizontal static bands
	if (emp_amount > 0.01) {
		float band = step(0.65, fract(VERTEX.y * 14.0 + TIME * 6.5));
		vec3 cyan_static = vec3(0.38, 0.72, 0.80);
		col = mix(col, cyan_static, band * emp_amount * 0.65);
	}

	// Shield matte hex-like lattice shimmer
	if (shield_amount > 0.01) {
		float lat = abs(sin(VERTEX.x * 20.0 + VERTEX.y * 12.0)) * abs(cos(VERTEX.z * 20.0 - VERTEX.y * 12.0));
		float rim = clamp(fresnel * 0.8 + step(0.75, lat) * 0.25, 0.0, 1.0);
		vec3 shield_col = vec3(0.35, 0.62, 0.68);
		col = mix(col, shield_col, rim * shield_amount * 0.55);
	}

	// Cloak translucent scanline louver
	float alpha = 1.0;
	if (cloak_amount > 0.01) {
		float scan = step(0.35, fract(FRAGCOORD.y * 0.25 + TIME * 2.0));
		alpha = mix(1.0, 0.28 + scan * 0.25, cloak_amount);
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	ALPHA = alpha;
}
