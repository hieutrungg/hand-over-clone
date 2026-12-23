class_name WireView
extends Node3D
## Vẽ máy Buzz Wire: dây điện đỏ uốn lượn giữa hai trụ, vòng kim loại dẫn theo dây.
## Chỉ đọc `machine.public_view()`. Tọa độ dây (x trong [0,1], y trong [0,0.6]) ánh xạ lên mặt bệ nằm ngang.

const SCALE_XY: float = 2.0
const WIRE_Y: float = 0.14
const TILT: float = 0.55
const HINGE_Z: float = 0.62
const WIRE_RADIUS: float = 0.022
const COLOR_WIRE: Color = Color(1.0, 0.12, 0.08)
const COLOR_DONE: Color = Color(0.2, 0.9, 0.35)
const COLOR_TARGET: Color = Color(1.0, 0.85, 0.3)
const GRAB_RADIUS: float = 0.14

var _hinge: Node3D
var _board: Node3D
var _segments: Array[MeshInstance3D] = []
var _seg_end: PackedFloat32Array = PackedFloat32Array()
var _wire_mat: StandardMaterial3D
var _done_mat: StandardMaterial3D
var _ring: Node3D
var _handle: Node3D
var _ring_target: Vector3 = Vector3.ZERO
var _marker: MeshInstance3D
var _puzzle: String = ""
var _checkpoint: float = 0.0
var _ended: bool = false
var _tolerance: float = 0.045
var _flash_tween: Tween = null
var _start_lamp: StandardMaterial3D
var _end_lamp: StandardMaterial3D


func is_built() -> bool:
	return not _segments.is_empty()


## Tọa độ dây → vị trí cục bộ trong máy (trên mặt phẳng dây).
func wire_to_local(p: Vector2) -> Vector3:
	return Vector3((p.x - 0.5) * SCALE_XY, WIRE_Y, (p.y - 0.3) * SCALE_XY)


func local_to_wire(l: Vector3) -> Vector2:
	return Vector2(l.x / SCALE_XY + 0.5, l.z / SCALE_XY + 0.3)


## Điểm chuột (màn hình) → tọa độ dây, bằng cách cắt tia camera với mặt phẳng dây.
func screen_to_wire(camera: Camera3D, screen_pos: Vector2) -> Vector2:
	if _board == null:
		return Vector2(-1.0, -1.0)
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	var frame: Transform3D = _board.global_transform
	var plane: Plane = Plane(frame.basis.y.normalized(), frame * Vector3(0, WIRE_Y, 0))
	var hit: Variant = plane.intersects_ray(origin, dir)
	if hit == null:
		return Vector2(-1.0, -1.0)
	var world_hit: Vector3 = hit
	return local_to_wire(_board.to_local(world_hit))


func ring_wire_position() -> Vector2:
	return local_to_wire(_ring_target)


func grab_radius() -> float:
	return GRAB_RADIUS


func build(view: Dictionary) -> void:
	for child: Node in get_children():
		child.queue_free()
	_segments.clear()
	_wire_mat = MachineParts.mat(COLOR_WIRE, 0.2, 0.35, 2.2)
	_done_mat = MachineParts.mat(COLOR_DONE, 0.2, 0.35, 1.6)
	_puzzle = Ser.get_string(view, "puzzle")
	_tolerance = Ser.get_float(view, "tolerance", 0.045)

	MachineParts.pedestal(self, 2.5, 1.6, Color(0.36, 0.24, 0.06))
	_hinge = Node3D.new()
	_hinge.position = Vector3(0, 0.3, HINGE_Z)
	_hinge.rotation.x = TILT
	add_child(_hinge)
	_board = Node3D.new()
	_board.position = Vector3(0, 0, -HINGE_Z)
	_hinge.add_child(_board)
	MachineParts.box(_board, Vector3(2.3, 0.05, 1.5), Vector3(0, -0.01, 0), MachineParts.metal(MachineParts.BRASS, 0.4))
	MachineParts.box(_board, Vector3(2.15, 0.02, 1.35), Vector3(0, 0.02, 0), MachineParts.worn(Color(0.075, 0.06, 0.055), 0.0, 0.5, 0.0))
	# Lưới kẻ mờ như bảng thí nghiệm điện.
	var line: StandardMaterial3D = MachineParts.mat(Color(0.16, 0.13, 0.1), 0.0, 0.8)
	for k: int in 9:
		MachineParts.box(_board, Vector3(0.005, 0.004, 1.3), Vector3((float(k) - 4.0) * 0.25, 0.031, 0), line)
	for k: int in 5:
		MachineParts.box(_board, Vector3(2.1, 0.004, 0.005), Vector3(0, 0.031, (float(k) - 2.0) * 0.25), line)
	MachineParts.corner_bolts(_board, 2.3, 1.5, 0.03, 0.07, 0.03)
	var frame_xf: Transform3D = _hinge.transform * _board.transform
	for sx: int in [-1, 1]:
		MachineParts.beam(self, Vector3(float(sx) * 1.05, 0.23, -0.6), frame_xf * Vector3(float(sx) * 1.05, -0.03, -0.7), 0.04, MachineParts.metal(MachineParts.STEEL, 0.5))

	var pts: Array[Vector3] = []
	var raw: Array = Ser.get_array(view, "points")
	for entry: Variant in raw:
		if entry is Array:
			var pair: Array = entry
			pts.append(wire_to_local(Vector2(Ser.get_float({"v": pair[0]}, "v"), Ser.get_float({"v": pair[1]}, "v"))))
	var total: float = 0.0
	_seg_end = PackedFloat32Array()
	for i: int in range(1, pts.size()):
		var seg: MeshInstance3D = MachineParts.beam(_board, pts[i - 1], pts[i], WIRE_RADIUS, _wire_mat)
		_segments.append(seg)
		var seg_len: float = pts[i].distance_to(pts[i - 1]) / SCALE_XY
		_seg_end.append(total + seg_len * 0.5)
		total += seg_len
		var joint: MeshInstance3D = MachineParts.sphere(_board, WIRE_RADIUS, pts[i], _wire_mat)
		joint.name = "Joint"
	if not pts.is_empty():
		var peg_mat: ShaderMaterial = MachineParts.metal(MachineParts.BRASS, 0.4)
		var ceramic: StandardMaterial3D = _ceramic()
		for i: int in range(0, pts.size(), 6):
			var low: Vector3 = Vector3(pts[i].x, 0.02, pts[i].z)
			MachineParts.beam(_board, low, pts[i], 0.008, peg_mat)
			MachineParts.cyl(_board, 0.026, 0.05, low + Vector3(0, 0.025, 0), ceramic, 0.018, 14)
		_build_post(pts[0], true)
		_build_post(pts[pts.size() - 1], false)

	_marker = MachineParts.cyl(_board, 0.07, 0.01, Vector3(0, WIRE_Y, 0), MachineParts.mat(COLOR_TARGET, 0.0, 0.4, 3.0))
	_ring = Node3D.new()
	_board.add_child(_ring)
	var ring_mat: ShaderMaterial = MachineParts.worn(Color(0.62, 0.62, 0.66), 0.85, 0.25, 0.0)
	var inner: float = _tolerance * SCALE_XY
	MachineParts.ring(_ring, inner, inner + 0.06, Vector3.ZERO, ring_mat)
	MachineParts.beam(_ring, Vector3(inner + 0.02, 0, 0), Vector3(inner + 0.3, 0.2, 0.0), 0.018, ring_mat)
	# Cán gỗ tiện có khâu đồng.
	_handle = MachineParts.lathe(_ring, PackedVector2Array([
		Vector2(0.03, -0.15), Vector2(0.042, -0.12), Vector2(0.036, -0.08), Vector2(0.052, 0), Vector2(0.05, 0.08), Vector2(0.058, 0.13), Vector2(0.04, 0.16), Vector2(0, 0.168),
	]), Vector3(inner + 0.4, 0.27, 0), MachineParts.worn(Color(0.36, 0.05, 0.04), 0.0, 0.35, 0.0), 20, true)
	MachineParts.cyl(_handle, 0.036, 0.04, Vector3(0, -0.155, 0), MachineParts.metal(MachineParts.BRASS, 0.35), -1.0, 16)
	_handle.rotation.z = -1.0
	if not pts.is_empty():
		_ring_target = pts[0]
		_ring.position = pts[0]
	_checkpoint = 0.0
	_ended = false


func _build_post(at: Vector3, is_start: bool) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(at.x, 0.0, at.z)
	_board.add_child(holder)
	# Sứ cách điện ba tầng.
	MachineParts.lathe(holder, PackedVector2Array([
		Vector2(0.115, 0), Vector2(0.115, 0.05), Vector2(0.07, 0.07), Vector2(0.1, 0.09), Vector2(0.1, 0.12), Vector2(0.06, 0.14), Vector2(0.085, 0.16), Vector2(0.085, 0.19), Vector2(0.05, 0.21), Vector2(0.05, 0.24),
	]), Vector3(0, 0.02, 0), _ceramic(), 28)
	MachineParts.cyl(holder, 0.13, 0.03, Vector3(0, 0.03, 0), MachineParts.metal(MachineParts.BRASS, 0.35))
	var lamp: StandardMaterial3D = MachineParts.mat(COLOR_DONE if is_start else COLOR_WIRE, 0.0, 0.3, 1.8)
	MachineParts.sphere(holder, 0.06, Vector3(0, 0.27, 0), lamp)
	if is_start:
		_start_lamp = lamp
	else:
		_end_lamp = lamp


static func _ceramic() -> StandardMaterial3D:
	return MachineParts.mat(Color(0.62, 0.58, 0.5), 0.0, 0.15)


## `view` = machine.public_view(). Dựng lại khi đổi puzzle.
func apply_view(view: Dictionary) -> void:
	var puzzle: String = Ser.get_string(view, "puzzle")
	if not is_built() or puzzle != _puzzle:
		build(view)
	var ring: Array = Ser.get_array(view, "ring")
	if ring.size() >= 2:
		_ring_target = wire_to_local(Vector2(Ser.get_float({"v": ring[0]}, "v"), Ser.get_float({"v": ring[1]}, "v")))
	_checkpoint = Ser.get_float(view, "checkpoint")
	_ended = Ser.get_bool(view, "ended")
	for i: int in _segments.size():
		_segments[i].material_override = _done_mat if _seg_end[i] <= _checkpoint + 0.0001 else _wire_mat
	var target: float = Ser.get_float(view, "target")
	_marker.visible = not _ended
	var length: float = Ser.get_float(view, "length")
	if length > 0.0 and not _ended:
		_marker.position = _point_on_wire(view, target)


func _point_on_wire(view: Dictionary, s: float) -> Vector3:
	var p: Vector2 = ViewBot.polyline_point(Ser.get_array(view, "points"), s)
	return wire_to_local(p)


func _process(delta: float) -> void:
	if _ring == null:
		return
	_ring.position = _ring.position.lerp(_ring_target, clampf(delta * 18.0, 0.0, 1.0))


## Đặt vòng ngay lập tức (test, ảnh chụp).
func snap_ring() -> void:
	if _ring != null:
		_ring.position = _ring_target


func ring_world_position() -> Vector3:
	return _board.to_global(_ring.position) if _ring != null else global_position


## Cán vòng dây để tay nhân vật cầm.
func handle_node() -> Node3D:
	return _handle


func segment_count() -> int:
	return _segments.size()


func done_segment_count() -> int:
	var n: int = 0
	for s: MeshInstance3D in _segments:
		if s.material_override == _done_mat:
			n += 1
	return n


## Chạm dây: dây lóe trắng, đèn cuối nháy.
func flash_touch() -> void:
	if _wire_mat == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_wire_mat.emission_energy_multiplier = 9.0
	_wire_mat.emission = Color(1.0, 0.9, 0.7)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_wire_mat, "emission_energy_multiplier", 2.2, 0.5)
	_flash_tween.parallel().tween_property(_wire_mat, "emission", COLOR_WIRE, 0.5)
