class_name SimonView
extends Node3D
## Vẽ máy Simon: bốn ô màu hình chữ thập trên đế tròn. Đầu mỗi lượt chuỗi nháy lại (phát lại khi `serial` đổi).
## Bấm ô màu (chuột hoặc phím mũi tên) phát `color_clicked`. Chỉ đọc `machine.public_view()`.

signal color_clicked(color: int)

const COLORS: Array[Color] = [Color(0.1, 0.85, 0.25), Color(0.95, 0.12, 0.1), Color(0.98, 0.85, 0.1), Color(0.15, 0.4, 1.0)]
## Vị trí ô theo màu: 0 xanh lá (xa người ngồi), 1 đỏ (phải), 2 vàng (gần), 3 xanh dương (trái).
const PAD_POS: Array[Vector2] = [Vector2(0, -0.5), Vector2(0.5, 0), Vector2(0, 0.5), Vector2(-0.5, 0)]
const SHOW_ON: float = 0.32
const SHOW_OFF: float = 0.14
const DIM: float = 0.25
const LIT: float = 3.2

var _pads: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _label: Label3D
var _serial: int = -1
var _sequence: Array[int] = []
var _playing: bool = false
var _tween: Tween = null
var _top: float = 0.0


func is_built() -> bool:
	return not _pads.is_empty()


func is_playing() -> bool:
	return _playing


func serial_shown() -> int:
	return _serial


func lit_pad_count() -> int:
	var n: int = 0
	for m: StandardMaterial3D in _mats:
		if m.emission_energy_multiplier > 1.0:
			n += 1
	return n


func _ready() -> void:
	_build()


func _build() -> void:
	_top = MachineParts.pedestal(self, 2.0, 2.0)
	MachineParts.cyl(self, 0.95, 0.14, Vector3(0, _top + 0.07, 0), MachineParts.metal(MachineParts.DARK_STEEL, 0.5), -1.0, 40)
	MachineParts.cyl(self, 0.99, 0.05, Vector3(0, _top + 0.03, 0), MachineParts.metal(MachineParts.BRASS, 0.35), -1.0, 40)
	for i: int in COLORS.size():
		var color: Color = COLORS[i]
		var m: StandardMaterial3D = MachineParts.mat(color.darkened(0.35), 0.1, 0.25)
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = DIM
		_mats.append(m)
		var p: Vector2 = PAD_POS[i]
		var pad: MeshInstance3D = MachineParts.cyl(self, 0.3, 0.12, Vector3(p.x, _top + 0.2, p.y), m, 0.28, 32)
		_pads.append(pad)
		var body: StaticBody3D = StaticBody3D.new()
		body.set_meta("simon_color", i)
		body.position = pad.position
		var shape: CollisionShape3D = CollisionShape3D.new()
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = 0.32
		cyl.height = 0.2
		shape.shape = cyl
		body.add_child(shape)
		add_child(body)
	MachineParts.cyl(self, 0.2, 0.2, Vector3(0, _top + 0.24, 0), MachineParts.metal(MachineParts.STEEL, 0.4), -1.0, 24)
	_label = Label3D.new()
	_label.font_size = 64
	_label.pixel_size = 0.004
	_label.modulate = Color(1.0, 0.85, 0.5)
	_label.position = Vector3(0, _top + 0.37, 0)
	_label.rotation_degrees = Vector3(-90, 0, 0)
	add_child(_label)


## `view` = machine.public_view().
func apply_view(view: Dictionary) -> void:
	if not is_built():
		_build()
	var seq: Array[int] = []
	for v: Variant in Ser.get_array(view, "sequence"):
		seq.append(Ser.get_int({"c": v}, "c"))
	_sequence = seq
	var index: int = Ser.get_int(view, "index")
	_label.text = "%d/%d" % [index, seq.size()] if index > 0 else str(seq.size())
	var serial: int = Ser.get_int(view, "serial")
	if serial != _serial and not Ser.get_bool(view, "ended"):
		_serial = serial
		play_sequence()
	elif serial != _serial:
		_serial = serial


## Nháy lại cả chuỗi; trong lúc đó `is_playing()` = true (cảnh bỏ qua cú bấm).
func play_sequence() -> void:
	if _tween != null:
		_tween.kill()
	_dark_all()
	if not is_inside_tree() or _sequence.is_empty():
		_playing = false
		return
	_playing = true
	_tween = create_tween()
	_tween.tween_interval(0.35)
	for c: int in _sequence:
		_tween.tween_callback(_set_lit.bind(c, true))
		_tween.tween_interval(SHOW_ON)
		_tween.tween_callback(_set_lit.bind(c, false))
		_tween.tween_interval(SHOW_OFF)
	_tween.tween_callback(func() -> void: _playing = false)


## Dừng phát lại ngay (dùng khi cần trạng thái xác định, ví dụ trong test).
func stop_playback() -> void:
	if _tween != null:
		_tween.kill()
	_playing = false
	_dark_all()


func flash(color: int, seconds: float = 0.25) -> void:
	if color < 0 or color >= _mats.size() or not is_inside_tree():
		return
	_set_lit(color, true)
	get_tree().create_timer(seconds).timeout.connect(_set_lit.bind(color, false))


## Ô màu sai: cả bốn ô nháy trắng đỏ một nhịp.
func flash_wrong() -> void:
	for i: int in _mats.size():
		_mats[i].emission_energy_multiplier = LIT
	if is_inside_tree():
		get_tree().create_timer(0.35).timeout.connect(_dark_all)


func _set_lit(color: int, on: bool) -> void:
	if color >= 0 and color < _mats.size():
		_mats[color].emission_energy_multiplier = LIT if on else DIM
		_pads[color].position.y = _top + (0.17 if on else 0.2)


func _dark_all() -> void:
	for i: int in _mats.size():
		_set_lit(i, false)


## Chỉ số màu dưới con trỏ, -1 nếu không trúng ô nào.
func color_hit_at(camera: Camera3D, screen_pos: Vector2) -> int:
	if not is_built() or not is_inside_tree():
		return -1
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen_pos) * 60.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Variant = hit.get("collider")
	if collider is Node:
		var node: Node = collider
		var meta: Variant = node.get_meta("simon_color", -1)
		if meta is int:
			var index: int = meta
			return index
	return -1


## Ô màu để tay nhân vật chạm vào; null nếu không có.
func pad_node(color: int) -> Node3D:
	return _pads[color] if color >= 0 and color < _pads.size() else null


func click_color(color: int) -> void:
	if color < 0 or color >= _mats.size() or _playing:
		return
	flash(color, 0.18)
	color_clicked.emit(color)
