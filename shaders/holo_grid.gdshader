// Голографическая сетка с бегущими волнами над полом арены.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

uniform vec3 grid_color : source_color = vec3(0.15, 0.8, 1.0);
uniform float pulse_speed = 0.55;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 g = abs(fract(p * 14.0) - 0.5);
	float line = 1.0 - smoothstep(0.42, 0.5, max(g.x, g.y));
	float wave = fract(r * 1.6 - TIME * pulse_speed);
	float ring = pow(1.0 - wave, 10.0);
	float fade = smoothstep(1.5, 0.25, r);
	float energy = (line * 0.26 + ring * 0.8) * fade;
	ALPHA = energy * 0.45;
	ALBEDO = grid_color * (0.5 + ring * 1.4);
	EMISSION = grid_color * energy * 0.8;
}
