shader_type spatial;
// Ván gỗ theo tọa độ thế giới (không cần UV): sàn chạy dọc Z, tường chạy dọc theo chiều cao.
// Chi tiết mịn mờ dần theo khoảng cách để không bị lấp lánh.

uniform vec3 tint : source_color = vec3(0.3, 0.17, 0.1);
uniform float plank_width = 0.17;
uniform float plank_length = 2.2;
uniform float gloss : hint_range(0.0, 1.0) = 0.5;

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
	vec2 p = abs(world_normal.y) > 0.5 ? world_pos.xz : (abs(world_normal.x) > 0.5 ? world_pos.zy : world_pos.xy);
	float row = floor(p.x / plank_width);
	float along = p.y + hash(vec2(row, 3.7)) * plank_length;
	float id = hash(vec2(row, floor(along / plank_length)) + 0.5);
	float blur = max(fwidth(p.x), fwidth(p.y));
	float detail = 1.0 - smoothstep(0.004, 0.02, blur);
	float broad = noise(vec2(p.x * 14.0 + id * 31.0, p.y * 0.9 + id * 17.0));
	float grain = mix(0.5, noise(vec2(p.x * 120.0 + broad * 6.0, p.y * 3.0 + id * 50.0)), detail);
	vec2 edge = vec2(0.5 - abs(fract(p.x / plank_width) - 0.5), 0.5 - abs(fract(along / plank_length) - 0.5)) * vec2(plank_width, plank_length);
	float gap = smoothstep(0.001, 0.005 + blur, min(edge.x, edge.y));
	float wear = noise(p * 0.8 + 9.0);
	ALBEDO = tint * mix(0.6, 1.25, id) * mix(0.65, 1.3, broad * 0.6 + grain * 0.4) * mix(0.8, 1.1, wear) * mix(0.18, 1.0, gap);
	ROUGHNESS = clamp(mix(0.95, 0.35, gloss) + (grain - 0.5) * 0.25 + (wear - 0.5) * 0.3, 0.2, 1.0);
	SPECULAR = 0.4 * gap;
}
