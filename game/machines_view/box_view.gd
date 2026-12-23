class_name BoxView
extends Node3D
## Vẽ máy Box bằng khối cơ bản: đế, tay quay, đồng hồ áp suất, găng đấm trên pít-tông lò xo.
## Chỉ đọc `machine.public_view()`. Bấm tay quay (hoặc phím Space) phát `crank_clicked(fast)`.

signal crank_clicked(fast: bool)

const WHEEL_POS: Vector3 = Vector3(-0.6, 0.78, 0.3)
const GAUGE_POS: Vector3 = Vector3(0.6, 0.86, 0.3)
## Mặt tay quay và đồng hồ nghiêng về phía người nhìn cho dễ đọc.
const MOUNT_TILT: float = 0.55
const GLOVE_REST: float = 0.25
const GLOVE_OUT: float = 1.85
const COLOR_BASE: Color = Color(0.22, 0.21, 0.23)
const COLOR_BRASS: Color = Color(0.72, 0.55, 0.22)
const COLOR_GLOVE: Color = Color(0.78, 0.08, 0.08)
const COLOR_CUFF: Color = Color(0.9, 0.88, 0.8)
const NEEDLE_LEFT: float = 1.05
const NEEDLE_RIGHT: float = -1.05

var _wheel: Node3D
var _handle: Node3D
var _needle: Node3D
var _lamp: MeshInstance3D
var _lamp_material: StandardMaterial3D
var _glove_pivot: Node3D
var _piston: Node3D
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
	MachineParts.pedestal(self, 2.4, 1.6)
	_build_cabinet()

	# Tay quay: bánh xe đồng quay quanh trục Z (hướng về camera), tay cầm gắn lệch tâm.
	var wheel_mount: Node3D = Node3D.new()
	wheel_mount.position = WHEEL_POS
	wheel_mount.rotation.x = -MOUNT_TILT
	add_child(wheel_mount)
	_wheel = Node3D.new()
	wheel_mount.add_child(_wheel)
	var disc: MeshInstance3D = MeshInstance3D.new()
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.32
	cylinder.bottom_radius = 0.32
	cylinder.height = 0.08
	disc.mesh = cylinder
	disc.material_override = _solid(COLOR_BRASS, 0.35)
	disc.rotation.x = PI * 0.5
	_wheel.add_child(disc)
	_add_wheel_details()
	var handle: MeshInstance3D = MeshInstance3D.new()
	var handle_mesh: SphereMesh = SphereMesh.new()
	handle_mesh.radius = 0.09
	handle_mesh.height = 0.18
	handle.mesh = handle_mesh
	handle.material_override = _solid(Color(0.55, 0.12, 0.1))
	handle.position = Vector3(0.22, 0, 0.12)
	_wheel.add_child(handle)
	_handle = handle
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
	var face: MeshInstance3D = MeshInstance3D.new()
	var face_mesh: CylinderMesh = CylinderMesh.new()
	face_mesh.top_radius = 0.34
	face_mesh.bottom_radius = 0.34
	face_mesh.height = 0.06
	face.mesh = face_mesh
	face.material_override = _solid(Color(0.9, 0.88, 0.8))
	face.rotation.x = PI * 0.5
	gauge.add_child(face)
	_add_gauge_details(gauge)
	_needle = Node3D.new()
	_needle.position = Vector3(0, 0, 0.05)
	gauge.add_child(_needle)
	var needle_mesh_node: MeshInstance3D = MeshInstance3D.new()
	var needle_mesh: BoxMesh = BoxMesh.new()
	needle_mesh.size = Vector3(0.03, 0.28, 0.02)
	needle_mesh_node.mesh = needle_mesh
	needle_mesh_node.material_override = _solid(Color(0.7, 0.05, 0.05))
	needle_mesh_node.position = Vector3(0, 0.12, 0)
	_needle.add_child(needle_mesh_node)
	for k: int in 7:
		var tick: MeshInstance3D = MeshInstance3D.new()
		var tick_mesh: BoxMesh = BoxMesh.new()
		tick_mesh.size = Vector3(0.025, 0.07, 0.02)
		tick.mesh = tick_mesh
		tick.material_override = _solid(Color(0.1, 0.1, 0.1))
		var a: float = lerpf(NEEDLE_LEFT, NEEDLE_RIGHT, float(k) / 6.0)
		tick.position = Vector3(-sin(a) * 0.27, cos(a) * 0.27, 0.04)
		tick.rotation.z = a
		gauge.add_child(tick)
	_lamp = MeshInstance3D.new()
	var lamp_mesh: SphereMesh = SphereMesh.new()
	lamp_mesh.radius = 0.07
	lamp_mesh.height = 0.14
	_lamp.mesh = lamp_mesh
	_lamp_material = _solid(Color(0.15, 0.4, 0.15))
	_lamp_material.emission_enabled = true
	_lamp.material_override = _lamp_material
	_lamp.position = Vector3(0, 0.5, 0.0)
	gauge.add_child(_lamp)

	# Găng đấm: bệ xoay hướng về người đang quay, pít-tông duỗi ra khi nổ.
	_glove_pivot = Node3D.new()
	_glove_pivot.position = Vector3(0, 0.78, -0.2)
	add_child(_glove_pivot)
	_piston = Node3D.new()
	_glove_pivot.add_child(_piston)
	var rod: MeshInstance3D = MeshInstance3D.new()
	var rod_mesh: CylinderMesh = CylinderMesh.new()
	rod_mesh.top_radius = 0.05
	rod_mesh.bottom_radius = 0.05
	rod_mesh.height = 1.0
	rod.mesh = rod_mesh
	rod.material_override = _solid(Color(0.6, 0.6, 0.64), 0.3)
	rod.rotation.x = PI * 0.5
	rod.position = Vector3(0, 0, 0.5)
	_piston.add_child(rod)
	var cuff: MeshInstance3D = MeshInstance3D.new()
	var cuff_mesh: CylinderMesh = CylinderMesh.new()
	cuff_mesh.top_radius = 0.11
	cuff_mesh.bottom_radius = 0.11
	cuff_mesh.height = 0.12
	cuff.mesh = cuff_mesh
	cuff.material_override = _solid(COLOR_CUFF)
	cuff.rotation.x = PI * 0.5
	cuff.position = Vector3(0, 0, -0.02)
	_piston.add_child(cuff)
	var glove: MeshInstance3D = MeshInstance3D.new()
	var glove_mesh: SphereMesh = SphereMesh.new()
	glove_mesh.radius = 0.2
	glove_mesh.height = 0.36
	glove.mesh = glove_mesh
	glove.material_override = MachineParts.mat(COLOR_GLOVE, 0.1, 0.35)
	glove.position = Vector3(0, 0, -0.2)
	_piston.add_child(glove)
	_add_fingers()
	_piston.position = Vector3(0, 0, -GLOVE_REST)
	_glove_pivot.rotation.y = 0.0
	apply_view({})


## Thân máy: tủ thép có viền đồng, khe thông gió, bu-lông, ống dẫn.
func _build_cabinet() -> void:
	var steel: StandardMaterial3D = MachineParts.metal(Color(0.24, 0.24, 0.27), 0.5)
	var trim: StandardMaterial3D = MachineParts.metal(MachineParts.BRASS, 0.35)
	MachineParts.box(self, Vector3(1.3, 0.62, 0.8), Vector3(0, 0.55, -0.22), steel)
	MachineParts.box(self, Vector3(1.36, 0.04, 0.86), Vector3(0, 0.88, -0.22), trim)
	MachineParts.box(self, Vector3(1.36, 0.04, 0.86), Vector3(0, 0.24, -0.22), trim)
	for k: int in 5:
		MachineParts.box(self, Vector3(0.7, 0.02, 0.02), Vector3(0, 0.38 + 0.09 * float(k), 0.185), MachineParts.mat(Color(0.03, 0.03, 0.03), 0.0, 0.9))
	MachineParts.corner_bolts(self, 1.3, 0.8, 0.905, 0.06, 0.03)
	for sx: int in [-1, 1]:
		MachineParts.cyl(self, 0.05, 0.5, Vector3(float(sx) * 0.55, 0.6, -0.68), MachineParts.metal(MachineParts.RUST, 0.6), -1.0, 12)
	# Trụ đỡ tay quay và đồng hồ.
	MachineParts.cyl(self, 0.06, 0.55, Vector3(WHEEL_POS.x, 0.5, WHEEL_POS.z - 0.05), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 12)
	MachineParts.cyl(self, 0.06, 0.6, Vector3(GAUGE_POS.x, 0.53, GAUGE_POS.z - 0.05), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 12)


## Nan hoa và vành bánh xe quay.
func _add_wheel_details() -> void:
	var brass: StandardMaterial3D = MachineParts.metal(MachineParts.BRASS, 0.3)
	for k: int in 4:
		var spoke: MeshInstance3D = MachineParts.box(_wheel, Vector3(0.62, 0.05, 0.03), Vector3.ZERO, brass)
		spoke.position.z = 0.05
		spoke.rotation.z = PI * 0.25 * float(k)
	MachineParts.cyl(_wheel, 0.09, 0.14, Vector3(0, 0, 0.08), MachineParts.metal(MachineParts.DARK_STEEL, 0.4), -1.0, 16).rotation.x = PI * 0.5


## Viền đồng và mặt kính cho đồng hồ.
func _add_gauge_details(gauge: Node3D) -> void:
	var bezel: MeshInstance3D = MachineParts.cyl(gauge, 0.4, 0.07, Vector3(0, 0, -0.01), MachineParts.metal(MachineParts.BRASS, 0.3), -1.0, 32)
	bezel.rotation.x = PI * 0.5
	var glass: MeshInstance3D = MachineParts.cyl(gauge, 0.335, 0.01, Vector3(0, 0, 0.075), MachineParts.mat(Color(0.7, 0.85, 0.9, 0.12), 0.0, 0.1), -1.0, 32)
	glass.rotation.x = PI * 0.5
	var glass_mat: StandardMaterial3D = glass.material_override as StandardMaterial3D
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


## Bốn ngón và ngón cái cho găng.
func _add_fingers() -> void:
	var red: StandardMaterial3D = MachineParts.mat(COLOR_GLOVE, 0.1, 0.35)
	for k: int in 4:
		var x: float = (float(k) - 1.5) * 0.075
		MachineParts.sphere(_piston, 0.058, Vector3(x, 0.02, -0.4), red)
	MachineParts.sphere(_piston, 0.065, Vector3(0.17, -0.05, -0.27), red)


func _add_box(size: Vector3, pos: Vector3, color: Color) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = _solid(color)
	m.position = pos
	add_child(m)


func _solid(color: Color, rough: float = 0.7) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


## `view` = machine.public_view().
func apply_view(view: Dictionary) -> void:
	if not is_built():
		return
	_tension = Ser.get_float(view, "tension")
	var threshold: float = maxf(Ser.get_float(view, "threshold", 40.0), 1.0)
	var ratio: float = clampf(_tension / (threshold * 1.6), 0.0, 1.0)
	_needle.rotation.z = lerpf(NEEDLE_LEFT, NEEDLE_RIGHT, ratio)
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
