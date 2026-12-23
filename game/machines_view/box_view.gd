class_name BoxView
extends Node3D
## Vẽ máy Box kiểu máy đấm hội chợ: tủ sơn cũ, tay quay, đồng hồ áp suất, găng đấm trên pít-tông lò xo.
## Chỉ đọc `machine.public_view()`. Bấm tay quay (hoặc phím Space) phát `crank_clicked(fast)`.

signal crank_clicked(fast: bool)

const WHEEL_POS: Vector3 = Vector3(-0.6, 0.78, 0.3)
const GAUGE_POS: Vector3 = Vector3(0.6, 0.86, 0.3)
## Mặt tay quay và đồng hồ nghiêng về phía người nhìn cho dễ đọc.
const MOUNT_TILT: float = 0.55
const GLOVE_REST: float = 0.25
const GLOVE_OUT: float = 1.85
const COLOR_GLOVE: Color = Color(0.78, 0.08, 0.08)
const PAINT: Color = Color(0.09, 0.2, 0.17)
## Hết thang đồng hồ = ngưỡng nổ nhân số này.
const DIAL_SPAN: float = 1.6
const NEEDLE_LEFT: float = 1.05
const NEEDLE_RIGHT: float = -1.05

var _wheel: Node3D
var _handle: Node3D
var _needle: Node3D
var _lamp: MeshInstance3D
var _lamp_material: StandardMaterial3D
var _glove_pivot: Node3D
var _piston: Node3D
var _spring: Node3D
var _dial: Array[Label3D] = []
var _crank_body: StaticBody3D
var _ended: bool = false
var _tension: float = 0.0
var _crank_tween: Tween = null
var _punch_tween: Tween = null


func _ready() -> void:
	_build()


func is_built() -> bool:
	return _wheel != null


func _build() -> void:
	if is_built():
		return
	MachineParts.pedestal(self, 2.4, 1.6, PAINT)
	_build_cabinet()

	# Tay quay: bánh xe đồng quay quanh trục Z (hướng về camera), tay cầm gắn lệch tâm.
	var wheel_mount: Node3D = Node3D.new()
	wheel_mount.position = WHEEL_POS
	wheel_mount.rotation.x = -MOUNT_TILT
	add_child(wheel_mount)
	_wheel = Node3D.new()
	wheel_mount.add_child(_wheel)
	_add_wheel_details()
	_handle = MachineParts.lathe(_wheel, PackedVector2Array([
		Vector2(0.03, -0.08), Vector2(0.055, -0.07), Vector2(0.05, -0.03), Vector2(0.075, 0.03), Vector2(0.07, 0.075), Vector2(0, 0.1),
	]), Vector3(0.22, 0, 0.12), MachineParts.worn(Color(0.42, 0.07, 0.05), 0.0, 0.35, 0.0), 20, true)
	_handle.rotation.x = PI * 0.5
	_crank_body = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(0.7, 0.7, 0.4)
	shape.shape = box_shape
	_crank_body.add_child(shape)
	_crank_body.set_meta("crank", true)
	_wheel.add_child(_crank_body)

	# Đồng hồ áp suất.
	var gauge: Node3D = Node3D.new()
	gauge.position = GAUGE_POS
	gauge.rotation.x = -MOUNT_TILT
	add_child(gauge)
	_add_gauge_details(gauge)
	_needle = Node3D.new()
	_needle.position = Vector3(0, 0, 0.05)
	gauge.add_child(_needle)
	var needle_mesh_node: MeshInstance3D = MeshInstance3D.new()
	var needle_mesh: BoxMesh = BoxMesh.new()
	needle_mesh.size = Vector3(0.03, 0.28, 0.02)
	needle_mesh_node.mesh = needle_mesh
	needle_mesh_node.material_override = MachineParts.mat(Color(0.45, 0.03, 0.03), 0.0, 0.5)
	needle_mesh_node.position = Vector3(0, 0.12, 0)
	_needle.add_child(needle_mesh_node)
	_lamp = MeshInstance3D.new()
	var lamp_mesh: SphereMesh = SphereMesh.new()
	lamp_mesh.radius = 0.07
	lamp_mesh.height = 0.14
	_lamp.mesh = lamp_mesh
	_lamp_material = MachineParts.mat(Color(0.15, 0.4, 0.15), 0.0, 0.3)
	_lamp_material.emission_enabled = true
	_lamp.material_override = _lamp_material
	_lamp.position = Vector3(0, 0.5, 0.0)
	gauge.add_child(_lamp)
	MachineParts.cyl(gauge, 0.085, 0.05, Vector3(0, 0.435, 0), MachineParts.metal(MachineParts.BRASS, 0.35), 0.075, 20)

	# Găng đấm: bệ xoay hướng về người đang quay, pít-tông duỗi ra khi nổ.
	_glove_pivot = Node3D.new()
	_glove_pivot.position = Vector3(0, 0.88, -0.2)
	add_child(_glove_pivot)
	_piston = Node3D.new()
	_glove_pivot.add_child(_piston)
	_build_spring()
	_build_glove()
	_piston.position = Vector3(0, 0, -GLOVE_REST)
	_process(0.0)
	# Lúc chờ, găng chĩa vào người đang quay.
	_glove_pivot.rotation.y = PI
	apply_view({})


## Thân máy: tủ sắt sơn xanh rêu tróc gỉ, nẹp đồng, lưới thông gió, ống đồng dẫn hơi lên đồng hồ.
func _build_cabinet() -> void:
	var paint: ShaderMaterial = MachineParts.worn(PAINT, 0.25, 0.5, 0.75)
	var trim: ShaderMaterial = MachineParts.metal(MachineParts.BRASS, 0.35)
	var steel: ShaderMaterial = MachineParts.metal(MachineParts.STEEL, 0.4)
	var copper: ShaderMaterial = MachineParts.metal(Color(0.62, 0.3, 0.17), 0.35)
	MachineParts.box(self, Vector3(1.3, 0.44, 0.8), Vector3(0, 0.45, -0.22), paint)
	MachineParts.box(self, Vector3(1.36, 0.05, 0.86), Vector3(0, 0.69, -0.22), trim)
	MachineParts.box(self, Vector3(1.36, 0.05, 0.86), Vector3(0, 0.25, -0.22), trim)
	MachineParts.box(self, Vector3(0.62, 0.3, 0.02), Vector3(0, 0.47, 0.185), MachineParts.mat(Color(0.015, 0.015, 0.015), 0.0, 0.9))
	for k: int in 6:
		var slat: MeshInstance3D = MachineParts.box(self, Vector3(0.6, 0.045, 0.012), Vector3(0, 0.35 + 0.048 * float(k), 0.2), steel)
		slat.rotation.x = -0.6
	for sx: int in [-1, 1]:
		for y: float in [0.31, 0.63]:
			MachineParts.sphere(self, 0.022, Vector3(float(sx) * 0.38, y, 0.18), trim)
	MachineParts.corner_bolts(self, 1.3, 0.8, 0.725, 0.06, 0.03)
	# Mâm xoay của găng.
	MachineParts.cyl(self, 0.24, 0.05, Vector3(0, 0.735, -0.2), steel, 0.22, 32)
	MachineParts.cyl(self, 0.09, 0.12, Vector3(0, 0.81, -0.2), trim, 0.07, 24)
	# Trụ đỡ tay quay và đồng hồ.
	var post: PackedVector2Array = PackedVector2Array([Vector2(0.11, 0), Vector2(0.11, 0.03), Vector2(0.06, 0.07), Vector2(0.05, 0.3), Vector2(0.065, 0.33), Vector2(0.05, 0.36), Vector2(0.05, 0.56)])
	MachineParts.lathe(self, post, Vector3(WHEEL_POS.x, 0.23, WHEEL_POS.z - 0.07), steel, 20)
	MachineParts.lathe(self, post, Vector3(GAUGE_POS.x, 0.23, GAUGE_POS.z - 0.07), steel, 20)
	var pipe: Array[Vector3] = [Vector3(0.65, 0.4, -0.35), Vector3(0.95, 0.4, -0.35), Vector3(0.95, 0.95, -0.2), Vector3(GAUGE_POS.x + 0.1, 0.95, GAUGE_POS.z - 0.14)]
	for k: int in 3:
		MachineParts.beam(self, pipe[k], pipe[k + 1], 0.028, copper)
		MachineParts.sphere(self, 0.042, pipe[k], trim)


## Vô lăng gang: vành tròn sơn đỏ, sáu nan hoa, moay-ơ đồng.
func _add_wheel_details() -> void:
	var red: ShaderMaterial = MachineParts.worn(Color(0.42, 0.06, 0.05), 0.35, 0.4, 0.45)
	var brass: ShaderMaterial = MachineParts.metal(MachineParts.BRASS, 0.3)
	MachineParts.ring(_wheel, 0.265, 0.335, Vector3.ZERO, red).rotation.x = PI * 0.5
	for k: int in 6:
		var angle: float = TAU * float(k) / 6.0
		MachineParts.beam(_wheel, Vector3.ZERO, Vector3(cos(angle), sin(angle), 0) * 0.3, 0.022, red)
	MachineParts.cyl(_wheel, 0.085, 0.12, Vector3(0, 0, 0.02), brass, 0.06, 24).rotation.x = PI * 0.5
	MachineParts.cyl(_wheel, 0.028, 0.1, Vector3(0.22, 0, 0.05), brass, -1.0, 12).rotation.x = PI * 0.5


## Mặt đồng hồ: vành đồng, vạch chia, số, vùng nguy hiểm tô đỏ, mặt kính.
func _add_gauge_details(gauge: Node3D) -> void:
	MachineParts.lathe(gauge, PackedVector2Array([
		Vector2(0, -0.09), Vector2(0.3, -0.09), Vector2(0.38, -0.03), Vector2(0.4, 0.02), Vector2(0.39, 0.06), Vector2(0.36, 0.075), Vector2(0.335, 0.05), Vector2(0.335, 0.02),
	]), Vector3.ZERO, MachineParts.metal(MachineParts.BRASS, 0.3), 40).rotation.x = PI * 0.5
	MachineParts.cyl(gauge, 0.34, 0.03, Vector3(0, 0, 0.012), MachineParts.mat(Color(0.74, 0.69, 0.56), 0.0, 0.7), -1.0, 40).rotation.x = PI * 0.5
	var ink: StandardMaterial3D = MachineParts.mat(Color(0.06, 0.05, 0.04), 0.0, 0.8)
	var safe: StandardMaterial3D = MachineParts.mat(Color(0.16, 0.34, 0.16), 0.0, 0.7)
	var hot: StandardMaterial3D = MachineParts.mat(Color(0.62, 0.05, 0.04), 0.0, 0.6)
	for k: int in 41:
		var t: float = float(k) / 40.0
		var a: float = lerpf(NEEDLE_LEFT, NEEDLE_RIGHT, t)
		var out: Vector3 = Vector3(-sin(a), cos(a), 0)
		MachineParts.box(gauge, Vector3(0.018, 0.022, 0.004), out * 0.305 + Vector3(0, 0, 0.029), hot if t * DIAL_SPAN >= 1.0 else safe).rotation.z = a
		if k % 5 == 0:
			var major: bool = k % 10 == 0
			MachineParts.box(gauge, Vector3(0.014 if major else 0.008, 0.05 if major else 0.03, 0.004), out * 0.272 + Vector3(0, 0, 0.03), ink).rotation.z = a
			if major:
				var number: Label3D = Label3D.new()
				number.font_size = 40
				number.pixel_size = 0.0017
				number.modulate = Color(0.06, 0.05, 0.04)
				number.outline_size = 0
				number.position = out * 0.205 + Vector3(0, 0, 0.032)
				gauge.add_child(number)
				_dial.append(number)
	var glass: StandardMaterial3D = MachineParts.mat(Color(0.8, 0.9, 0.95, 0.07), 0.0, 0.08)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	MachineParts.cyl(gauge, 0.335, 0.01, Vector3(0, 0, 0.068), glass, -1.0, 40).rotation.x = PI * 0.5


## Cần đẩy quấn lò xo: dài 1 đơn vị theo trục Y, `_process` kéo giãn theo găng.
func _build_spring() -> void:
	_spring = Node3D.new()
	_spring.rotation.x = -PI * 0.5
	_glove_pivot.add_child(_spring)
	var steel: ShaderMaterial = MachineParts.worn(Color(0.6, 0.6, 0.62), 0.85, 0.3, 0.0)
	MachineParts.cyl(_spring, 0.035, 1.0, Vector3(0, 0.5, 0), steel, -1.0, 14)
	for k: int in 14:
		MachineParts.ring(_spring, 0.062, 0.088, Vector3(0, (float(k) + 0.5) / 14.0, 0), steel).rotation.x = 0.12


## Găng đấm bốc da đỏ: thân phồng, ngón cái, đường chỉ, cổ găng trắng.
func _build_glove() -> void:
	var leather: ShaderMaterial = MachineParts.worn(COLOR_GLOVE.darkened(0.25), 0.0, 0.32, 0.0)
	leather.set_shader_parameter("bare", Color(0.75, 0.3, 0.22))
	var cloth: ShaderMaterial = MachineParts.worn(Color(0.72, 0.68, 0.58), 0.0, 0.9, 0.0)
	var fist: MeshInstance3D = MachineParts.lathe(_piston, PackedVector2Array([
		Vector2(0.1, 0), Vector2(0.115, 0.06), Vector2(0.17, 0.14), Vector2(0.195, 0.24), Vector2(0.18, 0.34), Vector2(0.12, 0.41), Vector2(0, 0.435),
	]), Vector3.ZERO, leather, 32, true)
	fist.rotation.x = -PI * 0.5
	fist.scale.z = 0.88
	var thumb: MeshInstance3D = MachineParts.lathe(_piston, PackedVector2Array([
		Vector2(0, -0.13), Vector2(0.05, -0.1), Vector2(0.068, 0), Vector2(0.06, 0.08), Vector2(0, 0.13),
	]), Vector3(0.16, 0.05, -0.2), leather, 20, true)
	thumb.rotation = Vector3(-PI * 0.5, -0.35, 0)
	MachineParts.ring(_piston, 0.108, 0.13, Vector3(0, 0, -0.055), leather).rotation.x = PI * 0.5
	var cuff: MeshInstance3D = MachineParts.lathe(_piston, PackedVector2Array([
		Vector2(0, -0.1), Vector2(0.13, -0.1), Vector2(0.135, -0.08), Vector2(0.115, 0.03), Vector2(0.1, 0.05),
	]), Vector3.ZERO, cloth, 28)
	cuff.rotation.x = -PI * 0.5


func _process(_delta: float) -> void:
	_spring.scale.y = maxf(glove_extension(), 0.01)


## `view` = machine.public_view().
func apply_view(view: Dictionary) -> void:
	if not is_built():
		return
	_tension = Ser.get_float(view, "tension")
	var threshold: float = maxf(Ser.get_float(view, "threshold", 40.0), 1.0)
	var ratio: float = clampf(_tension / (threshold * DIAL_SPAN), 0.0, 1.0)
	_needle.rotation.z = lerpf(NEEDLE_LEFT, NEEDLE_RIGHT, ratio)
	for k: int in _dial.size():
		_dial[k].text = str(roundi(threshold * DIAL_SPAN * float(k) / float(_dial.size() - 1)))
	var danger: bool = _tension >= threshold
	_lamp_material.albedo_color = Color(0.9, 0.1, 0.08) if danger else Color(0.15, 0.45, 0.15)
	_lamp_material.emission = Color(1.0, 0.15, 0.1) if danger else Color(0.1, 0.5, 0.1)
	_lamp_material.emission_energy_multiplier = 1.6
	var ended: bool = Ser.get_bool(view, "ended")
	if not ended and _ended:
		retract()
	_ended = ended


func tension_shown() -> float:
	return _tension


func is_punching() -> bool:
	return _punch_tween != null and _punch_tween.is_running()


## Một lần quay: bánh xe xoay một phần tư vòng (nhanh nếu quay bằng chuột phải).
func animate_crank(fast: bool) -> void:
	if not is_built():
		return
	if _crank_tween != null:
		_crank_tween.kill()
	var target: float = _wheel.rotation.z - PI * 0.5
	if not is_inside_tree():
		_wheel.rotation.z = target
		return
	_crank_tween = create_tween()
	_crank_tween.tween_property(_wheel, "rotation:z", target, 0.07 if fast else 0.2)


func wheel_angle() -> float:
	return _wheel.rotation.z if is_built() else 0.0


## Găng bật ra theo hướng `world_direction` (từ máy tới người bị đấm).
func punch(world_direction: Vector3) -> void:
	if not is_built():
		return
	var flat: Vector3 = Vector3(world_direction.x, 0.0, world_direction.z)
	if flat.length() > 0.01:
		var local: Vector3 = global_transform.basis.inverse() * flat
		_glove_pivot.rotation.y = atan2(-local.x, -local.z)
	if _punch_tween != null:
		_punch_tween.kill()
	if not is_inside_tree():
		_piston.position.z = -GLOVE_OUT
		return
	_punch_tween = create_tween()
	_punch_tween.tween_property(_piston, "position:z", -GLOVE_OUT, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Tự thu về: vòng mới có thể bắt đầu ngay trong cùng một bước nên không chờ `ended` được.
	_punch_tween.tween_interval(0.8)
	_punch_tween.tween_property(_piston, "position:z", -GLOVE_REST, 0.7)


func retract() -> void:
	if not is_built():
		return
	if _punch_tween != null:
		_punch_tween.kill()
	if not is_inside_tree():
		_piston.position.z = -GLOVE_REST
		return
	_punch_tween = create_tween()
	_punch_tween.tween_property(_piston, "position:z", -GLOVE_REST, 0.7)


func glove_extension() -> float:
	return -_piston.position.z if is_built() else 0.0


## Núm tay quay để tay nhân vật nắm.
func handle_node() -> Node3D:
	return _handle


## true nếu tia chuột trúng tay quay.
func crank_hit_at(camera: Camera3D, screen_pos: Vector2) -> bool:
	if not is_built() or not is_inside_tree():
		return false
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var target: Vector3 = origin + camera.project_ray_normal(screen_pos) * 60.0
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Variant = hit.get("collider")
	if collider is Node:
		var node: Node = collider
		var flag: Variant = node.get_meta("crank", false)
		if flag is bool:
			var is_crank: bool = flag
			return is_crank
	return false


## Gọi khi người chơi quay (chuột hoặc phím hoặc test).
func click_crank(fast: bool = false) -> void:
	crank_clicked.emit(fast)
