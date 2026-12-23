class_name Atmosphere
extends RefCounted
## Không khí cho cảnh bàn: hiệu ứng hậu kỳ (glow, sương, SSAO), căn phòng (sàn gỗ, tường ốp, xà), đèn treo, hạt bụi, vignette.
## Chỉ vẽ, không đụng luật chơi.

const CEILING_Y: float = 5.0
## Tường trong nhà cách tâm bàn (m).
const HALF_ROOM: float = 8.0
const WAINSCOT: float = 1.25
const MOON: Color = Color(0.42, 0.58, 0.95)


## Căn phòng có bàn tròn và đèn, dùng chung cho bàn chơi và trang chủ. Trả đèn trên bàn để cảnh cho nó chập chờn.
static func build_stage(parent: Node3D) -> RoomLamp:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.03, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.36, 0.44)
	env.ambient_light_energy = 0.7
	configure(env)
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)

	var lamp: RoomLamp = RoomLamp.new()
	lamp.position = Vector3(0, CEILING_Y, 0)
	parent.add_child(lamp)

	build_room(parent)
	build_dust(parent)
	var table_model: Node3D = Props.load_model(Props.TABLE)
	if table_model != null:
		table_model.scale = Vector3(1.25, 0.85, 1.25)
		parent.add_child(table_model)
	else:
		MachineParts.cyl(parent, 0.875, 0.1, Vector3(0, 0.72, 0), MachineParts.mat(Color(0.36, 0.24, 0.15), 0.0, 0.85))
		_box(parent, Vector3(0.5, 0.7, 0.5), Vector3(0, 0.35, 0), MachineParts.mat(Color(0.25, 0.16, 0.1), 0.0, 0.85))
	# Hai đèn lồng trên sàn (mô hình CC0); thiếu file thì bỏ qua.
	for x: float in [-1.0, 1.0]:
		var lantern: Node3D = Props.load_model(Props.LANTERN)
		if lantern != null:
			lantern.position = Vector3(x, 0.0, -2.3)
			lantern.scale = Vector3(3.0, 3.0, 3.0)
			parent.add_child(lantern)
	return lamp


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


static func _shader_material(id: String, params: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://game/shaders/%s.gdshader" % id)
	for key: String in params:
		m.set_shader_parameter(key, params[key])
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


## Sàn ván, tường giấy dán trên ván ốp, xà trần, thảm dưới bàn, cửa sổ có trăng.
static func build_room(parent: Node3D) -> void:
	var wood: ShaderMaterial = _shader_material("wood", {"tint": Color(0.15, 0.08, 0.05), "plank_width": 0.24, "plank_length": 9.0, "gloss": 0.45})
	var trim: StandardMaterial3D = MachineParts.mat(Color(0.13, 0.07, 0.045), 0.0, 0.55)
	var paper: ShaderMaterial = _shader_material("wallpaper", {})
	_box(parent, Vector3(16, 0.2, 16), Vector3(0, -0.1, 0), _shader_material("wood", {"tint": Color(0.27, 0.155, 0.09)}))
	_box(parent, Vector3(4.6, 0.02, 4.0), Vector3(0, 0.01, 0), _shader_material("rug", {}))
	for turn: int in 4:
		var wall: Node3D = Node3D.new()
		wall.rotation.y = PI * 0.5 * float(turn)
		parent.add_child(wall)
		_box(wall, Vector3(16, 5, 0.3), Vector3(0, 2.5, -HALF_ROOM), paper)
		_box(wall, Vector3(16, WAINSCOT, 0.1), Vector3(0, WAINSCOT * 0.5, -HALF_ROOM + 0.18), wood)
		for rail: Vector3 in [Vector3(0.09, 0.18, WAINSCOT), Vector3(0.28, 0.16, 0.14), Vector3(0.22, 0.2, 4.85)]:
			_box(wall, Vector3(16, rail.x, rail.y), Vector3(0, rail.z, -HALF_ROOM + 0.2), trim)
	_box(parent, Vector3(16, 0.2, 16), Vector3(0, CEILING_Y + 0.1, 0), MachineParts.mat(Color(0.05, 0.04, 0.04), 0.0, 0.95))
	for z: float in [-4.0, 0.0, 4.0]:
		_box(parent, Vector3(16, 0.3, 0.35), Vector3(0, CEILING_Y - 0.1, z), trim)
	# Chụp căn phòng một lần để kim loại có cái mà phản chiếu.
	var probe: ReflectionProbe = ReflectionProbe.new()
	probe.position = Vector3(0, 2.4, 0)
	probe.size = Vector3(16, 5.2, 16)
	probe.interior = true
	parent.add_child(probe)
	_build_window(parent, Vector3(-1.75, 2.55, -HALF_ROOM + 0.17), trim)
	build_decor(parent)


## Cửa sổ trên tường sau: kính xanh lạnh và ánh trăng hắt vào lưng những người ngồi quanh bàn.
static func _build_window(parent: Node3D, at: Vector3, frame: Material) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = at
	parent.add_child(holder)
	_box(holder, Vector3(1.3, 1.9, 0.02), Vector3.ZERO, MachineParts.mat(MOON.darkened(0.55), 0.0, 0.2, 1.2))
	for x: float in [-0.68, 0.0, 0.68]:
		_box(holder, Vector3(0.05 if x == 0.0 else 0.12, 2.0, 0.08), Vector3(x, 0, 0.03), frame)
	for y: float in [-0.98, -0.3, 0.35, 0.98]:
		_box(holder, Vector3(1.48, 0.12 if absf(y) > 0.9 else 0.05, 0.08), Vector3(0, y, 0.03), frame)
	var cloth: StandardMaterial3D = MachineParts.mat(Color(0.2, 0.03, 0.035), 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		for fold: int in 4:
			MachineParts.cyl(holder, 0.055, 2.3, Vector3(side * (0.72 + 0.085 * float(fold)), -0.05, 0.12 + 0.03 * float(fold % 2)), cloth, -1.0, 10)
	MachineParts.cyl(holder, 0.025, 2.3, Vector3(0, 1.13, 0.14), MachineParts.metal(MachineParts.BRASS, 0.4), -1.0, 10).rotation.z = PI * 0.5
	var moon: SpotLight3D = SpotLight3D.new()
	moon.light_color = MOON
	moon.light_energy = 4.0
	moon.spot_range = 13.0
	moon.spot_angle = 32.0
	parent.add_child(moon)
	moon.look_at_from_position(at + Vector3(0, 0.3, 0.3), Vector3(0.2, 0.6, 0.4))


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
	mesh.radius = 0.004
	mesh.height = 0.008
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
	{"id": "old_military_crate", "pos": Vector3(5.6, 0, -6.6), "yaw": 0.0, "scale": 1.0},
	{"id": "old_military_crate", "pos": Vector3(5.5, 0.3, -6.6), "yaw": 7.0, "scale": 1.0},
	{"id": "boombox", "pos": Vector3(5.2, 0.6, -6.5), "yaw": -12.0, "scale": 1.0},
	{"id": "bench_vice_01", "pos": Vector3(6.1, 0.76, -6.6), "yaw": 20.0, "scale": 1.6},
	# Gốc của mô hình này lệch khỏi thân máy 4 m theo Z.
	{"id": "old_military_compressor", "pos": Vector3(7.5, 0, 2.5), "yaw": 0.0, "scale": 1.0},
]


## Mặt trên các tầng của kệ sách (mét, trước khi phóng to).
const SHELVES: Array[float] = [0.1, 0.38, 0.66, 0.95, 1.27, 1.65]


## Sách cũ xếp trên kệ, gộp một lần vẽ. Mầm cố định nên lần nào cũng giống nhau.
static func _fill_shelf(parent: Node3D, at: Vector3, size: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var places: Array[Transform3D] = []
	for y: float in SHELVES:
		var x: float = -0.58
		while x < 0.5:
			if rng.randf() < 0.12:
				x += rng.randf_range(0.06, 0.2)
				continue
			var book: Vector3 = Vector3(rng.randf_range(0.025, 0.06), rng.randf_range(0.15, 0.23), rng.randf_range(0.14, 0.2))
			var lean: float = rng.randf_range(-0.14, 0.0) if rng.randf() < 0.2 else 0.0
			var basis: Basis = Basis(Vector3.BACK, lean) * Basis.from_scale(book)
			places.append(Transform3D(basis.scaled(Vector3.ONE * size), at + Vector3(x + book.x * 0.5, y + book.y * 0.5, 0.06) * size))
			x += book.x + 0.004 + absf(lean) * book.y
	var mesh: BoxMesh = BoxMesh.new()
	var cover: StandardMaterial3D = MachineParts.mat(Color.WHITE, 0.0, 0.8)
	cover.vertex_color_use_as_albedo = true
	cover.vertex_color_is_srgb = true
	mesh.material = cover
	var books: MultiMesh = MultiMesh.new()
	books.transform_format = MultiMesh.TRANSFORM_3D
	books.use_colors = true
	books.mesh = mesh
	books.instance_count = places.size()
	for i: int in places.size():
		books.set_instance_transform(i, places[i])
		books.set_instance_color(i, Color.from_hsv(fposmod(rng.randf_range(-0.06, 0.13) + (0.45 if rng.randf() < 0.25 else 0.0), 1.0), rng.randf_range(0.4, 0.75), rng.randf_range(0.12, 0.42)))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = books
	parent.add_child(node)


static func build_decor(parent: Node3D) -> int:
	var placed: int = 0
	_fill_shelf(parent, Vector3(0.2, 0, -6.6), 1.3)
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
		l.light_energy = 2.2
		l.omni_range = 6.5
		parent.add_child(l)
	return placed
