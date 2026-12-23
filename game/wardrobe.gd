class_name Wardrobe
extends RefCounted
## Ngoại hình nhân vật: giới tính, tóc, áo, quần, giày. Chỉ để ngắm, không đụng luật chơi.
## Quần áo là lưới cơ thể cắt theo tư thế gốc rồi nới ra theo pháp tuyến, nên luôn vừa người và theo xương.
## Một ngoại hình ("look") là Dictionary {khóa trong OPTIONS: chỉ số}.

## Khóa -> số lựa chọn. Chỉ số 0 của hair/top/bottom/shoes là "không có".
const OPTIONS: Dictionary = {
	"body": 2, "hair": 4, "hair_color": 6, "top": 4, "top_color": 8, "bottom": 3, "bottom_color": 8, "shoes": 2,
}
const FEMALE: int = 1
const HAIR_SHORT: int = 1
const HAIR_BOB: int = 2
const HAIR_LONG: int = 3
const HAIR_COLORS: Array[Color] = [
	Color(0.045, 0.035, 0.035), Color(0.2, 0.1, 0.05), Color(0.72, 0.5, 0.22),
	Color(0.5, 0.12, 0.05), Color(0.7, 0.7, 0.74), Color(0.75, 0.2, 0.42),
]
const CLOTH_COLORS: Array[Color] = [
	Color(0.05, 0.05, 0.06), Color(0.82, 0.8, 0.75), Color(0.45, 0.05, 0.06), Color(0.08, 0.14, 0.34),
	Color(0.1, 0.26, 0.15), Color(0.72, 0.48, 0.1), Color(0.32, 0.12, 0.38), Color(0.35, 0.24, 0.15),
]
const SHADER: String = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 color : source_color;
uniform float strands = 0.0;
uniform float hem = 0.012;
void fragment() {
	// UV2.x: khoảng cách tới mép (âm = ngoài món đồ); UV2.y: góc quanh đầu, để vẽ sợi tóc.
	if (UV2.x < 0.0) { discard; }
	float strand = 0.8 + 0.2 * sin(UV2.y * 90.0) * sin(UV2.y * 37.0 + 1.0);
	float edge = UV2.x < hem ? 0.7 : 1.0;
	ALBEDO = color * mix(edge, strand, strands);
	ROUGHNESS = mix(0.9, 0.5, strands);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""

static var _shader: Shader = null


## Mặc định: đồ lót, nữ tóc dài, nam tóc ngắn.
static func default_for(seat: int) -> Dictionary:
	var body: int = posmod(seat, 2)
	var look: Dictionary = {}
	for key: String in OPTIONS:
		look[key] = 0
	look["body"] = body
	look["hair"] = HAIR_LONG if body == FEMALE else HAIR_SHORT
	look["hair_color"] = posmod(seat, 4)
	return look


## Dữ liệu từ mạng hoặc file cài đặt: khóa lạ bị bỏ, thiếu hay ngoài khoảng thì lấy mặc định của ghế.
static func sanitize(raw: Dictionary, seat: int) -> Dictionary:
	var look: Dictionary = default_for(seat)
	for key: String in OPTIONS:
		var count: int = OPTIONS[key]
		var value: int = Ser.get_int(raw, key, -1)
		if value >= 0 and value < count:
			look[key] = value
	return look


static func model_for(look: Dictionary) -> Node3D:
	return Props.load_model(Props.CHARACTERS[clampi(Ser.get_int(look, "body"), 0, Props.CHARACTERS.size() - 1)])


## Mặc `look` cho mô hình còn ở tư thế gốc hay đã đổi dáng đều được (cắt theo lưới gốc).
static func dress(model: Node3D, skeleton: Skeleton3D, look: Dictionary) -> void:
	var body: MeshInstance3D = _body_mesh(model)
	if body == null or skeleton == null:
		return
	var fit: Dictionary = _measure(skeleton)
	var cloth: Color = CLOTH_COLORS[Ser.get_int(look, "top_color")]
	var bottom: Color = CLOTH_COLORS[Ser.get_int(look, "bottom_color")]
	var hair: Color = HAIR_COLORS[Ser.get_int(look, "hair_color")]
	if Ser.get_int(look, "bottom") > 0:
		_shell(body, _bottom_edge.bind(fit, Ser.get_int(look, "bottom")), 0.009, 0.0, _material(bottom))
	if Ser.get_int(look, "top") > 0:
		_shell(body, _top_edge.bind(fit, Ser.get_int(look, "top")), 0.014, 0.0, _material(cloth))
	if Ser.get_int(look, "shoes") > 0:
		_shell(body, _shoe_edge.bind(fit), 0.013, 0.0, _material(Color(0.07, 0.05, 0.045)))
	var brows: MeshInstance3D = model.find_child("Eyebrows", true, false) as MeshInstance3D
	if brows != null:
		brows.material_override = _material(hair)
	var style: int = Ser.get_int(look, "hair")
	if style > 0:
		_shell(body, _hair_edge.bind(fit), 0.003, 0.1, _material(hair, 1.0))
		_locks(skeleton, fit, style, _material(hair, 1.0))


## Màu tay áo ở góc nhìn thứ nhất; không mặc áo có tay thì dùng `fallback`.
static func sleeve_color(look: Dictionary, fallback: Color) -> Color:
	return CLOTH_COLORS[Ser.get_int(look, "top_color")] if Ser.get_int(look, "top") >= 2 else fallback


static func _body_mesh(model: Node3D) -> MeshInstance3D:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D and String(node.name).to_lower().begins_with("superhero"):
			var mesh: MeshInstance3D = node
			return mesh
	return null


## Số đo theo khung xương, để cùng một món vừa cả hai mô hình.
static func _measure(skeleton: Skeleton3D) -> Dictionary:
	var fit: Dictionary = {}
	for bone: String in ["pelvis", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "calf_l", "foot_l"]:
		fit[bone] = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	return fit


static func _at(fit: Dictionary, bone: String) -> Vector3:
	var at: Vector3 = fit[bone]
	return at


# Các hàm `_*_edge` trả khoảng cách tới mép món đồ: dương là bên trong.

static func _top_edge(p: Vector3, fit: Dictionary, kind: int) -> float:
	var shoulder: float = _at(fit, "upperarm_l").x
	var elbow: float = _at(fit, "lowerarm_l").x
	var sleeve: float = shoulder - 0.012
	if kind == 2:
		sleeve = lerpf(shoulder, elbow, 0.6)
	elif kind == 3:
		sleeve = _at(fit, "hand_l").x - 0.02
	var collar: float = _at(fit, "neck_01").y - (0.07 if kind == 1 else 0.02)
	var neck: float = collar - p.y + maxf(absf(p.x) - 0.075, 0.0) * 1.4
	if absf(p.x) > shoulder:
		neck = 1.0
	# Chỉ cắt tay áo ở tầm cánh tay, không cắt vào hông.
	var arm: float = sleeve - absf(p.x) if p.y > _at(fit, "upperarm_l").y - 0.14 else 1.0
	return minf(minf(p.y - (_at(fit, "pelvis").y - 0.02), arm), neck)


static func _bottom_edge(p: Vector3, fit: Dictionary, kind: int) -> float:
	var knee: float = _at(fit, "calf_l").y
	var leg: float = knee + 0.14 if kind == 1 else _at(fit, "foot_l").y + 0.01
	return minf(_at(fit, "pelvis").y + 0.07 - p.y, p.y - leg)


static func _shoe_edge(p: Vector3, fit: Dictionary) -> float:
	return _at(fit, "foot_l").y + 0.03 - p.y


## Chân tóc: cao ở trán, vòng trên tai, hạ xuống gáy.
static func _hair_edge(p: Vector3, fit: Dictionary) -> float:
	var head: Vector3 = _at(fit, "Head")
	var z: float = p.z - head.z
	var line: float = 0.0
	if z > 0.0:
		# Trước tai có tóc mai, rồi viền tóc lên dần tới trán.
		line = lerpf(lerpf(0.135, 0.1, smoothstep(0.012, 0.022, z)), 0.17, smoothstep(0.045, 0.085, z))
	else:
		line = lerpf(0.135, 0.035, smoothstep(0.02, 0.06, -z))
	return p.y - head.y - line


## Dữ liệu lưới bỏ kênh CUSTOM (mô hình nữ có, dựng lại mesh thì Godot không nhận).
static func surface_arrays(mesh: Mesh, surface: int) -> Array:
	var arrays: Array = mesh.surface_get_arrays(surface)
	for channel: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arrays[channel] = null
	return arrays


## Chép phần lưới cơ thể nằm trong món đồ, nới ra `grow` (thêm `puff` theo khoảng cách tới mép).
static func _shell(body: MeshInstance3D, edge: Callable, grow: float, puff: float, material: Material) -> void:
	var arrays: Array = surface_arrays(body.mesh, 0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv2: PackedVector2Array = PackedVector2Array()
	uv2.resize(vertices.size())
	for v: int in vertices.size():
		var p: Vector3 = vertices[v]
		var inside: float = edge.call(p)
		uv2[v] = Vector2(inside, atan2(p.x, p.z))
		vertices[v] = p + normals[v] * (grow + clampf(inside, 0.0, 0.05) * puff)
	var kept: PackedInt32Array = PackedInt32Array()
	for t: int in range(0, indices.size(), 3):
		if maxf(uv2[indices[t]].x, maxf(uv2[indices[t + 1]].x, uv2[indices[t + 2]].x)) > 0.0:
			kept.append_array(indices.slice(t, t + 3))
	if kept.is_empty():
		return
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var shell: MeshInstance3D = MeshInstance3D.new()
	shell.mesh = mesh
	shell.skin = body.skin
	body.get_parent().add_child(shell)
	shell.transform = body.transform
	shell.skeleton = shell.get_path_to(body.get_node(body.skeleton)) if not body.skeleton.is_empty() else NodePath("..")


## Tóc dựng từng lọn: mỗi lọn là một ống dẹt thuôn đuôi chạy theo mặt đầu, gắn cứng vào xương đầu.
## Tọa độ tính từ gốc xương đầu; SKULL là tâm hộp sọ, SKULL_SIZE bán kính (đo trên cả hai mô hình).
const SKULL: Vector3 = Vector3(0, 0.1, 0.002)
const SKULL_SIZE: Vector3 = Vector3(0.09, 0.128, 0.108)


static func _locks(skeleton: Skeleton3D, fit: Dictionary, style: int, material: Material) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	if style == HAIR_SHORT:
		_short_locks(tool, rng, fit)
	else:
		_parted_locks(tool, rng, style == HAIR_LONG)
	tool.generate_normals()
	var hair: MeshInstance3D = MeshInstance3D.new()
	hair.mesh = tool.commit()
	hair.material_override = material
	hair.basis = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).basis.inverse()
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	holder.bone_name = "Head"
	skeleton.add_child(holder)
	holder.add_child(hair)


## Hướng từ tâm sọ: `azimuth` 0 = trước mặt, 90 = bên trái; `height` là góc ngẩng (độ).
static func _toward(azimuth: float, height: float) -> Vector3:
	var a: float = deg_to_rad(azimuth)
	var h: float = deg_to_rad(height)
	return Vector3(sin(a) * cos(h), sin(h), cos(a) * cos(h))


## Rẽ ngôi giữa: lọn đi từ đường ngôi, ôm qua thái dương, rồi buông xuống (hai lớp chồng nhau).
static func _parted_locks(tool: SurfaceTool, rng: RandomNumberGenerator, long: bool) -> void:
	const COUNT: int = 17
	for layer: int in 3:
		for side: int in [-1, 1]:
			for i: int in COUNT:
				var u: float = (float(i) + 0.33 * float(layer)) / float(COUNT)
				var part: float = lerpf(42.0, 150.0, u)
				var root: Vector3 = _toward(0.0, part) if part <= 90.0 else _toward(180.0, 180.0 - part)
				root.x += 0.05 * float(side)
				var azimuth: float = lerpf(76.0, 180.0, u)
				var end: Vector3 = _toward(azimuth * float(side), -14.0)
				var lift: float = 1.05 + 0.055 * float(layer)
				var path: PackedVector3Array = PackedVector3Array()
				for k: int in 8:
					path.append(SKULL + root.normalized().slerp(end, float(k) / 7.0) * SKULL_SIZE * lift)
				# Lọn phía trước ngắn (chấm xương đòn), phía sau dài.
				var back: float = smoothstep(82.0, 125.0, azimuth)
				var length: float = lerpf(0.17, 0.4, back) if long else 0.11
				length *= rng.randf_range(0.86, 1.06)
				var from: Vector3 = path[path.size() - 1]
				var sway: float = rng.randf_range(-0.008, 0.008)
				for k: int in range(1, 10):
					var t: float = float(k) / 9.0
					var p: Vector3 = from + Vector3.DOWN * length * t
					# Dưới gáy tóc phải nằm ngoài lưng và gom vào giữa hai vai.
					var low: float = smoothstep(0.02, -0.12, p.y) * back
					p.x = lerpf(from.x, from.x * 1.15 + 0.03 * sin(azimuth), low * 0.5) + sway * sin(t * 6.0)
					p.z = lerpf(from.z, minf(from.z, -0.125 - 0.009 * float(layer)), low) + 0.006 * sin(t * 5.0 + u * 9.0)
					if not long:
						# Ngang vai thì đuôi tóc cụp vào.
						p -= Vector3(from.x, 0.0, from.z) * 0.16 * t * t
					path.append(p)
				_lock(tool, path, 0.021, 0.008, rng.randf())


## Tóc ngắn vuốt ra sau: hai bên sát da (đã có lớp chân tóc), trên đỉnh là các lọn dài chồng nhau.
static func _short_locks(tool: SurfaceTool, rng: RandomNumberGenerator, fit: Dictionary) -> void:
	var head: Vector3 = _at(fit, "Head")
	for ring: int in 6:
		var height: float = 34.0 + 10.0 * float(ring)
		var count: int = maxi(roundi(34.0 * cos(deg_to_rad(height))), 5)
		for i: int in count:
			var azimuth: float = 360.0 * (float(i) + 0.5 * float(ring % 2)) / float(count) + rng.randf_range(-4.0, 4.0)
			var root: Vector3 = _toward(azimuth, height)
			var at: Vector3 = SKULL + root * SKULL_SIZE
			if _hair_edge(head + at, fit) < 0.002:
				continue
			var top: float = clampf(root.y, 0.0, 1.0)
			var flow: Vector3 = Vector3(rng.randf_range(-0.25, 0.25), -0.5 * (1.0 - top), -1.0).slide(root).normalized()
			var length: float = lerpf(0.06, 0.12, top) * rng.randf_range(0.8, 1.2)
			var lift: float = lerpf(0.005, 0.017, top) * rng.randf_range(0.7, 1.2)
			var path: PackedVector3Array = PackedVector3Array()
			for k: int in 6:
				var t: float = float(k) / 5.0
				var dir: Vector3 = (root * SKULL_SIZE * 1.02 + flow * length * t).normalized()
				# Chiếu lại lên mặt sọ để lọn ôm đầu.
				var radius: float = 1.0 / (dir / SKULL_SIZE).length()
				path.append(SKULL + dir * (radius + 0.002 + lift * sin(t * PI)))
			_lock(tool, path, 0.013, 0.005, rng.randf())


## Một lọn: ống dẹt theo `path`, rộng `width`, dày `depth`, thuôn hai đầu.
static func _lock(tool: SurfaceTool, path: PackedVector3Array, width: float, depth: float, tint: float) -> void:
	const SIDES: int = 6
	var rings: Array[PackedVector3Array] = []
	for k: int in path.size():
		var t: float = float(k) / float(path.size() - 1)
		var along: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var outward: Vector3 = ((path[k] - SKULL) * Vector3(1.0, 1.0 if path[k].y > SKULL.y else 0.0, 1.0)).slide(along).normalized()
		var across: Vector3 = along.cross(outward)
		var size: float = minf(0.45 + t * 3.0, 1.0) * sqrt(clampf((1.0 - t) * 2.6, 0.02, 1.0))
		var ring: PackedVector3Array = PackedVector3Array()
		for s: int in SIDES:
			var a: float = TAU * float(s) / float(SIDES)
			ring.append(path[k] + (across * cos(a) * width + outward * sin(a) * depth) * size)
		rings.append(ring)
	for k: int in rings.size() - 1:
		for s: int in SIDES:
			var n: int = (s + 1) % SIDES
			var quad: Array[Vector3] = [rings[k][s], rings[k + 1][s], rings[k][n], rings[k][n], rings[k + 1][s], rings[k + 1][n]]
			var edge: Array[int] = [s, s, s + 1, s + 1, s, s + 1]
			for v: int in 6:
				tool.set_uv2(Vector2(1.0, tint * 6.0 + 0.035 * float(edge[v])))
				tool.set_smooth_group(0)
				tool.add_vertex(quad[v])


static func _material(color: Color, strands: float = 0.0) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("strands", strands)
	return material
