shader_type canvas_item;

uniform vec4 burst_color : source_color = vec4(1.0, 0.965, 0.839, 0.95);
uniform vec4 edge_color : source_color = vec4(0.043, 0.055, 0.078, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float spikes : hint_range(4.0, 24.0) = 12.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float spike_r = (0.35 + 0.55 * progress) + 0.22 * sin(ang * spikes);
	float fill = step(r, spike_r);
	float outline = step(r, spike_r + 0.06) * (1.0 - fill);
	vec3 col = mix(burst_color.rgb, edge_color.rgb, outline);
	float a = clamp(fill + outline, 0.0, 1.0) * (1.0 - smoothstep(0.65, 1.0, progress));
	COLOR = vec4(col, a * burst_color.a);
}
