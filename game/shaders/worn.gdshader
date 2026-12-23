shader_type spatial;
// Bề mặt cũ (kim loại, sơn, da, gỗ sơn): loang màu, vết xước, gỉ sét; cạnh vát sáng lên vì mòn.
// Lưới của MachineParts ghi COLOR.r = 0 ở cạnh vát, 1 ở mặt phẳng.

uniform vec3 tint : source_color = vec3(0.3);
uniform float metal : hint_range(0.0, 1.0) = 0.6;
uniform float rough : hint_range(0.0, 1.0) = 0.45;
uniform float rust : hint_range(0.0, 1.0) = 0.0;
// Sáng tự thân rất nhẹ, cho chỗ khuất đèn vẫn đọc được hình.
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 bare : source_color = vec3(0.62, 0.58, 0.52);

varying vec3 local_pos;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	local_pos = VERTEX + 20.0;
}

void fragment() {
	vec3 p = local_pos;
	float blur = length(fwidth(p));
	float broad = noise(p * 5.0);
	float fine = noise(p * 28.0);
	float patches = broad * 0.65 + fine * 0.35;
	float scratch = noise(vec3(p.x * 6.0 + p.z * 4.0, p.y * 12.0, p.z * 190.0 - p.x * 90.0));
	scratch = smoothstep(0.8, 0.95, scratch) * smoothstep(0.35, 0.6, broad) * (1.0 - smoothstep(0.003, 0.012, blur));
	float edge = (1.0 - COLOR.r) * smoothstep(0.25, 0.6, fine + broad * 0.4);
	float corroded = rust * smoothstep(0.56, 0.82, broad * 0.45 + fine * 0.35 + noise(p * 70.0) * 0.2);
	vec3 color = tint * mix(0.72, 1.22, patches);
	color = mix(color, bare, max(edge * 0.75, scratch * 0.45));
	color = mix(color, mix(vec3(0.2, 0.07, 0.025), vec3(0.42, 0.18, 0.06), fine), corroded);
	ALBEDO = color;
	METALLIC = mix(metal, 0.1, corroded);
	ROUGHNESS = clamp(rough + (fine - 0.5) * 0.25 - edge * 0.1 + corroded * 0.4, 0.12, 1.0);
	EMISSION = color * glow;
	SPECULAR = 0.5;
}
