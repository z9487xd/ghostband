shader_type canvas_item;

uniform vec4 line_color : source_color = vec4(0.945, 0.937, 0.914, 0.42);
uniform float speed : hint_range(0.0, 20.0) = 9.0;
uniform float density : hint_range(4.0, 48.0) = 24.0;
uniform float mode : hint_range(0.0, 1.0) = 0.0; // 0=radial, 1=diagonal

void fragment() {
	float stroke = 0.0;
	if (mode < 0.5) {
		vec2 p = UV - vec2(0.5);
		float r = length(p);
		float ang = atan(p.y, p.x);
		float ray = sin(ang * density + sin(ang * 5.0 + TIME * speed * 0.3));
		stroke = step(0.68, ray) * smoothstep(0.18, 0.55, r);
	} else {
		float diag = fract((UV.y * density * 0.45) + UV.x * 2.5 - TIME * speed * 0.35);
		stroke = step(0.84, diag);
	}
	COLOR = vec4(line_color.rgb, stroke * line_color.a);
}
