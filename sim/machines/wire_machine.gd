class_name WireMachine
extends Machine
## Máy Buzz Wire: dây uốn lượn (danh sách điểm trong balance.json → wire.puzzles), người chơi dẫn vòng dọc dây.
## Mỗi lượt phải đưa vòng tới mốc kế tiếp (cách mốc trước `checkpoint_length`). Chạm dây = mất 1 mạng, vòng về mốc cũ.
## Tới cuối dây thì vòng kết thúc (không mất mạng) và vòng sau đổi sang puzzle khác.
##
## Host là nguồn sự thật: client chỉ gửi vị trí muốn tới ("move" x,y). Host kẹp bước tối đa `max_step`,
## dò chạm dây dọc theo đoạn từ vị trí cũ tới mới nên không thể "nhảy" qua dây.
## Tọa độ: mặt phẳng chuẩn hóa, x trong [0,1], y trong [0,0.6].

const ACTION_MOVE: String = "move"
const ACTION_AUTO_RUN: String = "auto_run"
const ACTION_TIMEOUT: String = "timeout"
const SAMPLE_STEP: float = 0.01
const REACH_EPS: float = 0.015

var tolerance: float = 0.045
var max_step: float = 0.05
var checkpoint_length: float = 0.55
## Vòng chỉ "dính" vào đoạn dây cách tiến độ hiện tại tối đa chừng này, nên không nhảy tắt sang nhánh dây bên cạnh.
var max_skip: float = 0.14
var bot_touch_chance: float = 0.2
var damage_on_touch: int = 1
## Toạ độ điểm trong balance.json là số nguyên (đơn vị 1/points_unit) để chuyển JSON không lệch bit.
var points_unit: float = 1000.0

var _rng: Rng = Rng.new(0)
var _round_index: int = 0
var _puzzle_id: String = ""
var _points: PackedVector2Array = PackedVector2Array()
var _cum: PackedFloat32Array = PackedFloat32Array()
var _length: float = 0.0
var _ring: Vector2 = Vector2.ZERO
var _progress: float = 0.0
var _checkpoint: float = 0.0
var _ended: bool = false
var _active: int = -1


func get_id() -> StringName:
	return &"wire"


func reset_round(rng: Rng, round_index: int, _player_count: int, cfg: Dictionary) -> void:
	_rng = rng
	_round_index = round_index
	tolerance = Ser.get_float(cfg, "tolerance", 0.045)
	max_step = Ser.get_float(cfg, "max_step", 0.05)
	checkpoint_length = Ser.get_float(cfg, "checkpoint_length", 0.55)
	max_skip = Ser.get_float(cfg, "max_skip", 0.14)
	bot_touch_chance = Ser.get_float(cfg, "bot_touch_chance", 0.2)
	damage_on_touch = maxi(Ser.get_int(cfg, "lives_lost_on_touch", 1), 1)
	points_unit = maxf(Ser.get_float(cfg, "points_unit", 1.0), 1.0)
	var puzzles: Array = Ser.get_array(cfg, "puzzles")
	var chosen: Dictionary = {}
	if not puzzles.is_empty():
		var entry: Variant = puzzles[posmod(round_index - 1, puzzles.size())]
		if entry is Dictionary:
			var d: Dictionary = entry
			chosen = d
	_load_puzzle(chosen)
	_ring = _point_at(0.0)
	_progress = 0.0
	_checkpoint = 0.0
	_ended = false
	_active = -1


func begin_turn(player_id: int) -> void:
	_active = player_id
	_ring = _point_at(_checkpoint)
	_progress = _checkpoint


func handle_input(player_id: int, input: Dictionary) -> TurnResult:
	if _ended:
		return TurnResult.invalid("round_ended")
	match Ser.get_string(input, "action"):
		ACTION_MOVE:
			return _move(player_id, input)
		ACTION_AUTO_RUN:
			return _auto_run(player_id)
		ACTION_TIMEOUT:
			return _touch(player_id, _ring)
	return TurnResult.invalid("unknown_action")


func random_input(_rng_unused: Rng) -> Dictionary:
	if _ended:
		return {}
	return {"action": ACTION_TIMEOUT}


func public_view() -> Dictionary:
	var pts: Array = []
	for p: Vector2 in _points:
		pts.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
	return {
		"id": "wire",
		"puzzle": _puzzle_id,
		"points": pts,
		"length": snappedf(_length, 0.001),
		"ring": [snappedf(_ring.x, 0.001), snappedf(_ring.y, 0.001)],
		"progress": snappedf(_progress, 0.001),
		"checkpoint": snappedf(_checkpoint, 0.001),
		"target": snappedf(target_progress(), 0.001),
		"tolerance": tolerance,
		"max_step": max_step,
		"ended": _ended,
	}


func serialize() -> Dictionary:
	var d: Dictionary = public_view()
	d["round_index"] = _round_index
	return d


# ---------------------------------------------------------------- truy vấn (test, bot)

func target_progress() -> float:
	return minf(_checkpoint + checkpoint_length, _length)


func wire_length() -> float:
	return _length


func ring_position() -> Vector2:
	return _ring


func progress() -> float:
	return _progress


func checkpoint() -> float:
	return _checkpoint


func point_at_progress(s: float) -> Vector2:
	return _point_at(s)


func puzzle_id() -> String:
	return _puzzle_id


# ---------------------------------------------------------------- hình học

func _load_puzzle(entry: Dictionary) -> void:
	_puzzle_id = Ser.get_string(entry, "id", "default")
	_points = PackedVector2Array()
	for v: Variant in Ser.get_array(entry, "points"):
		if v is Array:
			var pair: Array = v
			if pair.size() >= 2:
				_points.append(Vector2(Ser.get_float({"v": pair[0]}, "v"), Ser.get_float({"v": pair[1]}, "v")) / points_unit)
	if _points.size() < 2:
		_points = PackedVector2Array([Vector2(0.1, 0.3), Vector2(0.9, 0.3)])
	_cum = PackedFloat32Array()
	_length = 0.0
	_cum.append(0.0)
	for i: int in range(1, _points.size()):
		_length += _points[i].distance_to(_points[i - 1])
		_cum.append(_length)


func _point_at(s: float) -> Vector2:
	var clamped: float = clampf(s, 0.0, _length)
	for i: int in range(1, _points.size()):
		if clamped <= _cum[i] or i == _points.size() - 1:
			var seg: float = _cum[i] - _cum[i - 1]
			var t: float = 0.0 if seg <= 0.0 else (clamped - _cum[i - 1]) / seg
			return _points[i - 1].lerp(_points[i], clampf(t, 0.0, 1.0))
	return _points[0]


## Điểm gần nhất trên đoạn dây quanh `around` (± max_skip): {"dist": khoảng cách, "s": độ dài cung}.
func _closest(p: Vector2, around: float) -> Dictionary:
	var best_dist: float = INF
	var best_s: float = around
	var low: float = around - max_skip
	var high: float = around + max_skip
	for i: int in range(1, _points.size()):
		if _cum[i] < low or _cum[i - 1] > high:
			continue
		var a: Vector2 = _point_at(maxf(_cum[i - 1], low))
		var b: Vector2 = _point_at(minf(_cum[i], high))
		var ab: Vector2 = b - a
		var len2: float = ab.length_squared()
		var t: float = 0.0 if len2 <= 0.0 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		var q: Vector2 = a + ab * t
		var d: float = p.distance_to(q)
		if d < best_dist:
			best_dist = d
			best_s = maxf(_cum[i - 1], low) + sqrt(len2) * t
	return {"dist": best_dist, "s": best_s}


# ---------------------------------------------------------------- thao tác

func _move(player_id: int, input: Dictionary) -> TurnResult:
	var wanted: Vector2 = Vector2(Ser.get_float(input, "x", _ring.x), Ser.get_float(input, "y", _ring.y))
	if not (is_finite(wanted.x) and is_finite(wanted.y)):
		return TurnResult.invalid("bad_position")
	var step: Vector2 = wanted - _ring
	if step.length() > max_step:
		step = step.normalized() * max_step
	var from: Vector2 = _ring
	var to: Vector2 = from + step
	var along: float = _progress
	var count: int = maxi(ceili(step.length() / SAMPLE_STEP), 1)
	for k: int in range(1, count + 1):
		var sample: Vector2 = from + step * (float(k) / float(count))
		var near: Dictionary = _closest(sample, along)
		if Ser.get_float(near, "dist") > tolerance:
			return _touch(player_id, sample)
		along = Ser.get_float(near, "s")
	_ring = to
	_progress = along
	var result: TurnResult = TurnResult.new()
	result.continues = true
	result.events.append(GameEvent.make(GameEvent.WIRE_MOVE, {
		"player": player_id, "x": snappedf(_ring.x, 0.001), "y": snappedf(_ring.y, 0.001), "s": snappedf(_progress, 0.001),
	}))
	if _progress >= target_progress() - REACH_EPS:
		return _reach(player_id)
	return result


## Chạm dây: mất mạng, vòng về mốc, lượt kết thúc.
func _touch(player_id: int, at: Vector2) -> TurnResult:
	var result: TurnResult = TurnResult.new()
	result.safe = false
	result.damage = damage_on_touch
	result.events.append(GameEvent.make(GameEvent.WIRE_TOUCH, {
		"player": player_id, "x": snappedf(at.x, 0.001), "y": snappedf(at.y, 0.001),
	}))
	_ring = _point_at(_checkpoint)
	_progress = _checkpoint
	return result


## Tới mốc kế (lượt xong an toàn) hoặc cuối dây (vòng xong).
func _reach(player_id: int) -> TurnResult:
	var result: TurnResult = TurnResult.new()
	_progress = target_progress()
	_ring = _point_at(_progress)
	if _progress >= _length - REACH_EPS:
		_ended = true
		result.ended_round = true
		result.events.append(GameEvent.make(GameEvent.WIRE_DONE, {"player": player_id}))
		return result
	_checkpoint = _progress
	result.events.append(GameEvent.make(GameEvent.WIRE_CHECKPOINT, {"player": player_id, "progress": snappedf(_progress, 0.001)}))
	return result


## Chỉ bot của host dùng (client không gửi được, xem NetProtocol): chạy cả đoạn trong một lệnh.
func _auto_run(player_id: int) -> TurnResult:
	if bot_touch_chance > 0.0 and _rng.chance(bot_touch_chance):
		var spot: Vector2 = _point_at(minf(_progress + checkpoint_length * 0.5, _length))
		return _touch(player_id, spot)
	return _reach(player_id)
