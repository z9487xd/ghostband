shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 base_color : source_color = vec4(0.784, 0.541, 0.180, 0.45);
uniform float pulse_speed : hint_range(0.0, 10.0) = 2.4;
uniform float pulse_strength : hint_range(0.0, 1.0) = 0.25;
uniform float border_width : hint_range(0.01, 0.35) = 0.08;
uniform int mode : hint_range(0, 3) = 0; // 0=noise_frame, 1=ping_ring, 2=dual_ping_ring, 3=ghost_dashed

void fragment() {
	vec2 uv = UV;
	vec2 p = uv * 2.0 - 1.0;
	float dist = length(p);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_strength;
	float alpha = 0.0;

	if (mode == 0) {
		// Amber pulsing noise frame
		float edge_x = min(uv.x, 1.0 - uv.x);
		float edge_y = min(uv.y, 1.0 - uv.y);
		float edge = min(edge_x, edge_y);
		float frame = step(edge, border_width);
		float corner_x = step(min(uv.x, 1.0 - uv.x), border_width * 2.5);
		float corner_y = step(min(uv.y, 1.0 - uv.y), border_width * 2.5);
		float corner = corner_x * corner_y * frame;
		float fill = (1.0 - frame) * 0.12;
		alpha = (frame * 0.85 + corner * 0.25 + fill) * pulse;
	} else if (mode == 1) {
		// Single solid crimson ping ring
		float ring = smoothstep(0.58, 0.54, dist) * smoothstep(0.32, 0.36, dist);
		float core = smoothstep(0.20, 0.14, dist);
		alpha = clamp(ring + core * 0.9, 0.0, 1.0) * pulse;
	} else if (mode == 2) {
		// Dual concentric crimson rings (attached ping)
		float outer = smoothstep(0.92, 0.88, dist) * smoothstep(0.72, 0.76, dist);
		float inner = smoothstep(0.54, 0.50, dist) * smoothstep(0.34, 0.38, dist);
		float core = smoothstep(0.18, 0.12, dist);
		alpha = clamp(outer + inner + core * 0.9, 0.0, 1.0) * pulse;
	} else {
		// Ghost dashed marker
		float angle = atan(p.y, p.x);
		float dash = step(0.0, sin(angle * 8.0));
		float ring = smoothstep(0.78, 0.73, dist) * smoothstep(0.58, 0.63, dist);
		alpha = ring * dash * 0.65;
	}

	ALBEDO = base_color.rgb;
	ALPHA = clamp(alpha * base_color.a, 0.0, 1.0);
}
