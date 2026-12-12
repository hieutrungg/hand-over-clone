class_name SimonMachine
extends Machine
## Máy Simon (thử thách ghi nhớ chuỗi, spec 3.5): bốn màu 0..3. Mỗi lượt người chơi phải bấm lại ĐÚNG cả chuỗi hiện tại.
## Đúng hết: chuỗi dài thêm 1 màu cho người kế (đạt `max_len` thì vòng kết thúc, không ai mất mạng).
## Sai một màu: mất `damage_on_wrong` mạng, lượt kết thúc, chuỗi giữ nguyên để người kế chơi lại.
## Chuỗi là thông tin công khai; phần "ghi nhớ" nằm ở giao diện (chuỗi chỉ nháy lại ở đầu lượt, `serial` tăng mỗi lần cần phát lại).
## Hết giờ lượt: RuleEngine bốc `random_input` (một màu ngẫu nhiên), gần như chắc chắn sai.

const ACTION_PRESS: String = "press"
const ACTION_AUTO_RUN: String = "auto_run"
const COLOR_COUNT: int = 4
const CARD_ECHO: StringName = &"echo"
const CARD_SHORTEN: StringName = &"shorten"
const CARD_STRETCH: StringName = &"stretch"

var start_len: int = 3
var max_len: int = 9
var damage_on_wrong: int = 1
var bot_recall: float = 0.93
var _rng: Rng = Rng.new(0)
var _sequence: Array[int] = []
## Chuỗi người đang chơi phải bấm ở lượt này: chuỗi gốc cộng/trừ thẻ Stretch/Shorten.
var _turn_seq: Array[int] = []
## Thẻ Stretch chờ áp lên lượt của một người: id -> số màu thêm.
var _bonus: Dictionary = {}
var _index: int = 0
var _serial: int = 0
var _ended: bool = false


func get_id() -> StringName:
	return &"simon"


func reset_round(rng: Rng, _round_index: int, _player_count: int, cfg: Dictionary) -> void:
	_rng = rng
	start_len = clampi(Ser.get_int(cfg, "start_len", 3), 1, 12)
	max_len = clampi(Ser.get_int(cfg, "max_len", 9), start_len, 24)
	damage_on_wrong = maxi(Ser.get_int(cfg, "lives_lost_on_wrong", 1), 1)
	bot_recall = clampf(Ser.get_float(cfg, "bot_recall", 0.93), 0.0, 1.0)
	_sequence.clear()
	for i: int in start_len:
		_sequence.append(_rng.pick_index(COLOR_COUNT))
	_turn_seq = _sequence.duplicate()
	_bonus.clear()
	_index = 0
	_serial = 1
	_ended = false
	_turn_seq = _sequence.duplicate()


func begin_turn(player_id: int) -> void:
	_index = 0
	_serial += 1
	_turn_seq = _sequence.duplicate()
	var extra: int = Ser.get_int(_bonus, str(player_id))
	_bonus.erase(str(player_id))
	for i: int in extra:
		_turn_seq.append(_rng.pick_index(COLOR_COUNT))


func handle_input(player_id: int, input: Dictionary) -> TurnResult:
	if _ended:
		return TurnResult.invalid("round_ended")
	match Ser.get_string(input, "action"):
		ACTION_PRESS:
			var color: int = Ser.get_int(input, "color", -1)
			if color < 0 or color >= COLOR_COUNT:
				return TurnResult.invalid("bad_color")
			return _press(player_id, color)
		ACTION_AUTO_RUN:
			return _auto_run(player_id)
	return TurnResult.invalid("unknown_action")


func random_input(rng: Rng) -> Dictionary:
	if _ended:
		return {}
	return {"action": ACTION_PRESS, "color": rng.pick_index(COLOR_COUNT)}


func supports_card(card_id: StringName) -> bool:
	return card_id in [CARD_ECHO, CARD_SHORTEN, CARD_STRETCH]


func apply_card(card_id: StringName, ctx: Dictionary) -> Array[GameEvent]:
	var target: int = Ser.get_int(ctx, "target", -1)
	match card_id:
		CARD_ECHO:
			_serial += 1
		CARD_SHORTEN:
			if _index == 0 and _turn_seq.size() > 1:
				_turn_seq.remove_at(_turn_seq.size() - 1)
				_serial += 1
		CARD_STRETCH:
			if target >= 0:
				_bonus[str(target)] = Ser.get_int(_bonus, str(target)) + 1
	var none: Array[GameEvent] = []
	return none

func public_view() -> Dictionary:
	var seq: Array = []
	for c: int in _turn_seq:
		seq.append(c)
	return {
		"id": "simon",
		"sequence": seq,
		"length": _turn_seq.size(),
		"index": _index,
		"serial": _serial,
		"max_len": max_len,
		"ended": _ended,
	}


func serialize() -> Dictionary:
	return public_view()


func sequence() -> Array[int]:
	return _turn_seq.duplicate()


## Độ dài chuỗi gốc (không tính Stretch/Shorten của lượt này).
func base_length() -> int:
	return _sequence.size()


func _press(player_id: int, color: int) -> TurnResult:
	var result: TurnResult = TurnResult.new()
	var expected: int = _turn_seq[_index]
	if color != expected:
		return _wrong(player_id, expected, color)
	_index += 1
	result.events.append(GameEvent.make(GameEvent.SIMON_PRESS, {"player": player_id, "color": color, "index": _index, "length": _sequence.size()}))
	if _index < _turn_seq.size():
		result.continues = true
		return result
	return _complete(player_id, result)


func _complete(player_id: int, result: TurnResult) -> TurnResult:
	var done_len: int = _sequence.size()
	result.events.append(GameEvent.make(GameEvent.SIMON_DONE, {"player": player_id, "length": done_len}))
	_index = 0
	if done_len >= max_len:
		_ended = true
		result.ended_round = true
		return result
	_sequence.append(_rng.pick_index(COLOR_COUNT))
	_turn_seq = _sequence.duplicate()
	return result


func _wrong(player_id: int, expected: int, got: int) -> TurnResult:
	var result: TurnResult = TurnResult.new()
	result.safe = false
	result.damage = damage_on_wrong
	_index = 0
	_serial += 1
	result.events.append(GameEvent.make(GameEvent.SIMON_WRONG, {"player": player_id, "expected": expected, "got": got, "length": _turn_seq.size()}))
	return result


## Chỉ bot của host: cả lượt trong một lệnh. Xác suất nhớ đúng giảm dần theo độ dài chuỗi.
func _auto_run(player_id: int) -> TurnResult:
	var recall: float = pow(bot_recall, float(_turn_seq.size()) - 1.0)
	if not _rng.chance(recall):
		var expected: int = _turn_seq[0]
		return _wrong(player_id, expected, (expected + 1) % COLOR_COUNT)
	_index = _turn_seq.size()
	var result: TurnResult = TurnResult.new()
	return _complete(player_id, result)
