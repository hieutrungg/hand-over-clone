class_name JawView
extends Node3D
## Vẽ máy Jaw bằng khối hộp. Chỉ đọc `public_view` và hiểu biết riêng của người chơi; không biết vị trí mìn.

signal button_clicked(index: int)

const SPACING: float = 0.34
const COLOR_UP: Color = Color(0.64, 0.64, 0.68)
const COLOR_SAFE: Color = Color(0.25, 0.75, 0.35)
const COLOR_MINE: Color = Color(0.92, 0.15, 0.12)
const COLOR_KNOWN_MINE: Color = Color(1.0, 0.55, 0.1)
const COLOR_KNOWN_SAFE: Color = Color(0.3, 0.8, 0.9)
const UP_HEIGHT: float = 0.14
const DOWN_HEIGHT: float = 0.05
const BASE_TOP: float = 0.23
const JAW_OPEN_Y: float = 1.08
const JAW_CLOSED_Y: float = 0.45

var rows: int = 0
var cols: int = 0
var _buttons: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _upper: MeshInstance3D
var _closed: bool = false
var _snap_tween: Tween = null


func build(p_rows: int, p_cols: int) -> void:
	for child: Node in get_children():
		child.queue_free()
	_buttons.clear()
	_materials.clear()
	rows = p_rows
	cols = p_cols
	var width: float = float(cols) * SPACING + 0.3
	var depth: float = float(rows) * SPACING + 0.3

	MachineParts.pedestal(self, width + 0.25, depth + 0.25)
	_add_frame(width, depth)

	_upper = MeshInstance3D.new()
	var upper_mesh: BoxMesh = BoxMesh.new()
	upper_mesh.size = Vector3(width + 0.1, 0.16, 0.3)
	_upper.mesh = upper_mesh
	_upper.material_override = MachineParts.metal(Color(0.3, 0.27, 0.26), 0.4)
	MachineParts.box(_upper, Vector3(width + 0.14, 0.03, 0.34), Vector3(0, 0.085, 0), MachineParts.metal(MachineParts.BRASS, 0.35))
	_upper.position = Vector3(0, JAW_OPEN_Y, -depth * 0.5 + 0.1)
	add_child(_upper)
	_add_teeth(width)
	_closed = false

	for i: int in rows * cols:
		var body: StaticBody3D = StaticBody3D.new()
		body.set_meta("index", i)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = Vector3(SPACING * 0.9, 0.3, SPACING * 0.9)
		shape.shape = box_shape
		body.add_child(shape)
		var button: MeshInstance3D = MeshInstance3D.new()
		var button_mesh: CylinderMesh = CylinderMesh.new()
		button_mesh.top_radius = SPACING * 0.37
		button_mesh.bottom_radius = SPACING * 0.4
		button_mesh.height = 0.2
		button_mesh.radial_segments = 28
		button.mesh = button_mesh
		var material: StandardMaterial3D = MachineParts.mat(COLOR_UP, 0.4, 0.35)
		material.emission_enabled = true
		material.emission_energy_multiplier = 0.0
		button.material_override = material
		body.add_child(button)
		body.position = _slot_position(i)
		add_child(body)
		MachineParts.cyl(self, SPACING * 0.46, 0.03, Vector3(body.position.x, BASE_TOP + 0.015, body.position.z), MachineParts.metal(MachineParts.DARK_STEEL, 0.6), -1.0, 28)
		_buttons.append(button)
		_materials.append(material)


## Hai cột thủy lực đỡ hàm ở phía sau.
func _add_frame(width: float, depth: float) -> void:
	var steel: StandardMaterial3D = MachineParts.metal(MachineParts.STEEL, 0.45)
	for sx: int in [-1, 1]:
		var x: float = float(sx) * (width * 0.5 + 0.02)
		var z: float = -depth * 0.5 - 0.02
		MachineParts.cyl(self, 0.07, 1.25, Vector3(x, BASE_TOP + 0.62, z), steel, -1.0, 16)
		MachineParts.cyl(self, 0.1, 0.1, Vector3(x, BASE_TOP + 0.05, z), MachineParts.metal(MachineParts.BRASS, 0.35), -1.0, 16)
		MachineParts.cyl(self, 0.1, 0.08, Vector3(x, BASE_TOP + 1.26, z), MachineParts.metal(MachineParts.BRASS, 0.35), -1.0, 16)


func _add_teeth(width: float) -> void:
	# Răng hàm trên: trang trí, hạ xuống cùng hàm khi đóng.
	var count: int = maxi(cols, 2)
	for k: int in count:
		var x: float = -width * 0.5 + 0.25 + (width - 0.5) * float(k) / float(count - 1)
		MachineParts.cyl(_upper, 0.075, 0.26, Vector3(x, -0.2, 0.0), MachineParts.mat(MachineParts.BONE, 0.1, 0.45), 0.0, 10)
		MachineParts.cyl(_upper, 0.085, 0.04, Vector3(x, -0.08, 0.0), MachineParts.mat(Color(0.5, 0.05, 0.05), 0.0, 0.5), -1.0, 10)


func _solid(color: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.7
	return m


@warning_ignore("integer_division")
func _slot_position(index: int) -> Vector3:
	var row: int = index / cols
	var col: int = index % cols
	var x: float = (float(col) - float(cols - 1) * 0.5) * SPACING
	var z: float = (float(row) - float(rows - 1) * 0.5) * SPACING
	return Vector3(x, BASE_TOP + UP_HEIGHT * 0.5, z)


## `view` = machine.public_view(); `known` = hiểu biết riêng {chỉ số (String): "mine" | "safe"}.
func refresh(view: Dictionary, known: Dictionary) -> void:
	var states: Array = Ser.get_array(view, "buttons")
	for i: int in mini(states.size(), _buttons.size()):
		var state: String = str(states[i])
		var color: Color = COLOR_UP
		var height: float = UP_HEIGHT
		if state == JawMachine.STATE_SAFE:
			color = COLOR_SAFE
			height = DOWN_HEIGHT
		elif state == JawMachine.STATE_MINE:
			color = COLOR_MINE
			height = DOWN_HEIGHT
		else:
			var hint: String = str(known.get(str(i), ""))
			if hint == JawMachine.STATE_MINE:
				color = COLOR_KNOWN_MINE
			elif hint == JawMachine.STATE_SAFE:
				color = COLOR_KNOWN_SAFE
		_materials[i].albedo_color = color
		_materials[i].emission = color
		_materials[i].emission_energy_multiplier = 0.0 if color == COLOR_UP else 0.9
		_buttons[i].position.y = (height - UP_HEIGHT) * 0.5
	_set_closed(Ser.get_bool(view, "ended"))


func _set_closed(closed: bool) -> void:
	if closed == _closed or _upper == null:
		return
	_closed = closed
	if _snap_tween != null:
		_snap_tween.kill()
	var target_y: float = JAW_CLOSED_Y if closed else JAW_OPEN_Y
	if is_inside_tree():
		var tween: Tween = create_tween()
		tween.tween_property(_upper, "position:y", target_y, 0.18 if closed else 0.5)
	else:
		_upper.position.y = target_y


## Hàm sập xuống rồi bật lên lại (nút mìn bị bấm mà ván vẫn tiếp tục).
func snap() -> void:
	if _upper == null or _closed or not is_inside_tree():
		return
	if _snap_tween != null:
		_snap_tween.kill()
	_snap_tween = create_tween()
	_snap_tween.tween_property(_upper, "position:y", JAW_CLOSED_Y + 0.1, 0.08)
	_snap_tween.tween_property(_upper, "position:y", JAW_OPEN_Y, 0.6)


## Dọn sạch (khi cảnh chuyển sang máy khác).
func clear() -> void:
	for child: Node in get_children():
		child.queue_free()
	_buttons.clear()
	_materials.clear()
	_upper = null
	rows = 0
	cols = 0
	visible = false


func is_closed() -> bool:
	return _closed


func button_count() -> int:
	return _buttons.size()


## Chỉ số nút dưới con trỏ chuột, -1 nếu không trúng nút nào.
func button_index_at(camera: Camera3D, screen_pos: Vector2) -> int:
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var target: Vector3 = origin + camera.project_ray_normal(screen_pos) * 60.0
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Variant = hit.get("collider")
	if collider is Node:
		var node: Node = collider
		var index: Variant = node.get_meta("index", -1)
		if index is int:
			var result: int = index
			return result
	return -1


## Nút để tay nhân vật chạm vào; null nếu không có.
func button_node(index: int) -> Node3D:
	return _buttons[index] if index >= 0 and index < _buttons.size() else null


## Gọi khi người chơi bấm nút (chuột hoặc test).
func click_index(index: int) -> void:
	if index >= 0 and index < _buttons.size():
		button_clicked.emit(index)
