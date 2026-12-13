// Вращающаяся энергетическая завеса портала (аддитивный режим).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

uniform vec3 core_color : source_color = vec3(0.25, 0.85, 1.0);
uniform float speed = 1.2;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	float ang = atan(p.y, p.x);
	float swirl = ang * 3.0 + r * 7.0 - TIME * speed;
	float bands = 0.5 + 0.5 * sin(swirl);
	float rings = 0.5 + 0.5 * sin(r * 22.0 - TIME * speed * 2.4);
	float core = smoothstep(0.55, 0.0, r);
	float rim = smoothstep(0.85, 1.0, r) * smoothstep(1.15, 1.0, r);
	float energy = 0.10 + bands * 0.22 * (1.0 - r * 0.6) + rings * 0.14 * (1.0 - r * 0.7) + rim * 0.9 + core * 0.18;
	float alpha = clamp(energy, 0.0, 1.0) * smoothstep(1.25, 1.02, r);
	ALPHA = alpha;
	ALBEDO = core_color * (0.35 + energy * 0.6);
	EMISSION = core_color * energy * 0.5;
}
