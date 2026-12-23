class_name DollView
extends Node3D
## Vẽ máy Doll: búp bê sứ trên bệ xoay. Quay lưng = ĐÈN XANH (được bấm), quay mặt mắt đỏ = ĐÈN ĐỎ.
## Chỉ đọc `machine.public_view()`. Bấm nút lớn phía trước (hoặc Space) phát `step_clicked`.

signal step_clicked

const TURN_SECONDS: float = 0.22
const COLOR_GREEN: Color = Color(0.15, 0.9, 0.3)
const COLOR_RED: Color = Color(1.0, 0.1, 0.08)
const COLOR_PORCELAIN: Color = Color(0.93, 0.89, 0.82)
const MODEL_SCALE: float = 0.62
const EYE_HEIGHT: float = 1.02
const EYE_FRONT: float = 0.08

var _pivot: Node3D
var _body: Node3D
var _model_doll: Node3D = null
var _eye_mat: StandardMaterial3D
var _lamp_green: StandardMaterial3D
var _lamp_red: StandardMaterial3D
var _button: MeshInstance3D
var _steps: Array[StandardMaterial3D] = []
var _phase: String = "green"
var _progress: int = 0
var _turn_tween: Tween = null
var _flash_tween: Tween = null


func is_built() -> bool:
	return _pivot != null


func _ready() -> void:
	_build(6)


func _build(step_count: int) -> void:
	for child: Node in get_children():
		child.queue_free()
	_steps.clear()
	var top: float = MachineParts.pedestal(self, 2.2, 1.5)
	var porcelain: StandardMaterial3D = MachineParts.mat(COLOR_PORCELAIN, 0.0, 0.3)
	var dress: StandardMaterial3D = MachineParts.mat(Color(0.45, 0.04, 0.07), 0.0, 0.8)
	var dark: StandardMaterial3D = MachineParts.mat(Color(0.06, 0.04, 0.04), 0.0, 0.9)
	# Bệ xoay.
	MachineParts.cyl(self, 0.5, 0.1, Vector3(0, top + 0.05, -0.2), MachineParts.metal(MachineParts.BRASS, 0.35))
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, top + 0.1, -0.2)
	add_child(_pivot)
	_body = Node3D.new()
	_pivot.add_child(_body)
	# Thân búp bê: váy, thân, tay, cổ, đầu. Mặt hướng +Z (về phía người ngồi trước máy).
	MachineParts.cyl(_body, 0.42, 0.55, Vector3(0, 0.28, 0), dress, 0.16, 28)
	MachineParts.cyl(_body, 0.17, 0.32, Vector3(0, 0.7, 0), dress, 0.12, 20)
	MachineParts.cyl(_body, 0.05, 0.3, Vector3(-0.25, 0.68, 0.03), porcelain, -1.0, 10).rotation.z = 0.5
	MachineParts.cyl(_body, 0.05, 0.3, Vector3(0.25, 0.68, 0.03), porcelain, -1.0, 10).rotation.z = -0.5
	MachineParts.cyl(_body, 0.06, 0.1, Vector3(0, 0.9, 0), porcelain, -1.0, 12)
	MachineParts.sphere(_body, 0.23, Vector3(0, 1.1, 0), porcelain)
	# Tóc phía sau đầu: khi búp bê quay lưng chỉ thấy tóc.
	var hair: MeshInstance3D = MachineParts.sphere(_body, 0.245, Vector3(0, 1.12, -0.04), dark)
	hair.scale = Vector3(1.0, 1.0, 0.8)
	# Mặt: mắt đỏ phát sáng, má hồng, miệng.
	_eye_mat = MachineParts.mat(Color(0.25, 0.02, 0.02), 0.0, 0.3, 0.0)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = COLOR_RED
	_eye_mat.emission_energy_multiplier = 0.0
	for sx: int in [-1, 1]:
		MachineParts.sphere(_body, 0.042, Vector3(float(sx) * 0.09, 1.14, 0.205), _eye_mat)
		MachineParts.sphere(_body, 0.04, Vector3(float(sx) * 0.15, 1.06, 0.18), MachineParts.mat(Color(0.9, 0.5, 0.5), 0.0, 0.6))
	MachineParts.box(_body, Vector3(0.1, 0.015, 0.02), Vector3(0, 1.03, 0.222), MachineParts.mat(Color(0.5, 0.05, 0.08), 0.0, 0.5))
	_attach_model_doll(porcelain)
	# Nút bước to phía trước + đế.
	MachineParts.cyl(self, 0.34, 0.06, Vector3(0, top + 0.03, 0.46), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 28)
	_button = MachineParts.cyl(self, 0.27, 0.16, Vector3(0, top + 0.12, 0.46), MachineParts.mat(Color(0.8, 0.12, 0.1), 0.3, 0.3, 0.6), 0.24, 28)
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta("doll_button", true)
	body.position = Vector3(0, top + 0.12, 0.46)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(0.6, 0.3, 0.6)
	shape.shape = box_shape
	body.add_child(shape)
	add_child(body)
	# Hai đèn tín hiệu hai bên và hàng đèn tiến độ.
	_lamp_green = MachineParts.mat(COLOR_GREEN, 0.0, 0.3, 0.2)
	_lamp_red = MachineParts.mat(COLOR_RED, 0.0, 0.3, 0.2)
	for side: int in [-1, 1]:
		var x: float = float(side) * 0.85
		MachineParts.cyl(self, 0.11, 0.7, Vector3(x, top + 0.35, -0.25), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 14)
		MachineParts.sphere(self, 0.15, Vector3(x, top + 0.8, -0.25), _lamp_green if side < 0 else _lamp_red)
	for i: int in step_count:
		var mat: StandardMaterial3D = MachineParts.mat(Color(0.3, 0.3, 0.3), 0.0, 0.4)
		mat.emission_enabled = true
		mat.emission = COLOR_GREEN
		mat.emission_energy_multiplier = 0.0
		var x: float = (float(i) - float(step_count - 1) * 0.5) * 0.19
		MachineParts.sphere(self, 0.06, Vector3(x, top + 0.07, 0.68), mat)
		_steps.append(mat)
	set_phase(_phase, true)


func step_lamp_count() -> int:
	return _steps.size()


func lit_steps() -> int:
	var n: int = 0
	for m: StandardMaterial3D in _steps:
		if m.emission_energy_multiplier > 0.5:
			n += 1
	return n


func is_red() -> bool:
	return _phase == "red"


func facing_front() -> bool:
	return is_built() and absf(wrapf(_pivot.rotation.y, -PI, PI)) < 0.3


## `view` = machine.public_view().
func apply_view(view: Dictionary) -> void:
	var count: int = Ser.get_int(view, "steps_required", 6)
	if not is_built() or count != _steps.size():
		_build(count)
	_progress = Ser.get_int(view, "progress")
	for i: int in _steps.size():
		_steps[i].emission_energy_multiplier = 2.0 if i < _progress else 0.0
		_steps[i].albedo_color = COLOR_GREEN if i < _progress else Color(0.3, 0.3, 0.3)
	set_phase(Ser.get_string(view, "phase", "green"), false)


func set_phase(phase: String, instant: bool) -> void:
	_phase = phase
	var red: bool = phase == "red"
	if _lamp_green != null:
		_lamp_green.emission_energy_multiplier = 0.2 if red else 3.0
		_lamp_red.emission_energy_multiplier = 3.0 if red else 0.2
		_eye_mat.emission_energy_multiplier = 4.0 if red else 0.0
	if _pivot == null:
		return
	var target: float = 0.0 if red else PI
	if instant or not is_inside_tree():
		_pivot.rotation.y = target
		return
	if _turn_tween != null:
		_turn_tween.kill()
	_turn_tween = create_tween()
	_turn_tween.tween_property(_pivot, "rotation:y", target, TURN_SECONDS)


## Bị bắt: búp bê giật mạnh, nút nháy trắng.
func flash_caught() -> void:
	if _pivot == null or not is_inside_tree():
		return
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_pivot, "scale", Vector3(1.15, 1.15, 1.15), 0.06)
	_flash_tween.tween_property(_pivot, "scale", Vector3.ONE, 0.4)


func button_hit_at(camera: Camera3D, screen_pos: Vector2) -> bool:
	if not is_built() or not is_inside_tree():
		return false
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen_pos) * 60.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Variant = hit.get("collider")
	if collider is Node:
		var node: Node = collider
		var flag: Variant = node.get_meta("doll_button", false)
		if flag is bool:
			var is_button: bool = flag
			return is_button
	return false


## Nút lớn để tay nhân vật chạm vào.
func button_node() -> Node3D:
	return _button


func click_step() -> void:
	if _button != null and is_inside_tree():
		var tween: Tween = create_tween()
		tween.tween_property(_button, "scale:y", 0.5, 0.04)
		tween.tween_property(_button, "scale:y", 1.0, 0.1)
	step_clicked.emit()


func has_model_doll() -> bool:
	return _model_doll != null


## Búp bê bằng mô hình người (Quaternius, CC0) phủ men sứ, đứng thẳng, đầu thon; thiếu file thì giữ búp bê khối.
func _attach_model_doll(porcelain: StandardMaterial3D) -> void:
	_model_doll = null
	var model: Node3D = Props.load_model(Props.CHARACTERS[1])
	if model == null:
		return
	_body.visible = false
	model.scale = Vector3.ONE * MODEL_SCALE
	model.rotation.y = PI  # mô hình gốc nhìn về -Z; búp bê phải nhìn về +Z
	_pivot.add_child(model)
	_model_doll = model
	var skeleton: Skeleton3D = _find_skeleton(model)
	if skeleton != null:
		for side: String in ["l", "r"]:
			var sign: float = 1.0 if side == "l" else -1.0
			var upper: int = skeleton.find_bone("upperarm_" + side)
			if upper >= 0:
				skeleton.set_bone_pose_rotation(upper, skeleton.get_bone_rest(upper).basis.get_rotation_quaternion() * Quaternion(Vector3(0, 0, 1), -sign * 1.25))
	_override_materials(model, porcelain)
	# Váy đỏ che thân để búp bê trông như đồ chơi, không phải người trần.
	var dress: StandardMaterial3D = MachineParts.mat(Color(0.45, 0.04, 0.07), 0.0, 0.8)
	MachineParts.cyl(_pivot, 0.33, 0.5, Vector3(0, 0.38, 0), dress, 0.15, 28)
	MachineParts.cyl(_pivot, 0.17, 0.34, Vector3(0, 0.76, 0), dress, 0.1, 20)
	for sx: int in [-1, 1]:
		MachineParts.sphere(_pivot, 0.03, Vector3(float(sx) * 0.05, EYE_HEIGHT, EYE_FRONT), _eye_mat)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		var found: Skeleton3D = node
		return found
	for child: Node in node.get_children():
		var result: Skeleton3D = _find_skeleton(child)
		if result != null:
			return result
	return null


func _override_materials(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		mi.material_override = material
	for child: Node in node.get_children():
		_override_materials(child, material)
