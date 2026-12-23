shader_type spatial;
// Giấy dán tường cũ: sọc dọc và hoa văn lặp, ố bẩn dần lên trần.

uniform vec3 tint : source_color = vec3(0.16, 0.26, 0.22);

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = abs(world_normal.x) > 0.5 ? world_pos.zy : world_pos.xy;
	float stripe = smoothstep(0.46, 0.5, abs(fract(p.x / 0.8) - 0.5));
	vec2 cell = p / vec2(0.4, 0.55);
	cell.y += 0.5 * mod(floor(cell.x), 2.0);
	vec2 q = fract(cell) - 0.5;
	float angle = atan(q.y, q.x);
	float petals = length(q * vec2(1.0, 0.75)) - 0.2 - 0.07 * cos(angle * 6.0);
	float line = 1.0 - smoothstep(0.015, 0.035 + fwidth(cell.x), abs(petals));
	float bud = 1.0 - smoothstep(0.05, 0.07 + fwidth(cell.x), length(q));
	float pattern = max(max(line, bud) * (1.0 - stripe), stripe * 0.6);
	float grime = noise(p * 1.3) * 0.6 + noise(p * 5.0) * 0.4;
	float damp = smoothstep(2.6, 5.2, p.y + grime * 1.2);
	ALBEDO = tint * mix(1.0, 1.9, pattern) * mix(0.55, 1.15, grime) * mix(1.0, 0.45, damp);
	ROUGHNESS = mix(0.9, 0.7, pattern);
	SPECULAR = 0.25;
}
