shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec4 felt_color : source_color = vec4(0.149, 0.192, 0.165, 1.0);
uniform vec4 grid_color : source_color = vec4(0.243, 0.298, 0.259, 1.0);
uniform vec4 contour_color : source_color = vec4(0.19, 0.24, 0.20, 1.0);
uniform float grid_cells : hint_range(1.0, 16.0) = 8.0;
uniform float line_width : hint_range(0.005, 0.08) = 0.024;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.028;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 cell_uv = fract(uv * grid_cells);
	float gx = step(cell_uv.x, line_width) + step(1.0 - line_width, cell_uv.x);
	float gy = step(cell_uv.y, line_width) + step(1.0 - line_width, cell_uv.y);
	float grid_line = clamp(gx + gy, 0.0, 1.0);

	// Subtle topographic contour rings
	float topo_val = sin(uv.x * 11.0 + cos(uv.y * 9.0) * 1.4) + cos(uv.y * 13.0 - uv.x * 5.0);
	float contour = smoothstep(0.04, 0.0, abs(fract(topo_val * 1.2) - 0.5));

	float grain = (hash21(floor(uv * 256.0)) - 0.5) * grain_strength;
	float vig = smoothstep(0.95, 0.25, length((uv - vec2(0.5)) * 1.4));

	vec3 col = mix(felt_color.rgb, contour_color.rgb, contour * 0.45);
	col = mix(col, grid_color.rgb, grid_line * 0.72);
	col = col * (0.82 + 0.18 * vig) + vec3(grain);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.90;
	METALLIC = 0.02;
}
