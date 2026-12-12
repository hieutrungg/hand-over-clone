class_name DollMachine
extends Machine
## Máy Doll ("đèn xanh đèn đỏ"): búp bê quay lưng (XANH) thì được bước tiến, quay mặt (ĐỎ) mà còn bước thì bị bắt.
## Mỗi lượt cần `steps_required` bước; đủ bước là lượt xong an toàn. Bị bắt = mất 1 mạng và vòng kết thúc.
## Coyote time: ngay sau khi chuyển đỏ có `grace_ms` ms vẫn được bấm (bù độ trễ mạng); vòng 1-2 là grace_ms_start,
## giảm grace_step mỗi vòng sau đó, tối thiểu 0. Chu kỳ xanh/đỏ do host bốc ngẫu nhiên trong [cycle_min_s, cycle_max_s],
## rút ngắn dần theo vòng. Thời gian chạy qua `tick(dt)` (RuleEngine.advance_time).

const ACTION_ADVANCE: String = "advance"
const ACTION_AUTO_RUN: String = "auto_run"
const GREEN: String = "green"
const RED: String = "red"
const SHRINK_PER_ROUND: float = 0.08
const MIN_FACTOR: float = 0.5

var steps_required: int = 6
var cycle_min: float = 1.5
var cycle_max: float = 4.0
var grace_start_ms: float = 400.0
var grace_step_ms: float = 100.0
var bot_caught_chance: float = 0.15
var damage_on_caught: int = 1

var _rng: Rng = Rng.new(0)
var _round_index: int = 1
var _phase: String = GREEN
var _time_left: float = 3.0
var _since_red: float = 0.0
var _progress: int = 0
var _ended: bool = false
var _factor: float = 1.0


func get_id() -> StringName:
	return &"doll"


func reset_round(rng: Rng, round_index: int, _player_count: int, cfg: Dictionary) -> void:
	_rng = rng
	_round_index = round_index
	steps_required = maxi(Ser.get_int(cfg, "steps_required", 6), 1)
	cycle_min = maxf(Ser.get_float(cfg, "cycle_min_s", 1.5), 0.2)
	cycle_max = maxf(Ser.get_float(cfg, "cycle_max_s", 4.0), cycle_min)
	grace_start_ms = Ser.get_float(cfg, "grace_ms_start", 400.0)
	grace_step_ms = Ser.get_float(cfg, "grace_step", 100.0)
	bot_caught_chance = Ser.get_float(cfg, "bot_caught_chance", 0.15)
	damage_on_caught = maxi(Ser.get_int(cfg, "lives_lost_on_caught", 1), 1)
	_factor = maxf(MIN_FACTOR, 1.0 - SHRINK_PER_ROUND * float(maxi(round_index - 1, 0)))
	_ended = false
	_progress = 0
	_start_green()


func begin_turn(_player_id: int) -> void:
	# Chu kỳ đèn chạy liên tục qua các lượt: người đến lượt có thể gặp ngay đèn đỏ và phải chờ.
	_progress = 0


func grace_ms() -> float:
	return maxf(0.0, grace_start_ms - grace_step_ms * float(maxi(_round_index - 2, 0)))


func _start_green() -> void:
	_phase = GREEN
	_since_red = 0.0
	_time_left = _draw_duration()


func _draw_duration() -> float:
	return (cycle_min + _rng.next_float() * (cycle_max - cycle_min)) * _factor


func tick(dt: float) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if _ended or dt <= 0.0:
		return events
	if _phase == RED:
		_since_red += dt
	_time_left -= dt
	if _time_left > 0.0:
		return events
	_phase = RED if _phase == GREEN else GREEN
	_since_red = 0.0
	_time_left = _draw_duration()
	events.append(GameEvent.make(GameEvent.DOLL_SIGNAL, {"phase": _phase}))
	return events


func handle_input(player_id: int, input: Dictionary) -> TurnResult:
	if _ended:
		return TurnResult.invalid("round_ended")
	match Ser.get_string(input, "action"):
		ACTION_ADVANCE:
			return _advance(player_id)
		ACTION_AUTO_RUN:
			return _auto_run(player_id)
	return TurnResult.invalid("unknown_action")


## Hết giờ lượt: người chơi đứng im quá lâu bị coi như bước bừa.
func random_input(_rng_unused: Rng) -> Dictionary:
	if _ended:
		return {}
	return {"action": ACTION_ADVANCE}


func public_view() -> Dictionary:
	return {
		"id": "doll",
		"phase": _phase,
		"progress": _progress,
		"steps_required": steps_required,
		"grace_ms": grace_ms(),
		"ended": _ended,
	}


func serialize() -> Dictionary:
	var d: Dictionary = public_view()
	d["time_left"] = snappedf(_time_left, 0.001)
	d["since_red"] = snappedf(_since_red, 0.001)
	d["round_index"] = _round_index
	return d


func phase() -> String:
	return _phase


func progress() -> int:
	return _progress


func force_phase(p: String) -> void:
	_phase = p
	_since_red = 0.0
	_time_left = 10.0


func advance_clock(seconds: float) -> void:
	if _phase == RED:
		_since_red += seconds


func _in_grace() -> bool:
	return _phase == GREEN or _since_red * 1000.0 <= grace_ms()


func _advance(player_id: int) -> TurnResult:
	if not _in_grace():
		return _caught(player_id)
	_progress += 1
	var result: TurnResult = TurnResult.new()
	result.events.append(GameEvent.make(GameEvent.DOLL_STEP, {"player": player_id, "progress": _progress, "steps": steps_required}))
	if _progress >= steps_required:
		return result
	result.continues = true
	return result


func _caught(player_id: int) -> TurnResult:
	var result: TurnResult = TurnResult.new()
	result.safe = false
	result.damage = damage_on_caught
	result.ended_round = true
	_ended = true
	result.events.append(GameEvent.make(GameEvent.DOLL_CAUGHT, {"player": player_id}))
	return result


## Chỉ bot của host: chạy cả lượt trong một lệnh (client không gửi được, xem NetProtocol).
func _auto_run(player_id: int) -> TurnResult:
	if bot_caught_chance > 0.0 and _rng.chance(bot_caught_chance):
		return _caught(player_id)
	_progress = steps_required
	var result: TurnResult = TurnResult.new()
	result.events.append(GameEvent.make(GameEvent.DOLL_STEP, {"player": player_id, "progress": _progress, "steps": steps_required}))
	return result
