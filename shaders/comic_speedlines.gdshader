shader_type canvas_item;

uniform vec4 line_color : source_color = vec4(0.30, 0.85, 0.92, 0.24);
uniform float speed : hint_range(0.0, 20.0) = 11.0;
uniform float density : hint_range(4.0, 64.0) = 32.0;
uniform float mode : hint_range(0.0, 1.0) = 0.0; // 0=radial anime focus, 1=edge-masked diagonal

void fragment() {
	float stroke = 0.0;
	if (mode < 0.5) {
		vec2 p = UV - vec2(0.5);
		float r = length(p);
		float ang = atan(p.y, p.x);
		float ray = sin(ang * density + sin(ang * 7.0 + TIME * speed * 0.45));
		float fine = sin(ang * density * 2.3 - TIME * speed * 0.7);
		float edge_mask = smoothstep(0.26, 0.58, r);
		stroke = max(step(0.78, ray), step(0.88, fine) * 0.65) * edge_mask;
	} else {
		float diag = fract((UV.y * density * 0.38) + UV.x * 2.2 - TIME * speed * 0.42);
		float edge_bias = smoothstep(0.10, 0.46, abs(UV.y - 0.5));
		stroke = step(0.91, diag) * (0.28 + 0.72 * edge_bias);
	}
	COLOR = vec4(line_color.rgb, stroke * line_color.a);
}
