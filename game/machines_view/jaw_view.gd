class_name JawView
extends Node3D
## Vẽ máy Jaw như một hàm răng khổng lồ: nướu, răng trên dưới, nút bấm nằm trên lưỡi. Chỉ đọc `public_view` và hiểu biết riêng của người chơi; không biết vị trí mìn.

signal button_clicked(index: int)

const SPACING: float = 0.34
const COLOR_UP: Color = Color(0.5, 0.46, 0.4)
const COLOR_SAFE: Color = Color(0.25, 0.75, 0.35)
const COLOR_MINE: Color = Color(0.92, 0.15, 0.12)
const COLOR_KNOWN_MINE: Color = Color(1.0, 0.55, 0.1)
const COLOR_KNOWN_SAFE: Color = Color(0.3, 0.8, 0.9)
const UP_HEIGHT: float = 0.14
const DOWN_HEIGHT: float = 0.05
const BASE_TOP: float = 0.23
const JAW_OPEN_Y: float = 0.98
const JAW_CLOSED_Y: float = 0.56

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

	MachineParts.pedestal(self, width + 0.25, depth + 0.25, Color(0.3, 0.07, 0.06))
	_add_frame(width, depth)

	_upper = MachineParts.box(self, Vector3(width + 0.3, 0.05, 0.16), Vector3.ZERO, MachineParts.worn(Color(0.32, 0.3, 0.28), 0.6, 0.45, 0.5))
	_upper.position = Vector3(0, JAW_OPEN_Y, -depth * 0.5 + 0.1)
	_add_teeth(_upper, width + 0.12, 0.34, -1.0)
	var lower: Node3D = Node3D.new()
	lower.position = Vector3(0, BASE_TOP, -depth * 0.5 - 0.02)
	add_child(lower)
	_add_teeth(lower, width + 0.2, depth * 0.55, 1.0)
	_closed = false

	var collar: ShaderMaterial = MachineParts.metal(MachineParts.BRASS, 0.35)
	for i: int in rows * cols:
		var body: StaticBody3D = StaticBody3D.new()
		body.set_meta("index", i)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = Vector3(SPACING * 0.9, 0.2, SPACING * 0.9)
		shape.shape = box_shape
		body.add_child(shape)
		var r: float = SPACING * 0.38
		var button: MeshInstance3D = MachineParts.lathe(body, PackedVector2Array([
			Vector2(r, -0.1), Vector2(r, 0.07), Vector2(r - 0.02, 0.095), Vector2(r - 0.035, 0.1), Vector2(r - 0.05, 0.088), Vector2(0, 0.082),
		]), Vector3.ZERO, null, 28)
		var material: StandardMaterial3D = MachineParts.mat(COLOR_UP, 0.25, 0.4)
		material.emission_enabled = true
		material.emission_energy_multiplier = 0.0
		button.material_override = material
		body.position = _slot_position(i)
		add_child(body)
		MachineParts.ring(self, r - 0.005, r + 0.03, Vector3(body.position.x, BASE_TOP + 0.01, body.position.z), collar)
		_buttons.append(button)
		_materials.append(material)


## Hai pít-tông thủy lực đỡ hàm ở phía sau, có ống dẫn dầu.
func _add_frame(width: float, depth: float) -> void:
	var chrome: ShaderMaterial = MachineParts.worn(Color(0.62, 0.62, 0.64), 0.85, 0.25, 0.0)
	var sleeve: ShaderMaterial = MachineParts.worn(Color(0.3, 0.07, 0.06), 0.3, 0.45, 0.6)
	var brass: ShaderMaterial = MachineParts.metal(MachineParts.BRASS, 0.35)
	var hose: StandardMaterial3D = MachineParts.mat(Color(0.03, 0.03, 0.03), 0.0, 0.6)
	for sx: int in [-1, 1]:
		var x: float = float(sx) * (width * 0.5 + 0.02)
		var z: float = -depth * 0.5 - 0.02
		MachineParts.cyl(self, 0.038, 1.0, Vector3(x, BASE_TOP + 0.5, z), chrome, -1.0, 16)
		MachineParts.cyl(self, 0.075, 0.42, Vector3(x, BASE_TOP + 0.21, z), sleeve, -1.0, 20)
		MachineParts.cyl(self, 0.09, 0.05, Vector3(x, BASE_TOP + 0.43, z), brass, -1.0, 20)
		MachineParts.cyl(self, 0.09, 0.05, Vector3(x, BASE_TOP + 0.03, z), brass, -1.0, 20)
		MachineParts.cyl(self, 0.06, 0.05, Vector3(x, BASE_TOP + 1.0, z), brass, 0.045, 20)
		var out: float = float(sx) * 0.1
		MachineParts.beam(self, Vector3(x, BASE_TOP + 0.34, z), Vector3(x + out, BASE_TOP + 0.3, z), 0.018, hose)
		MachineParts.beam(self, Vector3(x + out, BASE_TOP + 0.3, z), Vector3(x + out, BASE_TOP, z), 0.018, hose)


## Một cung hàm: răng cửa ở giữa, răng nanh nhọn, răng hàm bè ở hai đầu; hai đầu cong về phía người chơi.
## `up` = 1 răng mọc lên (hàm dưới), -1 mọc xuống (hàm trên).
func _add_teeth(parent: Node3D, width: float, bend: float, up: float) -> void:
	var gum: ShaderMaterial = MachineParts.worn(MachineParts.GUM, 0.0, 0.5, 0.0)
	gum.set_shader_parameter("bare", MachineParts.GUM.lightened(0.15))
	var enamel: ShaderMaterial = MachineParts.worn(Color(0.95, 0.9, 0.76), 0.0, 0.28, 0.1)
	enamel.set_shader_parameter("glow", 0.16)
	enamel.set_shader_parameter("bare", Color(0.95, 0.92, 0.82))
	var count: int = 14
	for k: int in count:
		var t: float = float(k) / float(count - 1) * 2.0 - 1.0
		var at: Vector3 = Vector3(t * width * 0.5, 0.04 * up, bend * pow(absf(t), 3.0))
		var away: float = absf(t)
		var tall: float = 0.2
		var wide: float = 0.082
		var tip: float = 0.75
		if away > 0.72:
			tall = 0.15
			wide = 0.092
			tip = 0.95
		elif away > 0.5:
			tall = 0.28
			tip = 0.18
		if up > 0.0:
			tall *= 0.62
		var tooth: MeshInstance3D = MachineParts.lathe(parent, PackedVector2Array([
			Vector2(wide * 0.8, 0), Vector2(wide, tall * 0.35), Vector2(wide * lerpf(1.0, tip, 0.55), tall * 0.75), Vector2(wide * tip * 0.6, tall * 0.96), Vector2(0, tall),
		]), at, enamel, 14, true)
		tooth.scale.z = 0.72
		tooth.rotation = Vector3(0.0 if up > 0.0 else PI, atan2(-signf(t) * bend * 3.0 * t * t, width * 0.5), 0.0)
		var flesh: MeshInstance3D = MachineParts.sphere(parent, 0.09, at, gum)
		flesh.scale = Vector3(maxf(width / float(count) / 0.09, 1.3), 0.7, 0.9)
		flesh.rotation.y = tooth.rotation.y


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
