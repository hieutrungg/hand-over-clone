class_name BoxMachine
extends Machine
## Máy tay quay + găng. Mỗi lượt người chơi phải quay đủ `clicks_required` lần. Mỗi lần quay tăng áp suất;
## vượt ngưỡng thì mỗi lần quay có thể làm găng bật ra đấm: người quay mất 1 mạng và vòng kết thúc.
##
## Quyết định luật (spec chỉ cho mô hình số, xem tasks/T-701.md):
## - Găng đấm kết thúc vòng (giống Jaw), áp suất về 0 ở vòng mới.
## - Áp suất tích lũy qua các lượt trong vòng; không tự giảm.
## - Pressure/Transfer cộng vào số lần quay của người kế (hết hạn khi lượt người đó xong); Relief trừ của mình.
## - Weaken giảm áp suất và hệ số ngay (kéo dài hết vòng); Strengthen tăng hệ số sau khi người dùng chuyển lượt.

const CARD_PRESSURE: StringName = &"pressure"
const CARD_RELIEF: StringName = &"relief"
const CARD_WEAKEN: StringName = &"weaken"
const CARD_STRENGTHEN: StringName = &"strengthen"
const CARD_TRANSFER: StringName = &"transfer"

var clicks_required: int = 6
var threshold: float = 40.0
var gain: float = 7.0

var _cfg: Dictionary = {}
var _rng: Rng = Rng.new(0)
var _round_index: int = 0
var _tension: float = 0.0
var _multiplier: float = 1.0
var _ended: bool = false
## player_id -> cộng/trừ số lần quay của lượt đó của người ấy.
var _bonus: Dictionary = {}
var _strengthen_pending: bool = false
## Người đã dùng Transfer trong lượt hiện tại.
var _transfer_pending: bool = false
var _active: int = -1


func get_id() -> StringName:
	return &"box"


func reset_round(rng: Rng, round_index: int, _player_count: int, cfg: Dictionary) -> void:
	_rng = rng
	_round_index = round_index
	_cfg = cfg.duplicate(true)
	clicks_required = maxi(Ser.get_int(cfg, "clicks_required", 6), 1)
	threshold = Ser.get_float(cfg, "threshold", 40.0)
	gain = Ser.get_float(cfg, "gain", 7.0)
	_tension = 0.0
	_multiplier = 1.0
	_ended = false
	_bonus.clear()
	_strengthen_pending = false
	_transfer_pending = false
	_active = -1


func begin_turn(player_id: int) -> void:
	_active = player_id
	_transfer_pending = false


func presses_for_turn(player_id: int, base: int) -> int:
	var clicks: int = maxi(clicks_required + Ser.get_int(_bonus, str(player_id)), 0)
	return clicks * maxi(base, 1)


func handle_input(player_id: int, input: Dictionary) -> TurnResult:
	if _ended:
		return TurnResult.invalid("round_ended")
	if Ser.get_string(input, "action") != "crank":
		return TurnResult.invalid("unknown_action")
	_tension += gain * _multiplier
	var chance: float = punch_chance()
	var punched: bool = chance > 0.0 and _rng.chance(chance)
	var result: TurnResult = TurnResult.new()
	if punched:
		_ended = true
		result.safe = false
		result.damage = 1
		result.ended_round = true
	result.events.append(GameEvent.make(GameEvent.CRANK, {
		"player": player_id,
		"tension": snappedf(_tension, 0.1),
		"punched": punched,
		"fast": Ser.get_bool(input, "fast"),
	}))
	return result


## Xác suất găng bật ra ở lần quay kế tiếp (với áp suất hiện tại).
func punch_chance() -> float:
	return clampf((_tension - threshold) / 100.0, 0.0, 1.0)


func random_input(_rng_unused: Rng) -> Dictionary:
	if _ended:
		return {}
	return {"action": "crank"}


func turn_ended(player_id: int, presses_done: int, next_player_id: int) -> Array[GameEvent]:
	if _strengthen_pending:
		_strengthen_pending = false
		_multiplier = minf(_multiplier + Ser.get_float(_cfg, "strengthen_multiplier", 0.25), Ser.get_float(_cfg, "multiplier_max", 2.0))
	if _transfer_pending and next_player_id >= 0 and next_player_id != player_id:
		_add_bonus(next_player_id, presses_done)
	_transfer_pending = false
	_bonus.erase(str(player_id))
	var none: Array[GameEvent] = []
	return none


func supports_card(card_id: StringName) -> bool:
	return card_id in [CARD_PRESSURE, CARD_RELIEF, CARD_WEAKEN, CARD_STRENGTHEN, CARD_TRANSFER]


func apply_card(card_id: StringName, ctx: Dictionary) -> Array[GameEvent]:
	var player: int = Ser.get_int(ctx, "player", -1)
	var target: int = Ser.get_int(ctx, "target", -1)
	match card_id:
		CARD_PRESSURE:
			if target >= 0:
				_add_bonus(target, Ser.get_int(_cfg, "pressure_plus", 3))
		CARD_RELIEF:
			_add_bonus(player, -Ser.get_int(_cfg, "relief_minus", 3))
		CARD_WEAKEN:
			_tension = maxf(_tension - Ser.get_float(_cfg, "weaken_tension", 10.0), 0.0)
			_multiplier = maxf(_multiplier - Ser.get_float(_cfg, "weaken_multiplier", 0.15), Ser.get_float(_cfg, "multiplier_min", 0.5))
		CARD_STRENGTHEN:
			_strengthen_pending = true
		CARD_TRANSFER:
			_transfer_pending = true
	var none: Array[GameEvent] = []
	return none


func public_view() -> Dictionary:
	return {
		"id": "box",
		"tension": snappedf(_tension, 0.1),
		"threshold": threshold,
		"multiplier": snappedf(_multiplier, 0.01),
		"clicks_required": clicks_required,
		"ended": _ended,
	}


func private_view(_player_id: int) -> Dictionary:
	return {}


func serialize() -> Dictionary:
	return {
		"id": "box",
		"round_index": _round_index,
		"tension": _tension,
		"multiplier": _multiplier,
		"ended": _ended,
		"bonus": _bonus.duplicate(true),
		"strengthen_pending": _strengthen_pending,
		"transfer_pending": _transfer_pending,
	}


func _add_bonus(player_id: int, amount: int) -> void:
	var key: String = str(player_id)
	_bonus[key] = Ser.get_int(_bonus, key) + amount
