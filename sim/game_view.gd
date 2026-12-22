class_name GameView
extends RefCounted
## Ảnh chụp trạng thái ván dành cho MỘT người chơi: chỉ gồm thứ người đó được phép biết.
## Không có vị trí mìn, không có thẻ của người khác (chỉ số lượng), không có seed.
## Cảnh và HUD chỉ đọc GameView, nên chơi một mình và chơi mạng dùng chung một đường.

var my_id: int = -1
var phase: int = RuleEngine.Phase.IDLE
var round_index: int = 0
var direction: int = RoundState.CLOCKWISE
var active_player: int = -1
var last_played_card: StringName = &""
var turn_timer: float = 0.0
var turn_seconds: float = 0.0
var presses_done: int = 0
var presses_required: int = 1
var played_this_turn: int = 0
var infant_target: int = -1
var winner_id: int = -1
## Mỗi phần tử: {id, name, seat, lives, hands_lost, alive, ghost, card_count, effects: [String]}
var players: Array[Dictionary] = []
var my_cards: Array[StringName] = []
## Các thẻ trong tay mà người này dùng được ngay bây giờ.
var playable: Array[StringName] = []
var draft_stage: String = RuleEngine.STAGE_DONE
var draft_need: int = 0
var draft_offered: Array[StringName] = []
## machine.public_view() (không chứa thông tin ẩn).
var machine: Dictionary = {}
## machine.private_view(my_id)["known"]: {chỉ số (String): "mine" | "safe"}.
var known: Dictionary = {}
## Lời thì thầm còn lại của mình (chỉ ghost mới > 0).
var whispers_left: int = 0
## Người mà mình (ghost) đang cược sẽ thắng, -1 nếu chưa cược.
var my_bet: int = -1


static func from_engine(engine: RuleEngine, player_id: int) -> GameView:
	var v: GameView = GameView.new()
	var round_state: RoundState = engine.match_state.round_state
	v.my_id = player_id
	v.phase = engine.phase
	v.round_index = round_state.round_index
	v.direction = round_state.direction
	v.active_player = round_state.active_player
	v.last_played_card = round_state.last_played_card
	v.turn_timer = round_state.turn_timer
	v.turn_seconds = Ser.get_float(engine.match_state.settings, "turn_seconds", 30.0)
	v.presses_done = engine.presses_done()
	v.presses_required = engine.presses_required()
	v.played_this_turn = engine.played_this_turn()
	v.infant_target = engine.infant_target()
	v.winner_id = engine.winner_id
	for p: PlayerState in engine.match_state.players:
		var tags: Array[String] = []
		for e: Dictionary in p.effects:
			tags.append(Ser.get_string(e, "id"))
		v.players.append({
			"id": p.id,
			"name": p.player_name,
			"seat": p.seat,
			"lives": p.lives,
			"hands_lost": p.hands_lost,
			"alive": p.alive,
			"ghost": p.ghost,
			"card_count": p.cards.size(),
			"effects": tags,
		})
	var me: PlayerState = engine.match_state.player_by_id(player_id)
	if me != null:
		v.my_cards = me.cards.duplicate()
		v.playable = _playable_cards(engine, me)
		v.draft_stage = engine.draft_stage(player_id)
		v.draft_need = engine.draft_need(player_id)
		v.draft_offered = engine.draft_offered(player_id)
		v.known = Ser.get_dict(engine.machine.private_view(player_id), "known").duplicate(true)
		v.whispers_left = engine.whispers_left(player_id)
		v.my_bet = engine.bet_of(player_id)
	v.machine = engine.machine.public_view().duplicate(true)
	return v


static func _playable_cards(engine: RuleEngine, me: PlayerState) -> Array[StringName]:
	var result: Array[StringName] = []
	if engine.phase != RuleEngine.Phase.TURN or engine.active_player() != me.id:
		return result
	if engine.presses_done() > 0 or engine.infant_target() >= 0:
		return result
	var max_cards: int = Ser.get_int(engine.match_state.settings, "max_cards_per_turn", 2)
	for id: StringName in me.cards:
		if result.has(id):
			continue
		if CardEffects.check_play(engine.cc, me.id, id, engine.played_this_turn(), max_cards).is_empty():
			result.append(id)
	return result


func player(id: int) -> Dictionary:
	for p: Dictionary in players:
		if Ser.get_int(p, "id", -1) == id:
			return p
	return {}


func player_name(id: int) -> String:
	return Ser.get_string(player(id), "name", "?")


func is_over() -> bool:
	return phase == RuleEngine.Phase.MATCH_OVER


func is_my_turn() -> bool:
	return phase == RuleEngine.Phase.TURN and active_player == my_id


func names() -> Dictionary:
	var result: Dictionary = {}
	for p: Dictionary in players:
		result[Ser.get_int(p, "id", -1)] = Ser.get_string(p, "name")
	return result


func alive_count() -> int:
	var n: int = 0
	for p: Dictionary in players:
		if Ser.get_bool(p, "alive"):
			n += 1
	return n


## "jaw" hoặc "box" (rỗng nếu chưa có thông tin máy).
func machine_id() -> String:
	return Ser.get_string(machine, "id")


## Chỉ số các nút còn "up" (bấm được).
func open_buttons() -> Array[int]:
	var result: Array[int] = []
	var buttons: Array = Ser.get_array(machine, "buttons")
	for i: int in buttons.size():
		if str(buttons[i]) == "up":
			result.append(i)
	return result


func to_dict() -> Dictionary:
	return {
		"my_id": my_id,
		"phase": phase,
		"round_index": round_index,
		"direction": direction,
		"active_player": active_player,
		"last_played_card": String(last_played_card),
		"turn_timer": turn_timer,
		"turn_seconds": turn_seconds,
		"presses_done": presses_done,
		"presses_required": presses_required,
		"played_this_turn": played_this_turn,
		"infant_target": infant_target,
		"winner_id": winner_id,
		"players": players.duplicate(true),
		"my_cards": _names(my_cards),
		"playable": _names(playable),
		"draft_stage": draft_stage,
		"draft_need": draft_need,
		"draft_offered": _names(draft_offered),
		"machine": machine.duplicate(true),
		"known": known.duplicate(true),
		"whispers_left": whispers_left,
		"my_bet": my_bet,
	}


static func from_dict(d: Dictionary) -> GameView:
	var v: GameView = GameView.new()
	v.my_id = Ser.get_int(d, "my_id", -1)
	v.phase = Ser.get_int(d, "phase")
	v.round_index = Ser.get_int(d, "round_index")
	v.direction = Ser.get_int(d, "direction", RoundState.CLOCKWISE)
	v.active_player = Ser.get_int(d, "active_player", -1)
	v.last_played_card = StringName(Ser.get_string(d, "last_played_card"))
	v.turn_timer = Ser.get_float(d, "turn_timer")
	v.turn_seconds = Ser.get_float(d, "turn_seconds")
	v.presses_done = Ser.get_int(d, "presses_done")
	v.presses_required = Ser.get_int(d, "presses_required", 1)
	v.played_this_turn = Ser.get_int(d, "played_this_turn")
	v.infant_target = Ser.get_int(d, "infant_target", -1)
	v.winner_id = Ser.get_int(d, "winner_id", -1)
	for p: Variant in Ser.get_array(d, "players"):
		if p is Dictionary:
			var entry: Dictionary = p
			v.players.append(entry.duplicate(true))
	v.my_cards = _ids(Ser.get_array(d, "my_cards"))
	v.playable = _ids(Ser.get_array(d, "playable"))
	v.draft_stage = Ser.get_string(d, "draft_stage", RuleEngine.STAGE_DONE)
	v.draft_need = Ser.get_int(d, "draft_need")
	v.draft_offered = _ids(Ser.get_array(d, "draft_offered"))
	v.machine = Ser.get_dict(d, "machine").duplicate(true)
	v.known = Ser.get_dict(d, "known").duplicate(true)
	v.whispers_left = Ser.get_int(d, "whispers_left")
	v.my_bet = Ser.get_int(d, "my_bet", -1)
	return v


static func _names(ids: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in ids:
		result.append(String(id))
	return result


static func _ids(raw: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for v: Variant in raw:
		result.append(StringName(str(v)))
	return result


func is_ghost() -> bool:
	return Ser.get_bool(player(my_id), "ghost")
