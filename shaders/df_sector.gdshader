shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 sector_color : source_color = vec4(0.345, 0.608, 0.651, 0.28);
uniform vec4 edge_color : source_color = vec4(0.45, 0.75, 0.80, 0.70);
uniform float half_angle_rad : hint_range(0.05, 1.57) = 0.392699; // 22.5 deg (45 deg total wedge)
uniform float inner_radius : hint_range(0.0, 0.5) = 0.06;
uniform float outer_radius : hint_range(0.1, 1.0) = 0.98;
uniform float pulse_speed : hint_range(0.0, 8.0) = 1.6;

void fragment() {
	// UV centered at (0.5, 0.5); sector points along -Y (North) in local UV space
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float angle = atan(p.x, -p.y);
	float abs_angle = abs(angle);

	float in_rad = smoothstep(inner_radius, inner_radius + 0.02, r) * (1.0 - smoothstep(outer_radius - 0.03, outer_radius, r));
	float in_ang = 1.0 - smoothstep(half_angle_rad - 0.02, half_angle_rad, abs_angle);

	float ang_edge = smoothstep(half_angle_rad - 0.04, half_angle_rad - 0.01, abs_angle) * in_ang;
	float rad_edge = smoothstep(outer_radius - 0.05, outer_radius - 0.02, r) * in_rad;
	float sweep = 0.5 + 0.5 * sin(r * 18.0 - TIME * pulse_speed * 2.0);
	float grid_arc = smoothstep(0.92, 0.98, sweep) * 0.18;

	vec3 col = mix(sector_color.rgb, edge_color.rgb, clamp(ang_edge + rad_edge, 0.0, 1.0));
	float a = in_rad * in_ang * (sector_color.a + grid_arc * sector_color.a + (ang_edge + rad_edge) * edge_color.a);

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.85);
}
