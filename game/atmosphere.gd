class_name Atmosphere
extends RefCounted
## Không khí cho cảnh bàn: hiệu ứng hậu kỳ (glow, sương, SSAO), căn phòng (sàn gỗ, tường ốp, xà), đèn treo, hạt bụi, vignette.
## Chỉ vẽ, không đụng luật chơi.


## Hậu kỳ: tông màu điện ảnh, glow cho đèn, sương ấm, bóng đổ tiếp xúc.
static func configure(env: Environment) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.1, 0.07)
	env.fog_density = 0.022
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.9


static func _noise_material(color: Color, scale: float, rough: float) -> StandardMaterial3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = tex
	m.uv1_scale = Vector3(scale, scale, 1.0)
	m.roughness = rough
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node


## Sàn gỗ, bốn bức tường ốp gỗ có phào, xà trần, đèn treo trên bàn.
static func build_room(parent: Node3D) -> void:
	var floor_mat: StandardMaterial3D = _noise_material(Color(0.42, 0.28, 0.18), 6.0, 0.6)
	_box(parent, Vector3(16, 0.2, 16), Vector3(0, -0.1, 0), floor_mat)
	var wall_mat: StandardMaterial3D = _noise_material(Color(0.2, 0.12, 0.1), 3.0, 0.9)
	var trim_mat: StandardMaterial3D = MachineParts.metal(MachineParts.RUST, 0.7)
	var half: float = 8.0
	for side: Dictionary in [
		{"size": Vector3(16, 5, 0.3), "pos": Vector3(0, 2.5, -half)},
		{"size": Vector3(16, 5, 0.3), "pos": Vector3(0, 2.5, half)},
		{"size": Vector3(0.3, 5, 16), "pos": Vector3(-half, 2.5, 0)},
		{"size": Vector3(0.3, 5, 16), "pos": Vector3(half, 2.5, 0)},
	]:
		var size: Vector3 = side["size"]
		var pos: Vector3 = side["pos"]
		_box(parent, size, pos, wall_mat)
		# Phào chân tường.
		_box(parent, Vector3(maxf(size.x, 0.45), 0.35, maxf(size.z, 0.45)), Vector3(pos.x, 0.17, pos.z), trim_mat)
	_box(parent, Vector3(16, 0.2, 16), Vector3(0, 5.1, 0), MachineParts.mat(Color(0.05, 0.04, 0.04), 0.0, 0.95))
	for z: float in [-4.0, 0.0, 4.0]:
		_box(parent, Vector3(16, 0.3, 0.35), Vector3(0, 4.9, z), trim_mat)
	_build_hanging_lamp(parent)
	build_decor(parent)


## Đèn treo: dây, chao kim loại, bóng sáng (phát sáng cho glow).
static func _build_hanging_lamp(parent: Node3D) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(0, 0, 0)
	parent.add_child(holder)
	MachineParts.cyl(holder, 0.015, 1.4, Vector3(0, 4.4, 0), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 6)
	MachineParts.cyl(holder, 0.55, 0.3, Vector3(0, 3.75, 0), MachineParts.metal(Color(0.15, 0.17, 0.15), 0.4), 0.12, 24)
	MachineParts.sphere(holder, 0.12, Vector3(0, 3.62, 0), MachineParts.mat(Color(1.0, 0.85, 0.55), 0.0, 0.3, 6.0))


## Hạt bụi bay lơ lửng trong chùm sáng quanh bàn.
static func build_dust(parent: Node3D) -> CPUParticles3D:
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.amount = 70
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.position = Vector3(0, 1.8, 0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.2, 1.6, 3.2)
	dust.direction = Vector3(0.2, 1.0, 0.1)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.09
	dust.gravity = Vector3.ZERO
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.2
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.012
	mesh.height = 0.024
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.7, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.6)
	mat.emission_energy_multiplier = 1.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	dust.mesh = mesh
	parent.add_child(dust)
	return dust


## Vignette: tối dần ra mép màn hình, đặt dưới HUD.
static func build_vignette(layer: CanvasLayer) -> void:
	var rect: ColorRect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader: Shader = Shader.new()
	shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 uv = UV - vec2(0.5);\n\tfloat d = dot(uv, uv) * 2.6;\n\tCOLOR = vec4(0.0, 0.0, 0.0, clamp(d - 0.12, 0.0, 0.75));\n}\n"
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	layer.add_child(rect)


## Bày biện căn phòng bằng mô hình CC0 (Poly Haven). Mỗi mục: id, vị trí, góc quay Y (độ), tỉ lệ.
## Thiếu file thì bỏ qua mục đó. Tường sau z = -7 nhìn về +Z; tường trái x = -7 nhìn về +X; tường phải x = 7 nhìn về -X.
const DECOR: Array[Dictionary] = [
	{"id": "GothicCabinet_01", "pos": Vector3(-3.6, 0, -6.4), "yaw": 0.0, "scale": 1.0},
	{"id": "wooden_bookshelf_worn", "pos": Vector3(0.2, 0, -6.6), "yaw": 0.0, "scale": 1.3},
	{"id": "vintage_grandfather_clock_01", "pos": Vector3(3.6, 0, -6.6), "yaw": 0.0, "scale": 1.15},
	{"id": "ornate_mirror_01", "pos": Vector3(-3.6, 2.9, -6.85), "yaw": 0.0, "scale": 1.5},
	{"id": "hanging_picture_frame_01", "pos": Vector3(0.2, 3.1, -6.85), "yaw": 0.0, "scale": 1.5},
	{"id": "vintage_telephone_wall_clock", "pos": Vector3(2.0, 3.0, -6.85), "yaw": 0.0, "scale": 1.4},
	{"id": "marble_bust_01", "pos": Vector3(-3.6, 2.36, -6.4), "yaw": 15.0, "scale": 1.3},
	{"id": "ClassicNightstand_01", "pos": Vector3(-6.5, 0, -3.0), "yaw": 90.0, "scale": 1.4},
	{"id": "brass_candleholders", "pos": Vector3(-6.5, 0.98, -3.0), "yaw": 90.0, "scale": 0.9},
	{"id": "Rockingchair_01", "pos": Vector3(-6.0, 0, 0.5), "yaw": 70.0, "scale": 1.3},
	{"id": "potted_plant_01", "pos": Vector3(-6.4, 0, 3.8), "yaw": 0.0, "scale": 1.3},
	{"id": "Television_01", "pos": Vector3(6.4, 0.98, -3.0), "yaw": -90.0, "scale": 1.5},
	{"id": "ClassicNightstand_01", "pos": Vector3(6.5, 0, -3.0), "yaw": -90.0, "scale": 1.4},
	{"id": "metal_tool_chest", "pos": Vector3(6.3, 0, 0.2), "yaw": -90.0, "scale": 1.5},
	{"id": "drill_press_01", "pos": Vector3(6.2, 0, 2.6), "yaw": -90.0, "scale": 1.3},
	{"id": "wicker_basket_01", "pos": Vector3(6.2, 0, 4.4), "yaw": -60.0, "scale": 1.6},
	{"id": "boombox", "pos": Vector3(2.6, 0.0, -5.3), "yaw": 0.0, "scale": 1.0},
]


static func build_decor(parent: Node3D) -> int:
	var placed: int = 0
	for item: Dictionary in DECOR:
		var model: Node3D = Props.polyhaven(Ser.get_string(item, "id"))
		if model == null:
			continue
		var pos: Vector3 = item["pos"]
		var s: float = Ser.get_float(item, "scale", 1.0)
		model.position = pos
		model.rotation.y = deg_to_rad(Ser.get_float(item, "yaw"))
		model.scale = Vector3.ONE * s
		parent.add_child(model)
		placed += 1
	# Hai nguồn sáng ấm nhỏ cạnh nến và TV để góc phòng không chìm hẳn trong bóng tối.
	for p: Vector3 in [Vector3(-5.8, 1.6, -3.0), Vector3(5.6, 1.6, -3.0), Vector3(0.0, 2.2, -5.4)]:
		var l: OmniLight3D = OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 0.9
		l.omni_range = 5.0
		parent.add_child(l)
	return placed
