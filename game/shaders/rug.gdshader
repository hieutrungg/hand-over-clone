shader_type spatial;
// Thảm chữ nhật dưới bàn: viền nhiều lớp và họa tiết thoi ở giữa.

uniform vec2 half_size = vec2(2.3, 2.0);
uniform vec3 ground : source_color = vec3(0.28, 0.04, 0.035);
uniform vec3 accent : source_color = vec3(0.55, 0.4, 0.2);
uniform vec3 dark : source_color = vec3(0.05, 0.06, 0.09);

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = local_pos.xz;
	vec2 inset = half_size - abs(p);
	float edge = min(inset.x, inset.y);
	float aa = fwidth(edge) + 0.004;
	vec2 g = abs(fract(p / 0.36) - 0.5);
	float diamond = abs(g.x + g.y - 0.5);
	vec3 field = mix(ground, accent, 0.7 * (1.0 - smoothstep(0.03, 0.05 + aa, diamond)));
	field = mix(field, dark, 1.0 - smoothstep(0.1, 0.12 + aa, g.x + g.y));
	vec2 b = abs(fract(p / 0.18) - 0.5);
	vec3 border = mix(accent, dark, smoothstep(0.24, 0.28 + aa, b.x + b.y));
	vec3 color = mix(border, field, smoothstep(0.36 - aa, 0.36 + aa, edge));
	float bands = max(1.0 - smoothstep(0.015, 0.015 + aa, abs(edge - 0.36)), 1.0 - smoothstep(0.015, 0.015 + aa, abs(edge - 0.1)));
	color = mix(color, accent, bands);
	color = mix(ground * 0.6, color, smoothstep(0.08, 0.08 + aa, edge));
	float weave = 0.9 + 0.1 * sin(p.x * 420.0) * sin(p.y * 420.0) * (1.0 - smoothstep(0.002, 0.008, fwidth(p.x)));
	ALBEDO = color * weave;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
