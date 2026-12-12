class_name RoundState
extends RefCounted

const CLOCKWISE: int = 1
const COUNTER_CLOCKWISE: int = -1

var round_index: int = 0
var machine_id: StringName = &"jaw"
## CLOCKWISE hoặc COUNTER_CLOCKWISE: chiều thứ tự lượt quanh bàn.
var direction: int = CLOCKWISE
var active_player: int = -1
var last_played_card: StringName = &""
var extra_mines: int = 0
var turn_timer: float = 0.0
## Người đi kế do thẻ Reset chọn (-1 = theo chiều thường); RuleEngine dùng rồi xóa.
var forced_next: int = -1


func serialize() -> Dictionary:
	return {
		"round_index": round_index,
		"machine_id": String(machine_id),
		"direction": direction,
		"active_player": active_player,
		"last_played_card": String(last_played_card),
		"extra_mines": extra_mines,
		"turn_timer": turn_timer,
		"forced_next": forced_next,
	}


static func deserialize(d: Dictionary) -> RoundState:
	var r: RoundState = RoundState.new()
	r.round_index = Ser.get_int(d, "round_index")
	r.machine_id = StringName(Ser.get_string(d, "machine_id", "jaw"))
	r.direction = Ser.get_int(d, "direction", CLOCKWISE)
	r.active_player = Ser.get_int(d, "active_player", -1)
	r.last_played_card = StringName(Ser.get_string(d, "last_played_card"))
	r.extra_mines = Ser.get_int(d, "extra_mines")
	r.turn_timer = Ser.get_float(d, "turn_timer")
	r.forced_next = Ser.get_int(d, "forced_next", -1)
	return r
