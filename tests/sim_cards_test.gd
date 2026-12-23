extends TestRunner

const JAW: StringName = &"jaw"

var _balance: Dictionary = {}
var _jaw_cfg: Dictionary = {}
var _registry: CardRegistry
var _jaw: JawMachine


## Máy giả cho thẻ Glove (BoxMachine thật làm ở T-701): ghi lại mọi lần apply_card.
class StubMachine:
	extends Machine
	var calls: Array[Dictionary] = []

	func get_id() -> StringName:
		return &"box"

	func supports_card(_card_id: StringName) -> bool:
		return true

	func apply_card(card_id: StringName, ctx: Dictionary) -> Array[GameEvent]:
		calls.append({"card": String(card_id), "ctx": ctx})
		var none: Array[GameEvent] = []
		return none


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_jaw_cfg = get_dict(_balance, "jaw")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_registry()
	_test_translations()
	_test_drawing()
	_test_check_play()
	_test_info_cards()
	_test_defense_cards()
	_test_control_cards()
	_test_attack_cards()
	_test_event_card()
	_test_glove_cards()
	_test_expiry()
	_test_play_edge_cases()
	finish()


# ---------------------------------------------------------------- fixture

func _ctx(seed_value: int = 1, players: int = 4) -> CardContext:
	var names: Array[String] = []
	for i: int in players:
		names.append("P%d" % i)
	var m: MatchState = MatchState.create(_balance, names, seed_value)
	var rng: Rng = Rng.new(seed_value)
	_jaw = JawMachine.new()
	_jaw.reset_round(rng, 1, players, _jaw_cfg)
	return CardContext.make(m, _jaw, rng, _registry)


func _give(cc: CardContext, player_id: int, ids: Array[StringName]) -> void:
	cc.match_state.player_by_id(player_id).cards = ids


func _hand_is(cc: CardContext, player_id: int, expected: Array[StringName]) -> bool:
	return cc.match_state.player_by_id(player_id).cards == expected


func _player(cc: CardContext, player_id: int) -> PlayerState:
	return cc.match_state.player_by_id(player_id)


func _status(cc: CardContext, player_id: int, id: StringName) -> bool:
	return CardEffects.has_status(_player(cc, player_id), id)


func _status_count(cc: CardContext, player_id: int, id: StringName) -> int:
	var n: int = 0
	for e: Dictionary in _player(cc, player_id).effects:
		if Ser.get_string(e, "id") == String(id):
			n += 1
	return n


func _find_event(events: Array[GameEvent], type: StringName) -> GameEvent:
	for e: GameEvent in events:
		if e.type == type:
			return e
	return null


func _play(cc: CardContext, player_id: int, card_id: StringName) -> Array[GameEvent]:
	return CardEffects.play(cc, player_id, card_id)


# ---------------------------------------------------------------- registry

func _test_registry() -> void:
	check(_registry.load_errors.is_empty(), "cards.json loads without errors")
	check(_registry.all_ids().size() == 29, "29 cards in cards.json (26 gốc + 3 thẻ Simon)")
	var errors: Array[String] = _registry.validate()
	for msg: String in errors:
		check(false, "cards.json invalid: %s" % msg)
	check(errors.is_empty(), "validate() has no errors")
	check(_registry.get_def(&"scan").weight == 8, "scan weight 8 (GS 5.5)")
	check(_registry.get_def(&"event").weight == 2, "event weight 2 (GS 5.5)")
	check(_registry.get_def(&"heal").weight < _registry.get_def(&"event").weight, "heal rarer than event")
	check(_registry.get_def(&"steal").weight == 3, "steal weight 3")
	check(_registry.get_def(&"trap").params.has("lose_hand_chance"), "trap has lose_hand_chance param")
	check(_registry.ids_for_machine(JAW).size() == 20, "20 cards for jaw (matches the 20-card demo set)")
	check(_registry.ids_for_machine(&"box").has(&"pressure"), "box has glove cards")
	check(not _registry.ids_for_machine(JAW).has(&"pressure"), "jaw has no glove cards")
	check(not _registry.ids_for_machine(&"doll").has(&"scan"), "doll has no jaw-only cards")
	var bad: CardRegistry = CardRegistry.from_dict({"cards": [
		{"id": "x", "name_key": "A", "desc_key": "B", "group": "info", "weight": 1, "machines": ["jaw"], "effect": "nope"},
		{"id": "x", "name_key": "A", "desc_key": "B", "group": "info", "weight": 1, "machines": ["jaw"], "effect": "pass"},
	]})
	check(not bad.validate().is_empty(), "validate() flags unknown effect and duplicate id")


func _test_translations() -> void:
	var file: FileAccess = FileAccess.open("res://i18n/translations.csv", FileAccess.READ)
	check(file != null, "translations.csv readable")
	if file == null:
		return
	var rows: Dictionary = {}
	while not file.eof_reached():
		var line: PackedStringArray = file.get_csv_line()
		if line.size() >= 3:
			rows[line[0]] = [line[1], line[2]]
	for id: StringName in _registry.all_ids():
		var def: CardDef = _registry.get_def(id)
		for key: String in [def.name_key, def.desc_key]:
			var ok: bool = false
			if rows.has(key):
				var pair: Array = rows[key]
				ok = not str(pair[0]).is_empty() and not str(pair[1]).is_empty()
			check(ok, "translation en+vi exists for %s" % key)


func _test_drawing() -> void:
	var rng: Rng = Rng.new(77)
	var jaw_ids: Array[StringName] = _registry.ids_for_machine(JAW)
	var counts: Dictionary = {}
	var all_valid: bool = true
	for i: int in 3000:
		var id: StringName = _registry.draw_card(rng, JAW, false)
		if not jaw_ids.has(id):
			all_valid = false
		counts[String(id)] = Ser.get_int(counts, String(id)) + 1
	check(all_valid, "jaw draws only jaw cards")
	check(Ser.get_int(counts, "scan") > Ser.get_int(counts, "event") * 2, "scan drawn far more often than event")
	var heal_when_full: bool = false
	var heal_when_hurt: bool = false
	for i: int in 3000:
		if _registry.draw_card(rng, &"box", true) == &"heal":
			heal_when_full = true
		if _registry.draw_card(rng, &"box", false) == &"heal":
			heal_when_hurt = true
	check(not heal_when_full, "heal never drawn at full health")
	check(heal_when_hurt, "heal can be drawn when hurt")
	var saw_duplicate: bool = false
	var offer_ok: bool = true
	for i: int in 200:
		var offered: Array[StringName] = _registry.offer_cards(rng, JAW, 5, false)
		if offered.size() != 5:
			offer_ok = false
		var seen: Dictionary = {}
		for id: StringName in offered:
			if seen.has(id):
				saw_duplicate = true
			seen[id] = true
	check(offer_ok, "offer_cards returns 5 cards")
	check(saw_duplicate, "offered cards may repeat")
	check(_registry.draw_card(Rng.new(1), &"nonexistent", false) == &"", "unknown machine draws nothing")


# ---------------------------------------------------------------- check_play

func _test_check_play() -> void:
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"scan", &"heal", &"cleanse"])
	check(CardEffects.check_play(cc, 0, &"scan", 0, 2) == "", "check_play ok")
	check(CardEffects.check_play(cc, 0, &"hint", 0, 2) == "not_in_hand", "check_play not_in_hand")
	check(CardEffects.check_play(cc, 0, &"heal", 0, 2) == "unsupported_machine", "check_play heal unsupported on jaw")
	check(CardEffects.check_play(cc, 0, &"scan", 2, 2) == "card_limit", "check_play card limit")
	check(CardEffects.check_play(cc, 0, &"nope", 0, 2) == "unknown_card", "check_play unknown card")
	check(CardEffects.check_play(cc, 9, &"scan", 0, 2) == "no_such_player", "check_play unknown player")
	CardEffects.add_status(_player(cc, 0), CardEffects.SILENCE, "turn_end", {}, false)
	check(CardEffects.check_play(cc, 0, &"scan", 0, 2) == "silenced", "silence blocks cards")
	check(CardEffects.check_play(cc, 0, &"cleanse", 0, 2) == "", "cleanse allowed through silence")
	_player(cc, 0).alive = false
	check(CardEffects.check_play(cc, 0, &"cleanse", 0, 2) == "dead", "dead players cannot play")


# ---------------------------------------------------------------- thẻ thông tin

func _test_info_cards() -> void:
	var cc: CardContext = _ctx(5)
	_give(cc, 0, [&"scan", &"hint"])
	var events: Array[GameEvent] = _play(cc, 0, &"scan")
	var used: GameEvent = _find_event(events, GameEvent.CARD_USED)
	check(used != null and used.is_public() and get_int(used.data, "player") == 0, "CardUsed is public with player")
	check(Ser.get_string(used.data, "card_id") == "scan", "CardUsed carries card id")
	var scan_ev: GameEvent = _find_event(events, GameEvent.SCAN_RESULT)
	check(scan_ev != null and scan_ev.private_to == 0, "scan: private ScanResult to the user")
	check(_hand_is(cc, 0, [&"hint"]), "scan: card leaves the hand")
	check(cc.match_state.round_state.last_played_card == &"scan", "scan: recorded as last played card")
	check(not Ser.get_dict(_jaw.private_view(0), "known").is_empty(), "scan: user's private view has the result")
	check(Ser.get_dict(_jaw.private_view(1), "known").is_empty(), "scan: others see nothing")
	var hint_events: Array[GameEvent] = _play(cc, 0, &"hint")
	var hint_ev: GameEvent = _find_event(hint_events, GameEvent.HINT_RESULT)
	check(hint_ev != null and hint_ev.private_to == 0, "hint: private HintResult to the user")
	check(_jaw.mine_indices().has(get_int(hint_ev.data, "index")), "hint: points at a real mine")


# ---------------------------------------------------------------- phòng thủ

func _test_defense_cards() -> void:
	# pass
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"pass"])
	_play(cc, 0, &"pass")
	check(_status(cc, 0, CardEffects.PASS), "pass: marks the turn as passed")
	var bound: CardContext = _ctx()
	CardEffects.add_status(_player(bound, 0), CardEffects.BOUND, "turn_end", {}, false)
	_give(bound, 0, [&"pass"])
	_play(bound, 0, &"pass")
	check(not _status(bound, 0, CardEffects.PASS), "pass: does nothing while bound")

	# cleanse
	var c2: CardContext = _ctx()
	var p0: PlayerState = _player(c2, 0)
	for id: StringName in [CardEffects.SILENCE, CardEffects.BOUND, CardEffects.TRAP, CardEffects.DOUBLE_TURN, CardEffects.RESCUE]:
		CardEffects.add_status(p0, id, "turn_end", {}, false)
	var mines_before: Array[int] = _jaw.mine_indices()
	_give(c2, 0, [&"cleanse"])
	_play(c2, 0, &"cleanse")
	var bad_left: bool = false
	for id: StringName in CardEffects.BAD_STATUSES:
		if CardEffects.has_status(p0, id):
			bad_left = true
	check(not bad_left, "cleanse: removes silence, bound, trap, double turn")
	check(CardEffects.has_status(p0, CardEffects.RESCUE), "cleanse: keeps helpful effects")
	check(_jaw.mine_indices() == mines_before, "cleanse: mines are not removed")

	# rescue
	var c3: CardContext = _ctx()
	_give(c3, 0, [&"rescue", &"rescue"])
	_play(c3, 0, &"rescue")
	_play(c3, 0, &"rescue")
	check(_status_count(c3, 0, CardEffects.RESCUE) == 1, "rescue: sets a shield, does not stack")

	# heal
	var c4: CardContext = _ctx()
	var hurt: PlayerState = _player(c4, 0)
	hurt.lives = 1
	hurt.hands_lost = 1
	_give(c4, 0, [&"heal", &"heal"])
	_play(c4, 0, &"heal")
	check(hurt.lives == 2 and hurt.hands_lost == 0, "heal: +1 life and restores a hand")
	_play(c4, 0, &"heal")
	check(hurt.lives == 2, "heal: no effect at full health")

	# removal
	var c5: CardContext = _ctx(4)
	_jaw.apply_card(&"sabotage", {"player": 0})
	check(_jaw.mine_indices().size() == 2, "removal setup: two mines")
	_give(c5, 0, [&"removal", &"removal"])
	_play(c5, 0, &"removal")
	check(_jaw.mine_indices().size() == 1, "removal: removes one mine")
	_play(c5, 0, &"removal")
	check(_jaw.mine_indices().size() == 1, "removal: keeps the last mine")


# ---------------------------------------------------------------- kiểm soát bàn

func _test_control_cards() -> void:
	# reverse
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"reverse", &"reverse"])
	var events: Array[GameEvent] = _play(cc, 0, &"reverse")
	check(_find_event(events, GameEvent.DIRECTION_CHANGED) != null, "reverse: DirectionChanged emitted")
	check(cc.match_state.round_state.direction == RoundState.COUNTER_CLOCKWISE, "reverse: direction flipped")
	_play(cc, 0, &"reverse")
	check(cc.match_state.round_state.direction == RoundState.CLOCKWISE, "reverse: flips back")

	# mix_up
	var c2: CardContext = _ctx(8)
	var count_before: int = _jaw.mine_indices().size()
	_give(c2, 0, [&"mix_up"])
	_play(c2, 0, &"mix_up")
	check(_jaw.mine_indices().size() == count_before, "mix_up: mine count unchanged")

	# reset
	var picked: Dictionary = {}
	var always_alive: bool = true
	for s: int in 40:
		var c3: CardContext = _ctx(s)
		_player(c3, 1).alive = false
		_give(c3, 0, [&"reset"])
		_play(c3, 0, &"reset")
		var forced: int = c3.match_state.round_state.forced_next
		picked[forced] = true
		if forced == 1 or forced < 0:
			always_alive = false
	check(always_alive, "reset: never picks a dead player")
	check(picked.size() >= 2 and picked.has(0), "reset: random, can pick the user")

	# bound
	var c4: CardContext = _ctx()
	_give(c4, 0, [&"bound", &"bound"])
	_play(c4, 0, &"bound")
	_play(c4, 0, &"bound")
	check(_status_count(c4, 1, CardEffects.BOUND) == 1, "bound: goes to the next player, does not stack")
	check(not _status(c4, 0, CardEffects.BOUND), "bound: not on the user")
	var c4b: CardContext = _ctx()
	_player(c4b, 1).alive = false
	_give(c4b, 0, [&"bound"])
	_play(c4b, 0, &"bound")
	check(_status(c4b, 2, CardEffects.BOUND) and not _status(c4b, 1, CardEffects.BOUND), "bound: skips dead players")
	var c4c: CardContext = _ctx()
	c4c.match_state.round_state.direction = RoundState.COUNTER_CLOCKWISE
	_give(c4c, 0, [&"bound"])
	_play(c4c, 0, &"bound")
	check(_status(c4c, 3, CardEffects.BOUND), "bound: follows the current direction")
	var solo: CardContext = _ctx(1, 2)
	_player(solo, 1).alive = false
	_give(solo, 0, [&"bound"])
	_play(solo, 0, &"bound")
	check(not _status(solo, 0, CardEffects.BOUND), "bound: no target when alone")

	# silence
	var c5: CardContext = _ctx()
	_give(c5, 0, [&"silence"])
	_give(c5, 1, [&"scan", &"cleanse"])
	_play(c5, 0, &"silence")
	check(_status(c5, 1, CardEffects.SILENCE), "silence: next player is silenced")
	check(CardEffects.check_play(c5, 1, &"scan", 0, 2) == "silenced", "silence: blocks their cards")
	check(CardEffects.check_play(c5, 1, &"cleanse", 0, 2) == "", "silence: cleanse still works")

	# replacement
	var c6: CardContext = _ctx(9)
	_give(c6, 0, [&"replacement", &"scan", &"hint", &"pass"])
	_play(c6, 0, &"replacement")
	var valid_ids: Array[StringName] = _registry.ids_for_machine(JAW)
	var replaced_ok: bool = _player(c6, 0).cards.size() == 3
	for id: StringName in _player(c6, 0).cards:
		if not valid_ids.has(id):
			replaced_ok = false
	check(replaced_ok, "replacement: same number of random valid cards")

	_test_return()
	_test_mimic()


func _test_return() -> void:
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"return", &"scan", &"event"])
	_play(cc, 0, &"return")
	check(_status(cc, 0, CardEffects.RETURN), "return: flag set")
	_play(cc, 0, &"scan")
	check(_player(cc, 0).cards.has(&"scan"), "return: next card comes back to hand")
	check(not _status(cc, 0, CardEffects.RETURN), "return: flag consumed")
	_play(cc, 0, &"scan")
	check(not _player(cc, 0).cards.has(&"scan"), "return: only the one card comes back")

	var c2: CardContext = _ctx()
	c2.force_event_kind = &"spiders"
	_give(c2, 0, [&"return", &"event"])
	_play(c2, 0, &"return")
	_play(c2, 0, &"event")
	check(not _player(c2, 0).cards.has(&"event"), "return: Event is not returned")
	check(not _status(c2, 0, CardEffects.RETURN), "return: flag used up by Event")

	var c3: CardContext = _ctx()
	_give(c3, 0, [&"return", &"return"])
	_play(c3, 0, &"return")
	_play(c3, 0, &"return")
	check(_player(c3, 0).cards.is_empty(), "return: Return is not returned by itself")


func _test_mimic() -> void:
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"mimic"])
	_give(cc, 1, [&"scan"])
	var nothing: Array[GameEvent] = _play(cc, 0, &"mimic")
	check(nothing.size() == 1 and _player(cc, 1).cards.size() == 1, "mimic: nothing happens without a previous card")

	var c2: CardContext = _ctx(3)
	_give(c2, 0, [&"mimic"])
	_give(c2, 1, [&"scan"])
	c2.match_state.round_state.last_played_card = &"steal"
	var events: Array[GameEvent] = _play(c2, 0, &"mimic")
	check(_hand_is(c2, 0, [&"scan"]) and _player(c2, 1).cards.is_empty(), "mimic copies Steal")
	check(_find_event(events, GameEvent.STEAL_RESULT) != null, "mimic: copied Steal reports to the user")
	check(Ser.get_string(_find_event(events, GameEvent.CARD_USED).data, "copied") == "steal", "mimic: CardUsed names the copied card")
	check(c2.match_state.round_state.last_played_card == &"mimic", "mimic: Mimic becomes the last played card")

	var c3: CardContext = _ctx()
	_give(c3, 0, [&"mimic"])
	_give(c3, 1, [&"scan"])
	c3.match_state.round_state.last_played_card = &"mimic"
	_play(c3, 0, &"mimic")
	check(_player(c3, 1).cards.size() == 1 and _player(c3, 0).cards.is_empty(), "mimic: cannot copy Mimic")

	var c4: CardContext = _ctx()
	_give(c4, 0, [&"mimic"])
	c4.match_state.round_state.last_played_card = &"silence"
	_play(c4, 0, &"mimic")
	check(_status(c4, 1, CardEffects.SILENCE), "mimic copies Silence onto the next player")


# ---------------------------------------------------------------- tấn công

func _test_attack_cards() -> void:
	# double_turn
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"double_turn", &"double_turn"])
	_play(cc, 0, &"double_turn")
	_play(cc, 0, &"double_turn")
	check(_status_count(cc, 1, CardEffects.DOUBLE_TURN) == 1, "double_turn: next player, does not stack")

	# trap
	var c2: CardContext = _ctx()
	_give(c2, 0, [&"trap"])
	_play(c2, 0, &"trap")
	check(_status(c2, 1, CardEffects.TRAP), "trap: next player is trapped")
	var chance: float = 0.0
	for e: Dictionary in _player(c2, 1).effects:
		chance = Ser.get_float(e, "lose_hand_chance")
	check(is_equal_approx(chance, 0.20), "trap: carries the 20% chance")

	# steal
	var c3: CardContext = _ctx(2)
	_give(c3, 0, [&"steal", &"scan"])
	_give(c3, 1, [&"hint"])
	_give(c3, 2, [])
	_give(c3, 3, [])
	var events: Array[GameEvent] = _play(c3, 0, &"steal")
	check(_player(c3, 1).cards.is_empty(), "steal: victim loses the card")
	check(_player(c3, 0).cards.has(&"hint") and _player(c3, 0).cards.has(&"scan"), "steal: user gains the card, keeps own")
	var result: GameEvent = _find_event(events, GameEvent.STEAL_RESULT)
	var notice: GameEvent = _find_event(events, GameEvent.STOLEN_NOTICE)
	check(result != null and result.private_to == 0, "steal: StealResult private to the thief")
	check(notice != null and notice.private_to == 1, "steal: StolenNotice private to the victim")
	var c3b: CardContext = _ctx()
	_give(c3b, 0, [&"steal", &"scan"])
	var empty: Array[GameEvent] = _play(c3b, 0, &"steal")
	check(empty.size() == 1 and _hand_is(c3b, 0, [&"scan"]), "steal: nothing to take does nothing")
	var c3c: CardContext = _ctx()
	_player(c3c, 1).alive = false
	_give(c3c, 1, [&"hint"])
	_give(c3c, 0, [&"steal"])
	_play(c3c, 0, &"steal")
	check(_player(c3c, 1).cards.size() == 1, "steal: ignores dead players")

	# shuffle
	var c4: CardContext = _ctx(6)
	_give(c4, 0, [&"shuffle", &"scan"])
	_give(c4, 1, [&"pass", &"pass", &"pass"])
	_give(c4, 2, [&"pass"])
	_give(c4, 3, [])
	_play(c4, 0, &"shuffle")
	check(_hand_is(c4, 0, [&"scan"]), "shuffle: user's hand untouched")
	check(_player(c4, 1).cards.size() == 3 and _player(c4, 2).cards.size() == 1 and _player(c4, 3).cards.is_empty(), "shuffle: opponents keep their hand sizes")
	var valid_ids: Array[StringName] = _registry.ids_for_machine(JAW)
	var all_valid: bool = true
	for id: StringName in _player(c4, 1).cards:
		if not valid_ids.has(id):
			all_valid = false
	check(all_valid, "shuffle: new cards are valid for the machine")

	# sabotage
	var c5: CardContext = _ctx(7)
	_give(c5, 0, [&"sabotage"])
	_play(c5, 0, &"sabotage")
	check(_jaw.mine_indices().size() == 1, "sabotage: nothing happens during the turn")
	check(_status(c5, 0, CardEffects.SABOTAGE), "sabotage: pending until the turn ends")
	CardEffects.on_turn_end(c5, 0)
	check(_jaw.mine_indices().size() == 2, "sabotage: extra mine after the user's turn")
	check(not _status(c5, 0, CardEffects.SABOTAGE), "sabotage: pending effect removed")
	CardEffects.on_turn_end(c5, 0)
	check(_jaw.mine_indices().size() == 2, "sabotage: only applied once")


func _test_event_card() -> void:
	var gun: CardContext = _ctx()
	gun.force_event_kind = &"gunman"
	_give(gun, 0, [&"event"])
	var events: Array[GameEvent] = _play(gun, 0, &"event")
	check(gun.match_state.alive_players().size() == 3, "event gunman: exactly one player dies")
	var dead: GameEvent = _find_event(events, GameEvent.PLAYER_ELIMINATED)
	check(dead != null and dead.is_public(), "event gunman: PlayerEliminated is public")
	var victim: PlayerState = _player(gun, get_int(dead.data, "player"))
	check(victim.ghost and victim.lives == 0 and victim.cards.is_empty(), "event gunman: victim is a ghost with no cards")

	var spiders: CardContext = _ctx()
	spiders.force_event_kind = &"spiders"
	_give(spiders, 0, [&"event"])
	var sp: Array[GameEvent] = _play(spiders, 0, &"event")
	check(spiders.match_state.alive_players().size() == 4, "event spiders: harmless")
	var sp_result: GameEvent = _find_event(sp, GameEvent.EVENT_CARD_RESULT)
	check(sp_result != null and Ser.get_array(sp_result.data, "targets").size() == 4, "event spiders: everyone is a target")

	var infant: CardContext = _ctx(4)
	infant.force_event_kind = &"infant"
	_give(infant, 0, [&"event"])
	var inf: Array[GameEvent] = _play(infant, 0, &"event")
	var inf_result: GameEvent = _find_event(inf, GameEvent.EVENT_CARD_RESULT)
	var target_id: int = get_int({"v": Ser.get_array(inf_result.data, "targets")[0]}, "v")
	check(CardEffects.has_status(_player(infant, target_id), CardEffects.INFANT_ATTACK), "event infant: target is under attack")
	check(Ser.get_string(inf_result.data, "needs") == "F", "event infant: target must press F")
	var saved: Array[GameEvent] = CardEffects.resolve_infant(infant, target_id, true)
	check(saved.is_empty() and _player(infant, target_id).alive, "event infant: pressing F in time saves the target")
	check(not CardEffects.has_status(_player(infant, target_id), CardEffects.INFANT_ATTACK), "event infant: attack cleared")
	check(CardEffects.resolve_infant(infant, target_id, false).is_empty(), "event infant: resolving twice does nothing")

	var infant2: CardContext = _ctx(4)
	infant2.force_event_kind = &"infant"
	_give(infant2, 0, [&"event"])
	var inf2: Array[GameEvent] = _play(infant2, 0, &"event")
	var target2: int = get_int({"v": Ser.get_array(_find_event(inf2, GameEvent.EVENT_CARD_RESULT).data, "targets")[0]}, "v")
	var killed: Array[GameEvent] = CardEffects.resolve_infant(infant2, target2, false)
	check(not _player(infant2, target2).alive and _find_event(killed, GameEvent.PLAYER_ELIMINATED) != null, "event infant: missing F eliminates the target")

	var kinds: Dictionary = {}
	for s: int in 80:
		var random_ctx: CardContext = _ctx(s)
		_give(random_ctx, 0, [&"event"])
		var ev: GameEvent = _find_event(_play(random_ctx, 0, &"event"), GameEvent.EVENT_CARD_RESULT)
		if ev != null:
			kinds[Ser.get_string(ev.data, "kind")] = true
	check(kinds.size() == 3, "event: random kind covers gunman, spiders, infant")


func _test_glove_cards() -> void:
	var stub: StubMachine = StubMachine.new()
	var names: Array[String] = ["A", "B", "C"]
	var m: MatchState = MatchState.create(_balance, names, 1)
	var cc: CardContext = CardContext.make(m, stub, Rng.new(1), _registry)
	var glove: Array[StringName] = [&"pressure", &"relief", &"weaken", &"strengthen", &"transfer"]
	_give(cc, 0, glove.duplicate())
	check(CardEffects.check_play(cc, 0, &"pressure", 0, 2) == "", "glove: playable on box")
	for id: StringName in glove:
		_play(cc, 0, id)
	check(stub.calls.size() == 5, "glove: all five cards reach the machine")
	for i: int in glove.size():
		check(str(stub.calls[i]["card"]) == String(glove[i]), "glove: %s delegated to the machine" % glove[i])
	var pressure_ctx: Dictionary = stub.calls[0]["ctx"]
	var transfer_ctx: Dictionary = stub.calls[4]["ctx"]
	check(Ser.get_int(pressure_ctx, "player", -1) == 0 and Ser.get_int(pressure_ctx, "target", -1) == 1, "pressure: targets the next player")
	check(Ser.get_int(transfer_ctx, "target", -1) == 1, "transfer: targets the next player")
	var jaw_cc: CardContext = _ctx()
	_give(jaw_cc, 0, [&"pressure"])
	check(CardEffects.check_play(jaw_cc, 0, &"pressure", 0, 2) == "unsupported_machine", "glove: not playable on jaw")


# ---------------------------------------------------------------- hết hạn

func _test_expiry() -> void:
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"silence"])
	_play(cc, 0, &"silence")
	CardEffects.on_turn_end(cc, 0)
	check(_status(cc, 1, CardEffects.SILENCE), "expiry: user's turn end does not clear the next player's effect")
	CardEffects.on_turn_end(cc, 1)
	check(not _status(cc, 1, CardEffects.SILENCE), "expiry: cleared when the affected player's turn ends")

	var c2: CardContext = _ctx()
	CardEffects.add_status(_player(c2, 1), CardEffects.SILENCE, "turn_end", {}, false)
	CardEffects.add_status(_player(c2, 2), CardEffects.RESCUE, "round_end", {}, false)
	CardEffects.on_round_end(c2)
	check(not _status(c2, 1, CardEffects.SILENCE) and not _status(c2, 2, CardEffects.RESCUE), "expiry: round end clears leftovers")


func _test_play_edge_cases() -> void:
	var cc: CardContext = _ctx()
	_give(cc, 0, [&"scan"])
	check(_play(cc, 0, &"hint").is_empty(), "play: card not in hand does nothing")
	check(_play(cc, 9, &"scan").is_empty(), "play: unknown player does nothing")
	check(_hand_is(cc, 0, [&"scan"]), "play: hand untouched after invalid plays")
