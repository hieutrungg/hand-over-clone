class_name JawMachine
extends Machine
## Máy hàm: lưới nút, mìn ẩn. Bấm mìn thì hàm đóng, kết thúc vòng.

const STATE_UP: String = "up"
const STATE_SAFE: String = "safe"
const STATE_MINE: String = "mine"

const CARD_SABOTAGE: StringName = &"sabotage"
const CARD_REMOVAL: StringName = &"removal"
const CARD_MIX_UP: StringName = &"mix_up"
const CARD_SCAN: StringName = &"scan"
const CARD_HINT: StringName = &"hint"
const CARD_REVERSE: StringName = &"reverse"

var rows: int = 3
var cols: int = 6

var _rng: Rng = Rng.new(0)
var _round_index: int = 0
var _pressed: Array[bool] = []
var _mine: Array[bool] = []
var _ended: bool = false
## player_id -> { index -> "mine" | "safe" }, hết hạn ở begin_turn kế tiếp.
var _knowledge: Dictionary = {}


func get_id() -> StringName:
	return &"jaw"


func reset_round(rng: Rng, round_index: int, player_count: int, cfg: Dictionary) -> void:
	_rng = rng
	_round_index = round_index
	rows = maxi(Ser.get_int(cfg, "rows", 3), 1)
	cols = maxi(Ser.get_int(cfg, "cols", 6), 2)
	var total: int = rows * cols
	var mines: int = Ser.get_int(cfg, "mines", 1)
	var extra_at: int = Ser.get_int(cfg, "endgame_extra_mine_at", 0)
	if extra_at > 0 and player_count <= extra_at:
		mines += 1
	mines = clampi(mines, 1, total - 1)
	_pressed = []
	_mine = []
	for i: int in total:
		_pressed.append(false)
		_mine.append(false)
	var order: Array[int] = []
	for i: int in total:
		order.append(i)
	_rng.shuffle(order)
	for k: int in mines:
		_mine[order[k]] = true
	_ended = false
	_knowledge.clear()


func begin_turn(_player_id: int) -> void:
	_knowledge.clear()


func handle_input(player_id: int, input: Dictionary) -> TurnResult:
	if _ended:
		return TurnResult.invalid("round_ended")
	if Ser.get_string(input, "action") != "press":
		return TurnResult.invalid("unknown_action")
	var index: int = Ser.get_int(input, "index", -1)
	if index < 0 or index >= _pressed.size():
		return TurnResult.invalid("bad_index")
	if _pressed[index]:
		return TurnResult.invalid("already_pressed")

	_pressed[index] = true
	var result: TurnResult = TurnResult.new()
	var is_mine: bool = _mine[index]
	if is_mine:
		_ended = true
		result.safe = false
		result.damage = 1
		result.ended_round = true
	result.events.append(GameEvent.make(GameEvent.BUTTON_PRESSED, {
		"player": player_id,
		"index": index,
		"result": STATE_MINE if is_mine else STATE_SAFE,
	}))
	return result


func random_input(rng: Rng) -> Dictionary:
	var slots: Array[int] = _unpressed_indices()
	if _ended or slots.is_empty():
		return {}
	return {"action": "press", "index": slots[rng.pick_index(slots.size())]}


func supports_card(card_id: StringName) -> bool:
	return card_id in [CARD_SABOTAGE, CARD_REMOVAL, CARD_MIX_UP, CARD_SCAN, CARD_HINT, CARD_REVERSE]


func apply_card(card_id: StringName, ctx: Dictionary) -> Array[GameEvent]:
	var player: int = Ser.get_int(ctx, "player", -1)
	match card_id:
		CARD_SABOTAGE:
			_sabotage()
		CARD_REMOVAL:
			_removal()
		CARD_MIX_UP:
			_mix_up()
		CARD_SCAN:
			return _scan(player)
		CARD_HINT:
			return _hint(player)
		CARD_REVERSE:
			return _reverse(Ser.get_int(ctx, "direction", RoundState.CLOCKWISE))
	return []


func public_view() -> Dictionary:
	var states: Array[String] = []
	for i: int in _pressed.size():
		states.append(_state_of(i))
	return {
		"id": "jaw",
		"rows": rows,
		"cols": cols,
		"buttons": states,
		"ended": _ended,
	}


func private_view(player_id: int) -> Dictionary:
	var known: Dictionary = {}
	var mine_knowledge: Dictionary = _peek_knowledge(_knowledge, player_id)
	for key: Variant in mine_knowledge.keys():
		known[str(key)] = mine_knowledge[key]
	return {"known": known}


func serialize() -> Dictionary:
	var knowledge_out: Dictionary = {}
	for player_key: Variant in _knowledge.keys():
		var inner: Dictionary = {}
		var per_player: Dictionary = _peek_knowledge(_knowledge, player_key)
		for index_key: Variant in per_player.keys():
			inner[str(index_key)] = per_player[index_key]
		knowledge_out[str(player_key)] = inner
	return {
		"id": "jaw",
		"rows": rows,
		"cols": cols,
		"round_index": _round_index,
		"ended": _ended,
		"pressed": _pressed.duplicate(),
		"mines": _mine.duplicate(),
		"knowledge": knowledge_out,
	}


## CHỈ host/test: danh sách chỉ số mìn hiện tại (kể cả đã nổ).
func mine_indices() -> Array[int]:
	var result: Array[int] = []
	for i: int in _mine.size():
		if _mine[i]:
			result.append(i)
	return result


func button_count() -> int:
	return _pressed.size()


func _state_of(index: int) -> String:
	if not _pressed[index]:
		return STATE_UP
	return STATE_MINE if _mine[index] else STATE_SAFE


func _unpressed_indices() -> Array[int]:
	var result: Array[int] = []
	for i: int in _pressed.size():
		if not _pressed[i]:
			result.append(i)
	return result


## Đọc không làm thay đổi state.
static func _peek_knowledge(all: Dictionary, player_id: Variant) -> Dictionary:
	var v: Variant = all.get(player_id)
	if v is Dictionary:
		var existing: Dictionary = v
		return existing
	return {}


## Dùng khi ghi: tạo mục của người chơi nếu chưa có.
func _knowledge_for(player_id: int) -> Dictionary:
	if not _knowledge.has(player_id):
		_knowledge[player_id] = {}
	return _peek_knowledge(_knowledge, player_id)


## Thêm một mìn vào nút chưa bấm và chưa là mìn. Không còn chỗ thì không làm gì.
func _sabotage() -> void:
	if _ended:
		return
	var candidates: Array[int] = []
	for i: int in _unpressed_indices():
		if not _mine[i]:
			candidates.append(i)
	if candidates.is_empty():
		return
	_mine[candidates[_rng.pick_index(candidates.size())]] = true


## Gỡ một mìn ngẫu nhiên, chỉ khi còn ít nhất hai mìn chưa nổ.
func _removal() -> void:
	if _ended:
		return
	var live_mines: Array[int] = []
	for i: int in _unpressed_indices():
		if _mine[i]:
			live_mines.append(i)
	if live_mines.size() < 2:
		return
	var removed: int = live_mines[_rng.pick_index(live_mines.size())]
	_mine[removed] = false
	# Ai đang biết đây là mìn thì phải thấy nó đã an toàn.
	for player: Variant in _knowledge.keys():
		var known: Dictionary = _peek_knowledge(_knowledge, player)
		if known.has(removed):
			known[removed] = STATE_SAFE


## Hoán vị vai trò (mìn/an toàn) giữa các nút chưa bấm; nút đã bấm giữ nguyên. Xóa mọi hiểu biết đã có.
func _mix_up() -> void:
	if _ended:
		return
	var slots: Array[int] = _unpressed_indices()
	var roles: Array[bool] = []
	for i: int in slots:
		roles.append(_mine[i])
	_rng.shuffle(roles)
	for k: int in slots.size():
		_mine[slots[k]] = roles[k]
	_knowledge.clear()


## Bỏ các nút người chơi đã biết; biết hết rồi thì giữ nguyên.
func _prefer_unknown(slots: Array[int], player: int) -> Array[int]:
	var known: Dictionary = _peek_knowledge(_knowledge, player)
	var fresh: Array[int] = slots.filter(func(i: int) -> bool: return not known.has(i))
	return slots if fresh.is_empty() else fresh


func _scan(player: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var slots: Array[int] = _unpressed_indices()
	if _ended or slots.is_empty():
		return events
	slots = _prefer_unknown(slots, player)
	var index: int = slots[_rng.pick_index(slots.size())]
	var state: String = STATE_MINE if _mine[index] else STATE_SAFE
	_knowledge_for(player)[index] = state
	events.append(GameEvent.make(GameEvent.SCAN_RESULT, {"index": index, "state": state}, player))
	return events


func _hint(player: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var live_mines: Array[int] = []
	for i: int in _unpressed_indices():
		if _mine[i]:
			live_mines.append(i)
	if _ended or live_mines.is_empty():
		return events
	live_mines = _prefer_unknown(live_mines, player)
	var index: int = live_mines[_rng.pick_index(live_mines.size())]
	_knowledge_for(player)[index] = STATE_MINE
	events.append(GameEvent.make(GameEvent.HINT_RESULT, {"index": index}, player))
	return events


## Đảo chiều lượt quanh bàn; RuleEngine áp giá trị mới vào RoundState.
func _reverse(current_direction: int) -> Array[GameEvent]:
	var new_direction: int = RoundState.COUNTER_CLOCKWISE if current_direction >= 0 else RoundState.CLOCKWISE
	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.DIRECTION_CHANGED, {"direction": new_direction}))
	return events
