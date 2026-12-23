class_name CardEffects
extends RefCounted
## Hiệu ứng của thẻ. Mỗi `effect` trong cards.json là một hàm ở đây; thêm thẻ không sửa RuleEngine.
## Phạm vi: dùng thẻ (check_play/play), hết hạn hiệu ứng (on_turn_end/on_round_end), kết quả Event.
## KHÔNG làm: kiểm lượt/pha, giờ lượt, chia thẻ đầu vòng (việc của RuleEngine).

# Tên trạng thái lưu trong PlayerState.effects
const SILENCE: StringName = &"silence"
const BOUND: StringName = &"bound"
const TRAP: StringName = &"trap"
const DOUBLE_TURN: StringName = &"double_turn"
const RESCUE: StringName = &"rescue"
const RETURN: StringName = &"return"
const PASS: StringName = &"pass"
const SABOTAGE: StringName = &"sabotage"
const INFANT_ATTACK: StringName = &"infant_attack"

## Cleanse gỡ các hiệu ứng này (không gỡ mìn).
const BAD_STATUSES: Array[StringName] = [&"silence", &"bound", &"trap", &"double_turn"]

const EFFECT_NAMES: Array[StringName] = [
	&"machine", &"status", &"sabotage", &"pass", &"cleanse", &"heal",
	&"steal", &"shuffle", &"replacement", &"mimic", &"reset", &"event",
]


static func is_known_effect(effect: StringName) -> bool:
	return EFFECT_NAMES.has(effect)


# ---------------------------------------------------------------- trạng thái

static func has_status(p: PlayerState, id: StringName) -> bool:
	for e: Dictionary in p.effects:
		if Ser.get_string(e, "id") == String(id):
			return true
	return false


## false nếu bị bỏ qua vì đã có và không cộng dồn được.
static func add_status(p: PlayerState, id: StringName, expires: String, extra: Dictionary, stackable: bool) -> bool:
	if not stackable and has_status(p, id):
		return false
	var entry: Dictionary = extra.duplicate(true)
	entry["id"] = String(id)
	entry["expires"] = expires
	p.effects.append(entry)
	return true


static func remove_statuses(p: PlayerState, ids: Array[StringName]) -> int:
	var kept: Array[Dictionary] = []
	var removed: int = 0
	for e: Dictionary in p.effects:
		var effect_id: String = Ser.get_string(e, "id")
		var drop: bool = false
		for id: StringName in ids:
			if effect_id == String(id):
				drop = true
		if drop:
			removed += 1
		else:
			kept.append(e)
	p.effects = kept
	return removed


static func _expire(p: PlayerState, expires: String) -> void:
	var kept: Array[Dictionary] = []
	for e: Dictionary in p.effects:
		if Ser.get_string(e, "expires") != expires:
			kept.append(e)
	p.effects = kept


# ---------------------------------------------------------------- dùng thẻ

## Chuỗi lỗi, rỗng nếu được phép. RuleEngine kiểm thêm đúng lượt và đúng pha.
static func check_play(cc: CardContext, user_id: int, card_id: StringName, played_this_turn: int, max_per_turn: int) -> String:
	var user: PlayerState = cc.match_state.player_by_id(user_id)
	if user == null:
		return "no_such_player"
	if not user.alive:
		return "dead"
	var def: CardDef = cc.registry.get_def(card_id)
	if def == null:
		return "unknown_card"
	if not user.cards.has(card_id):
		return "not_in_hand"
	if not def.supports_machine(cc.machine.get_id()):
		return "unsupported_machine"
	if has_status(user, SILENCE) and def.effect != &"cleanse":
		return "silenced"
	if played_this_turn >= max_per_turn:
		return "card_limit"
	return ""


## Dùng một thẻ trong tay người chơi. Giả định check_play đã đạt.
static func play(cc: CardContext, user_id: int, card_id: StringName) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var user: PlayerState = cc.match_state.player_by_id(user_id)
	var def: CardDef = cc.registry.get_def(card_id)
	if user == null or def == null:
		return events
	var hand_index: int = user.cards.find(card_id)
	if hand_index < 0:
		return events
	user.cards.remove_at(hand_index)

	var round_state: RoundState = cc.match_state.round_state
	var previous: StringName = round_state.last_played_card

	# Return: thẻ kế tiếp quay về tay, trừ Return và Event. Cờ bị dùng hết dù có trả hay không.
	var comes_back: bool = false
	if has_status(user, RETURN):
		remove_statuses(user, [RETURN])
		comes_back = card_id != &"return" and card_id != &"event"

	var used_data: Dictionary = {"player": user.id, "card_id": String(card_id)}
	var copied: CardDef = _mimic_source(cc, def, previous)
	if copied != null:
		used_data["copied"] = String(copied.id)
	events.append(GameEvent.make(GameEvent.CARD_USED, used_data))

	round_state.last_played_card = card_id
	events.append_array(_apply(cc, user, def, copied))

	if comes_back:
		user.cards.append(card_id)
	return events


static func _mimic_source(cc: CardContext, def: CardDef, previous: StringName) -> CardDef:
	if def.effect != &"mimic" or previous == &"":
		return null
	var source: CardDef = cc.registry.get_def(previous)
	if source == null or source.effect == &"mimic":
		return null
	return source


static func _apply(cc: CardContext, user: PlayerState, def: CardDef, copied: CardDef) -> Array[GameEvent]:
	match def.effect:
		&"machine":
			return _machine(cc, user, def)
		&"status":
			return _status(cc, user, def)
		&"sabotage":
			add_status(user, SABOTAGE, "turn_end", {}, true)
		&"pass":
			_pass(user)
		&"cleanse":
			remove_statuses(user, BAD_STATUSES)
		&"heal":
			_heal(cc, user)
		&"steal":
			return _steal(cc, user)
		&"shuffle":
			_shuffle(cc, user)
		&"replacement":
			user.cards = _random_hand(cc, user, user.cards.size())
		&"mimic":
			if copied != null:
				return _apply(cc, user, copied, null)
		&"reset":
			_reset(cc)
		&"event":
			return _event(cc, def)
	return []


## Người sống kế tiếp theo chiều hiện tại; -1 nếu không có ai khác.
static func _next_target(cc: CardContext, user: PlayerState) -> int:
	var next_id: int = cc.match_state.next_alive_id(user.id, cc.match_state.round_state.direction)
	if next_id == user.id:
		return -1
	return next_id


static func _machine(cc: CardContext, user: PlayerState, def: CardDef) -> Array[GameEvent]:
	if not cc.machine.supports_card(def.id):
		return []
	var round_state: RoundState = cc.match_state.round_state
	var ctx: Dictionary = {
		"player": user.id,
		"direction": round_state.direction,
		"target": _next_target(cc, user),
	}
	var events: Array[GameEvent] = cc.machine.apply_card(def.id, ctx)
	for e: GameEvent in events:
		if e.type == GameEvent.DIRECTION_CHANGED:
			round_state.direction = Ser.get_int(e.data, "direction", round_state.direction)
	return events


static func _status(cc: CardContext, user: PlayerState, def: CardDef) -> Array[GameEvent]:
	var status_id: StringName = StringName(Ser.get_string(def.params, "status"))
	var target: PlayerState = user
	if def.target == "next":
		var target_id: int = _next_target(cc, user)
		if target_id < 0:
			return []
		target = cc.match_state.player_by_id(target_id)
	var extra: Dictionary = def.params.duplicate(true)
	extra.erase("status")
	var expires: String = "round_end" if def.duration == "round_end" else "turn_end"
	add_status(target, status_id, expires, extra, def.stackable)
	return []


## Bound vô hiệu hóa thẻ bỏ lượt.
static func _pass(user: PlayerState) -> void:
	if has_status(user, BOUND):
		return
	add_status(user, PASS, "turn_end", {}, false)


static func _max_lives(cc: CardContext) -> int:
	return Ser.get_int(cc.match_state.settings, "lives", 2)


static func _heal(cc: CardContext, user: PlayerState) -> void:
	if user.lives >= _max_lives(cc):
		return
	user.lives += 1
	user.hands_lost = maxi(user.hands_lost - 1, 0)


static func _steal(cc: CardContext, user: PlayerState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var victims: Array[PlayerState] = []
	for p: PlayerState in cc.match_state.alive_players():
		if p.id != user.id and not p.cards.is_empty():
			victims.append(p)
	if victims.is_empty():
		return events
	var victim: PlayerState = victims[cc.rng.pick_index(victims.size())]
	var taken: StringName = victim.cards[cc.rng.pick_index(victim.cards.size())]
	victim.cards.remove_at(victim.cards.find(taken))
	user.cards.append(taken)
	events.append(GameEvent.make(GameEvent.STEAL_RESULT, {"card_id": String(taken)}, user.id))
	events.append(GameEvent.make(GameEvent.STOLEN_NOTICE, {"card_id": String(taken)}, victim.id))
	return events


static func _random_hand(cc: CardContext, owner: PlayerState, size: int) -> Array[StringName]:
	var full_health: bool = owner.lives >= _max_lives(cc)
	var hand: Array[StringName] = []
	for i: int in size:
		var id: StringName = cc.registry.draw_card(cc.rng, cc.machine.get_id(), full_health)
		if id != &"":
			hand.append(id)
	return hand


static func _shuffle(cc: CardContext, user: PlayerState) -> void:
	for p: PlayerState in cc.match_state.alive_players():
		if p.id != user.id:
			p.cards = _random_hand(cc, p, p.cards.size())


static func _reset(cc: CardContext) -> void:
	var alive: Array[PlayerState] = cc.match_state.alive_players()
	if alive.is_empty():
		return
	cc.match_state.round_state.forced_next = alive[cc.rng.pick_index(alive.size())].id


# ---------------------------------------------------------------- Event

static func _event(cc: CardContext, def: CardDef) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var alive: Array[PlayerState] = cc.match_state.alive_players()
	if alive.is_empty():
		return events
	var kind: String = String(cc.force_event_kind)
	if kind.is_empty():
		var kinds: Array = Ser.get_array(def.params, "kinds")
		if kinds.is_empty():
			return events
		kind = str(kinds[cc.rng.pick_index(kinds.size())])
	match kind:
		"gunman":
			var victim: PlayerState = alive[cc.rng.pick_index(alive.size())]
			events.append(GameEvent.make(GameEvent.EVENT_CARD_RESULT, {"kind": kind, "targets": [victim.id]}))
			events.append_array(eliminate(victim, "gunman"))
		"spiders":
			var ids: Array[int] = []
			for p: PlayerState in alive:
				ids.append(p.id)
			events.append(GameEvent.make(GameEvent.EVENT_CARD_RESULT, {"kind": kind, "targets": ids}))
		"infant":
			var target: PlayerState = alive[cc.rng.pick_index(alive.size())]
			add_status(target, INFANT_ATTACK, "manual", {}, false)
			events.append(GameEvent.make(GameEvent.EVENT_CARD_RESULT, {"kind": kind, "targets": [target.id], "needs": "F"}))
	return events


## Người bị đứa trẻ tấn công: bấm F kịp thì sống, không thì bị loại.
static func resolve_infant(cc: CardContext, target_id: int, pressed_f_in_time: bool) -> Array[GameEvent]:
	var target: PlayerState = cc.match_state.player_by_id(target_id)
	if target == null or not has_status(target, INFANT_ATTACK):
		return []
	remove_statuses(target, [INFANT_ATTACK])
	if pressed_f_in_time:
		return []
	return eliminate(target, "infant")


## Loại người chơi ngay: hết mạng, thành ghost, bỏ thẻ và hiệu ứng.
static func eliminate(p: PlayerState, reason: String) -> Array[GameEvent]:
	if not p.alive:
		return []
	var lives_lost: int = p.lives  # 0 nếu đã trừ ở LifeLost
	p.lives = 0
	p.alive = false
	p.ghost = true
	p.cards = []
	p.effects = []
	return [GameEvent.make(GameEvent.PLAYER_ELIMINATED, {"player": p.id, "reason": reason, "lives_lost": lives_lost})]


# ---------------------------------------------------------------- hết hạn

## Gọi khi lượt của `player_id` kết thúc: chạy Sabotage đã hoãn rồi gỡ mọi hiệu ứng "turn_end" của người đó.
static func on_turn_end(cc: CardContext, player_id: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var p: PlayerState = cc.match_state.player_by_id(player_id)
	if p == null:
		return events
	for e: Dictionary in p.effects:
		if Ser.get_string(e, "id") == String(SABOTAGE):
			events.append_array(cc.machine.apply_card(&"sabotage", {"player": p.id}))
	_expire(p, "turn_end")
	return events


## Gọi khi vòng kết thúc: gỡ hiệu ứng "round_end" và "turn_end" còn sót của mọi người.
static func on_round_end(cc: CardContext) -> void:
	for p: PlayerState in cc.match_state.players:
		_expire(p, "round_end")
		_expire(p, "turn_end")
