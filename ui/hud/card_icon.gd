class_name CardIcon
extends Control
## Biểu tượng của thẻ, vẽ bằng nét; tọa độ trong hình chạy từ -1 tới 1.

var id: String = ""
var ink: Color = Color.WHITE

var _unit: float = 1.0


static func create(p_id: String, side: float, color: Color) -> CardIcon:
	var icon: CardIcon = CardIcon.new()
	icon.id = p_id
	icon.ink = color
	icon.custom_minimum_size = Vector2(side, side)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _draw() -> void:
	_unit = minf(size.x, size.y) * 0.5
	match id:
		"scan":
			_arc(Vector2(-0.2, -0.2), 0.52)
			_line([0.18, 0.18, 0.8, 0.8], 0.22)
			_dot(Vector2(-0.2, -0.2), 0.16)
		"hint":
			_line([-0.9, 0, -0.5, -0.38, 0, -0.52, 0.5, -0.38, 0.9, 0, 0.5, 0.38, 0, 0.52, -0.5, 0.38, -0.9, 0])
			_dot(Vector2.ZERO, 0.26)
		"pass":
			_line([-0.8, -0.55, -0.25, 0, -0.8, 0.55], 0.18)
			_line([-0.15, -0.55, 0.4, 0, -0.15, 0.55], 0.18)
			_line([0.7, -0.6, 0.7, 0.6], 0.18)
		"cleanse":
			_fill([0, -0.9, 0.28, -0.4, 0.5, 0.05, 0.52, 0.4, 0.3, 0.72, 0, 0.84, -0.3, 0.72, -0.52, 0.4, -0.5, 0.05, -0.28, -0.4])
		"rescue":
			_line([0, -0.85, 0.65, -0.6, 0.62, 0.1, 0.35, 0.58, 0, 0.85, -0.35, 0.58, -0.62, 0.1, -0.65, -0.6, 0, -0.85])
			_line([0, -0.4, 0, 0.35], 0.2)
			_line([-0.32, -0.08, 0.32, -0.08], 0.2)
		"removal":
			_mine(Vector2.ZERO, 0.42)
			_line([-0.85, 0.85, 0.85, -0.85], 0.16)
		"heal":
			_dot(Vector2(-0.36, -0.3), 0.42)
			_dot(Vector2(0.36, -0.3), 0.42)
			_fill([-0.74, -0.12, 0, -0.35, 0.74, -0.12, 0, 0.82])
		"reverse":
			_turn(0.62, -2.8, -0.35)
			_turn(0.62, 0.35, 2.8)
		"mix_up":
			_line([-0.85, -0.5, -0.4, -0.5, 0.3, 0.5, 0.45, 0.5])
			_line([-0.85, 0.5, -0.4, 0.5, 0.3, -0.5, 0.45, -0.5])
			_head(Vector2(0.85, 0.5), 0.0)
			_head(Vector2(0.85, -0.5), 0.0)
		"reset":
			_card(Vector2.ZERO, Vector2(0.68, 0.68), 0.0)
			for p: Vector2 in [Vector2(-0.35, -0.35), Vector2(0.35, -0.35), Vector2.ZERO, Vector2(-0.35, 0.35), Vector2(0.35, 0.35)]:
				_dot(p, 0.13)
		"return":
			_line([0.75, 0.6, 0.75, -0.05, 0.6, -0.25, 0.4, -0.32, -0.4, -0.32], 0.18)
			_head(Vector2(-0.85, -0.32), PI)
		"mimic", "cards":
			_card(Vector2(-0.2, -0.16), Vector2(0.42, 0.62), 0.0)
			_line([0.4, -0.4, 0.64, -0.4, 0.64, 0.84, -0.2, 0.84, -0.2, 0.62])
		"bound":
			_card(Vector2(-0.4, 0.0), Vector2(0.44, 0.28), -0.6)
			_card(Vector2(0.4, 0.0), Vector2(0.44, 0.28), -0.6)
			_line([-0.28, 0.2, 0.28, -0.2])
		"silence":
			_line([-0.8, -0.65, 0.8, -0.65, 0.8, 0.35, 0.0, 0.35, -0.4, 0.8, -0.4, 0.35, -0.8, 0.35, -0.8, -0.65])
			_line([-0.25, -0.38, 0.25, 0.08], 0.16)
			_line([0.25, -0.38, -0.25, 0.08], 0.16)
		"replacement":
			_card(Vector2.ZERO, Vector2(0.27, 0.4), 0.0)
			_turn(0.8, -2.4, -0.4)
			_turn(0.8, 0.74, 2.74)
		"double_turn":
			_arc(Vector2(-0.32, 0), 0.42)
			_arc(Vector2(0.32, 0), 0.42)
			_dot(Vector2(-0.32, 0), 0.14)
			_dot(Vector2(0.32, 0), 0.14)
		"steal":
			_card(Vector2(0.4, 0.0), Vector2(0.4, 0.62), 0.12)
			_line([0.4, 0, -0.45, 0], 0.18)
			_head(Vector2(-0.9, 0), PI)
		"shuffle":
			_card(Vector2(-0.42, 0.08), Vector2(0.32, 0.55), -0.4)
			_card(Vector2(0.42, 0.08), Vector2(0.32, 0.55), 0.4)
			_line([0, -0.7, 0, 0.7], 0.2)
		"sabotage":
			_mine(Vector2(-0.2, 0.18), 0.38)
			_line([0.6, -0.9, 0.6, -0.3], 0.18)
			_line([0.3, -0.6, 0.9, -0.6], 0.18)
		"trap":
			_line([-0.85, 0.35, -0.7, -0.35, -0.45, 0.1, -0.25, -0.5, 0, 0.05, 0.25, -0.5, 0.45, 0.1, 0.7, -0.35, 0.85, 0.35])
			_line([-0.9, 0.5, 0.9, 0.5], 0.2)
		"event":
			_fill([0.25, -0.9, -0.5, 0.12, -0.05, 0.12, -0.05, 0.05])
			_fill([-0.25, 0.9, 0.5, -0.14, 0.05, -0.14, -0.05, 0.12])
		"pressure", "relief":
			_arc(Vector2(-0.25, 0), 0.5)
			_dot(Vector2(-0.25, 0), 0.13)
			var up: float = -1.0 if id == "pressure" else 1.0
			_line([0.65, -0.6 * up, 0.65, 0.3 * up], 0.18)
			_head(Vector2(0.65, 0.75 * up), PI * 0.5 * up)
		"weaken", "strengthen":
			_arc(Vector2(0, 0.35), 0.8, PI, TAU)
			_line([-0.8, 0.35, 0.8, 0.35])
			_line([0, 0.35, -0.42 if id == "weaken" else 0.42, -0.1], 0.18)
			_dot(Vector2(0, 0.35), 0.15)
		"transfer":
			_arc(Vector2(-0.45, 0), 0.4)
			_line([-0.45, 0, 0.4, 0], 0.18)
			_head(Vector2(0.9, 0), 0.0)
		"echo":
			_dot(Vector2(-0.6, 0), 0.2)
			for r: float in [0.55, 0.95, 1.35]:
				_arc(Vector2(-0.6, 0), r, -0.65, 0.65)
		"shorten", "stretch":
			_dot(Vector2(-0.7, 0), 0.22)
			_dot(Vector2(-0.1, 0), 0.22)
			_line([0.35, 0, 0.9, 0], 0.18)
			if id == "stretch":
				_line([0.625, -0.28, 0.625, 0.28], 0.18)
		_:
			_card(Vector2.ZERO, Vector2(0.5, 0.75), 0.0)


func _at(p: Vector2) -> Vector2:
	return size * 0.5 + p * _unit


func _line(numbers: Array[float], width: float = 0.13) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, numbers.size(), 2):
		points.append(_at(Vector2(numbers[i], numbers[i + 1])))
	draw_polyline(points, ink, width * _unit, true)


func _fill(numbers: Array[float]) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, numbers.size(), 2):
		points.append(_at(Vector2(numbers[i], numbers[i + 1])))
	draw_colored_polygon(points, ink)


func _dot(center: Vector2, radius: float) -> void:
	draw_circle(_at(center), radius * _unit, ink, true, -1.0, true)


func _arc(center: Vector2, radius: float, from: float = 0.0, to: float = TAU) -> void:
	draw_arc(_at(center), radius * _unit, from, to, 32, ink, 0.13 * _unit, true)


## Đầu mũi tên nhọn tại `tip`, chỉ theo góc `angle`.
func _head(tip: Vector2, angle: float) -> void:
	var points: Array[float] = []
	for corner: Vector2 in [Vector2.ZERO, Vector2(-0.45, -0.3), Vector2(-0.45, 0.3)]:
		var p: Vector2 = tip + corner.rotated(angle)
		points.append_array([p.x, p.y])
	_fill(points)


## Mũi tên cong quanh tâm.
func _turn(radius: float, from: float, to: float) -> void:
	_arc(Vector2.ZERO, radius, from, to)
	var angle: float = to + PI * 0.5
	_head(Vector2.from_angle(to) * radius + Vector2.from_angle(angle) * 0.3, angle)


func _card(center: Vector2, half: Vector2, angle: float) -> void:
	var points: Array[float] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		var p: Vector2 = center + (corner * half).rotated(angle)
		points.append_array([p.x, p.y])
	_line(points)


func _mine(center: Vector2, radius: float) -> void:
	_dot(center, radius)
	for k: int in 8:
		var way: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0)
		var tip: Vector2 = center + way * radius * 1.55
		_line([center.x, center.y, tip.x, tip.y])
