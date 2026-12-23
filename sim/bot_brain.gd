class_name BotBrain
extends RefCounted
## Bot chơi qua đúng đường lệnh của người chơi. Chỉ đọc thông tin người đó được thấy:
## tay mình, mạng mọi người, public_view và private_view của mình.

const RANDOM: String = "random"
const BASIC: String = "basic"

## Điểm ưu tiên khi chọn thẻ ở màn draft (kiểu basic).
const CARD_SCORES: Dictionary = {
	"rescue": 9, "scan": 8, "hint": 8, "cleanse": 6, "double_turn": 7, "trap": 6, "silence": 6,
	"steal": 5, "removal": 5, "bound": 4, "pass": 5, "sabotage": 4, "shuffle": 3, "reverse": 3,
	"reset": 3, "mix_up": 2, "mimic": 2, "return": 2, "replacement": 2, "event": 2, "heal": 6,
	"pressure": 5, "relief": 5, "weaken": 4, "strengthen": 3, "transfer": 4,
	"shorten": 6, "stretch": 5, "echo": 2,
}

var kind: String = BASIC
var rng: Rng
## Xác suất bấm F kịp khi bị đứa trẻ tấn công.
var reaction: float = 0.9


func _init(p_kind: String = BASIC, p_seed: int = 0) -> void:
	kind = p_kind
	rng = Rng.new(p_seed)
	if kind == RANDOM:
		reaction = 0.5


## Người phải ra lệnh tiếp theo; -1 nếu không ai (hết trận hoặc chưa bắt đầu).
static func who_must_act(engine: RuleEngine) -> int:
	if engine.phase == RuleEngine.Phase.IDLE or engine.phase == RuleEngine.Phase.MATCH_OVER:
		return -1
	var infant: int = engine.infant_target()
	if infant >= 0:
		return infant
	if engine.phase == RuleEngine.Phase.DRAFT:
		for p: PlayerState in engine.match_state.alive_players():
			if engine.draft_stage(p.id) != RuleEngine.STAGE_DONE:
				return p.id
		return -1
	return engine.active_player()


## Lệnh tiếp theo của `player_id`, hoặc {} nếu người đó không cần làm gì.
func command_for(engine: RuleEngine, player_id: int) -> Dictionary:
	if engine.infant_target() == player_id:
		return {"type": "infant_response", "player": player_id, "in_time": rng.chance(reaction)}
	if engine.phase == RuleEngine.Phase.DRAFT:
		return _draft_command(engine, player_id)
	if engine.phase == RuleEngine.Phase.TURN and engine.active_player() == player_id:
		return _turn_command(engine, player_id)
	return {}


# ---------------------------------------------------------------- draft

func _draft_command(engine: RuleEngine, player_id: int) -> Dictionary:
	var stage: String = engine.draft_stage(player_id)
	if stage == RuleEngine.STAGE_CHOICE:
		var keep: bool = true if kind == BASIC else rng.chance(0.5)
		return {"type": "choose_keep_replace", "player": player_id, "choice": "KEEP" if keep else "REPLACE"}
	if stage != RuleEngine.STAGE_PICK:
		return {}
	var offered: Array[StringName] = engine.draft_offered(player_id)
	var order: Array[int] = []
	for i: int in offered.size():
		order.append(i)
	rng.shuffle(order)
	if kind == BASIC:
		order.sort_custom(func(a: int, b: int) -> bool: return _score(offered[a]) > _score(offered[b]))
	var picked: Array[int] = []
	for i: int in engine.draft_need(player_id):
		picked.append(order[i])
	return {"type": "pick_cards", "player": player_id, "indices": picked}


func _score(id: StringName) -> int:
	return Ser.get_int(CARD_SCORES, String(id), 1)


# ---------------------------------------------------------------- lượt

func _turn_command(engine: RuleEngine, player_id: int) -> Dictionary:
	var me: PlayerState = engine.match_state.player_by_id(player_id)
	if not engine.has_acted():
		var card: StringName = _choose_card(engine, me)
		if card != &"":
			return {"type": "use_card", "player": player_id, "card_id": String(card)}
	return {"type": "press", "player": player_id, "input": _choose_press(engine, me)}


func _playable(engine: RuleEngine, me: PlayerState) -> Array[StringName]:
	var result: Array[StringName] = []
	var max_cards: int = Ser.get_int(engine.match_state.settings, "max_cards_per_turn", 2)
	for id: StringName in me.cards:
		if result.has(id):
			continue
		if CardEffects.check_play(engine.cc, me.id, id, engine.played_this_turn(), max_cards).is_empty():
			result.append(id)
	return result


func _choose_card(engine: RuleEngine, me: PlayerState) -> StringName:
	var playable: Array[StringName] = _playable(engine, me)
	if playable.is_empty():
		return &""
	if kind == RANDOM:
		if rng.chance(0.4):
			return playable[rng.pick_index(playable.size())]
		return &""
	return _choose_card_basic(engine, me, playable)


func _choose_card_basic(engine: RuleEngine, me: PlayerState, playable: Array[StringName]) -> StringName:
	var risk: float = _risk(engine, me)
	var wants: Array[StringName] = []
	for status: StringName in CardEffects.BAD_STATUSES:
		if CardEffects.has_status(me, status):
			wants.append(&"cleanse")
	if risk >= 0.33:
		wants.append(&"rescue")
		if not CardEffects.has_status(me, CardEffects.BOUND):
			wants.append(&"pass")
		wants.append(&"mix_up")
	if _known(engine, me).is_empty():
		wants.append(&"hint")
		wants.append(&"scan")
	if _mines_estimate(engine) >= 2:
		wants.append(&"removal")
	var attacks: Array[StringName] = [&"double_turn", &"trap", &"silence", &"bound", &"steal", &"shuffle", &"sabotage"]
	for id: StringName in attacks:
		if rng.chance(0.7):
			wants.append(id)
	var pub: Dictionary = engine.machine.public_view()
	if Ser.get_string(pub, "id") == "box":
		var tension: float = Ser.get_float(pub, "tension")
		var limit: float = Ser.get_float(pub, "threshold", 40.0)
		if tension + Ser.get_float(Ser.get_dict(engine.match_state.settings, "box"), "gain", 7.0) * float(engine.presses_required()) >= limit:
			wants.append(&"relief")
			wants.append(&"weaken")
		for id: StringName in [&"pressure", &"transfer", &"strengthen"]:
			if rng.chance(0.6):
				wants.append(id)
	if Ser.get_string(pub, "id") == "simon":
		wants.append(&"shorten")
		if rng.chance(0.6):
			wants.append(&"stretch")
	for id: StringName in [&"reverse", &"reset", &"return", &"mimic", &"event", &"echo"]:
		if rng.chance(0.2):
			wants.append(id)
	if me.cards.size() >= 4 and rng.chance(0.3):
		wants.append(&"replacement")
	for id: StringName in wants:
		if playable.has(id):
			return id
	return &""


# ---------------------------------------------------------------- bấm nút (Jaw)

## Số mìn ước lượng còn lại: cấu hình + mìn cuối trận. Bot không biết Sabotage đã thêm bao nhiêu.
func _mines_estimate(engine: RuleEngine) -> int:
	if engine.machine.get_id() != &"jaw":
		return 0
	var cfg: Dictionary = engine.machine_config()
	var mines: int = Ser.get_int(cfg, "mines", 1)
	var extra_at: int = Ser.get_int(cfg, "endgame_extra_mine_at", 0)
	if extra_at > 0 and engine.match_state.alive_players().size() <= extra_at:
		mines += 1
	return mines


## index (String) -> "mine" | "safe" mà người chơi biết nhờ Scan/Hint.
func _known(engine: RuleEngine, me: PlayerState) -> Dictionary:
	return Ser.get_dict(engine.machine.private_view(me.id), "known")


func _unpressed(engine: RuleEngine) -> Array[int]:
	var result: Array[int] = []
	var buttons: Array = Ser.get_array(engine.machine.public_view(), "buttons")
	for i: int in buttons.size():
		if str(buttons[i]) == JawMachine.STATE_UP:
			result.append(i)
	return result


## Xác suất dính mìn nếu bấm một nút chưa biết.
func _risk(engine: RuleEngine, me: PlayerState) -> float:
	var open: Array[int] = _unpressed(engine)
	if open.is_empty():
		return 0.0
	var known: Dictionary = _known(engine, me)
	var known_mines: int = 0
	var known_safe: int = 0
	for key: Variant in known.keys():
		var state: String = str(known[key])
		if state == JawMachine.STATE_MINE:
			known_mines += 1
		elif state == JawMachine.STATE_SAFE:
			known_safe += 1
	if known_safe > 0:
		return 0.0
	var unknown: int = open.size() - known_mines
	if unknown <= 0:
		return 1.0
	return clampf(float(_mines_estimate(engine) - known_mines) / float(unknown), 0.0, 1.0)


func _choose_press(engine: RuleEngine, me: PlayerState) -> Dictionary:
	if engine.machine.get_id() == &"wire":
		return {"action": WireMachine.ACTION_AUTO_RUN}
	if engine.machine.get_id() == &"doll":
		return {"action": DollMachine.ACTION_AUTO_RUN}
	if engine.machine.get_id() == &"simon":
		return {"action": SimonMachine.ACTION_AUTO_RUN}
	if engine.machine.get_id() != &"jaw":
		return engine.machine.random_input(rng)
	var open: Array[int] = _unpressed(engine)
	if open.is_empty():
		return {}
	if kind == RANDOM:
		return {"action": "press", "index": open[rng.pick_index(open.size())]}
	var known: Dictionary = _known(engine, me)
	var safe: Array[int] = []
	var unknown: Array[int] = []
	for i: int in open:
		var state: String = str(known.get(str(i), ""))
		if state == JawMachine.STATE_SAFE:
			safe.append(i)
		elif state != JawMachine.STATE_MINE:
			unknown.append(i)
	var pool: Array[int] = safe
	if pool.is_empty():
		pool = unknown
	if pool.is_empty():
		pool = open
	return {"action": "press", "index": pool[rng.pick_index(pool.size())]}
