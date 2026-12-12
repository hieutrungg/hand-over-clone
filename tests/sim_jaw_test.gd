extends TestRunner

var _jaw_cfg: Dictionary = {}


func _ready() -> void:
	_jaw_cfg = get_dict(load_json("res://data/balance.json"), "jaw")
	_test_setup()
	_test_press()
	_test_privacy()
	_test_sabotage()
	_test_removal()
	_test_mix_up()
	_test_scan_hint()
	_test_reverse()
	_test_supports()
	_test_random_rounds()
	finish()


func _jaw(seed_value: int, players: int = 4, cfg: Dictionary = {}) -> JawMachine:
	var m: JawMachine = JawMachine.new()
	var use_cfg: Dictionary = _jaw_cfg if cfg.is_empty() else cfg
	m.reset_round(Rng.new(seed_value), 1, players, use_cfg)
	return m


func _json(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


func _first_safe(m: JawMachine) -> int:
	var mines: Array[int] = m.mine_indices()
	for i: int in m.button_count():
		if not mines.has(i):
			return i
	return -1


func _test_setup() -> void:
	var a: JawMachine = _jaw(11)
	var b: JawMachine = _jaw(11)
	var c: JawMachine = _jaw(12)
	check(a.button_count() == 18, "default grid is 3x6 = 18")
	check(a.mine_indices().size() == 1, "default 1 mine with 4 players")
	check(_json(a.serialize()) == _json(b.serialize()), "same seed -> same grid")
	var differs: bool = false
	for s: int in range(20, 40):
		if _jaw(s).mine_indices() != a.mine_indices():
			differs = true
	check(differs, "different seeds give different mine placement")
	check(c.mine_indices().size() == 1, "other seed still 1 mine")
	check(_jaw(1, 3).mine_indices().size() == 1, "3 players -> 1 mine")
	check(_jaw(1, 2).mine_indices().size() == 2, "2 players -> endgame extra mine")
	var tiny: Dictionary = {"rows": 1, "cols": 2, "mines": 9}
	check(_jaw(1, 4, tiny).mine_indices().size() == 1, "mines clamped to leave one safe button")


func _test_press() -> void:
	var m: JawMachine = _jaw(5)
	var safe_index: int = _first_safe(m)
	var r: TurnResult = m.handle_input(0, {"action": "press", "index": safe_index})
	check(r.valid and r.safe and r.damage == 0 and not r.ended_round, "safe press: no damage, round continues")
	check(r.events.size() == 1 and r.events[0].type == GameEvent.BUTTON_PRESSED, "press emits ButtonPressed")
	check(r.events[0].is_public(), "ButtonPressed is public")
	check(Ser.get_string(r.events[0].data, "result") == "safe", "ButtonPressed result safe")
	check(not m.handle_input(0, {"action": "press", "index": safe_index}).valid, "pressing twice is rejected")
	check(not m.handle_input(0, {"action": "press", "index": -1}).valid, "negative index rejected")
	check(not m.handle_input(0, {"action": "press", "index": 18}).valid, "index past grid rejected")
	check(not m.handle_input(0, {"action": "press"}).valid, "missing index rejected")
	check(not m.handle_input(0, {"action": "dance", "index": 0}).valid, "unknown action rejected")
	var mine_index: int = m.mine_indices()[0]
	var boom: TurnResult = m.handle_input(0, {"action": "press", "index": mine_index})
	check(boom.valid and not boom.safe and boom.damage == 1 and boom.ended_round, "mine: damage 1, round ends")
	check(Ser.get_string(boom.events[0].data, "result") == "mine", "ButtonPressed result mine")
	var view: Dictionary = m.public_view()
	var buttons: Array = Ser.get_array(view, "buttons")
	check(str(buttons[mine_index]) == "mine", "exploded mine shows as mine")
	check(str(buttons[safe_index]) == "safe", "pressed safe button shows as safe")
	check(not m.handle_input(1, {"action": "press", "index": 0}).valid, "no presses after round ended")


func _test_privacy() -> void:
	var m: JawMachine = _jaw(8)
	var view: Dictionary = m.public_view()
	var all_up: bool = true
	for s: Variant in Ser.get_array(view, "buttons"):
		if str(s) != "up":
			all_up = false
	check(all_up, "public view shows no mines before they explode")
	check(not view.has("mines"), "public view has no mines key")
	check(Ser.get_dict(m.private_view(0), "known").is_empty(), "private view empty without cards")
	var before: String = _json(m.serialize())
	m.public_view()
	m.private_view(0)
	check(_json(m.serialize()) == before, "reading views does not change state")


func _test_sabotage() -> void:
	var m: JawMachine = _jaw(3)
	var before: Array[int] = m.mine_indices()
	m.apply_card(&"sabotage", {"player": 0})
	var after: Array[int] = m.mine_indices()
	check(after.size() == 2, "sabotage adds one mine")
	var kept: bool = true
	for i: int in before:
		if not after.has(i):
			kept = false
	check(kept, "sabotage keeps existing mines")
	var tiny: Dictionary = {"rows": 2, "cols": 2, "mines": 1}
	var t: JawMachine = _jaw(2, 4, tiny)
	t.handle_input(0, {"action": "press", "index": _first_safe(t)})
	for i: int in 5:
		t.apply_card(&"sabotage", {"player": 0})
	check(t.mine_indices().size() == 3, "sabotage stops when no free button (1 pressed safe, 3 mines)")
	var pressed_index: int = -1
	for i: int in t.button_count():
		if str(Ser.get_array(t.public_view(), "buttons")[i]) == "safe":
			pressed_index = i
	check(pressed_index >= 0 and not t.mine_indices().has(pressed_index), "sabotage never mines a pressed button")


func _test_removal() -> void:
	var m: JawMachine = _jaw(4)
	m.apply_card(&"removal", {"player": 0})
	check(m.mine_indices().size() == 1, "removal does nothing with only one mine")
	m.apply_card(&"sabotage", {"player": 0})
	check(m.mine_indices().size() == 2, "two mines after sabotage")
	m.apply_card(&"removal", {"player": 0})
	check(m.mine_indices().size() == 1, "removal removes one when two mines")
	m.apply_card(&"removal", {"player": 0})
	check(m.mine_indices().size() == 1, "removal never removes the last mine")


func _test_mix_up() -> void:
	var changed: int = 0
	var invariant_ok: bool = true
	for s: int in 40:
		var m: JawMachine = _jaw(s)
		var safe_a: int = _first_safe(m)
		m.handle_input(0, {"action": "press", "index": safe_a})
		var mines_before: Array[int] = m.mine_indices()
		var view_before: String = _json(m.public_view())
		m.apply_card(&"mix_up", {"player": 0})
		var mines_after: Array[int] = m.mine_indices()
		if mines_after.size() != mines_before.size():
			invariant_ok = false
		if mines_after.has(safe_a):
			invariant_ok = false
		if _json(m.public_view()) != view_before:
			invariant_ok = false
		if mines_after != mines_before:
			changed += 1
	check(invariant_ok, "mix_up keeps mine count, pressed buttons and public view")
	check(changed > 0, "mix_up actually moves mines")


func _test_scan_hint() -> void:
	var m: JawMachine = _jaw(21)
	m.begin_turn(1)
	var events: Array[GameEvent] = m.apply_card(&"scan", {"player": 1})
	check(events.size() == 1 and events[0].type == GameEvent.SCAN_RESULT, "scan emits ScanResult")
	check(events[0].private_to == 1, "ScanResult is private to the scanner")
	var idx: int = get_int(events[0].data, "index")
	var expected: String = "mine" if m.mine_indices().has(idx) else "safe"
	check(Ser.get_string(events[0].data, "state") == expected, "scan reports the true state")
	var known: Dictionary = Ser.get_dict(m.private_view(1), "known")
	check(known.has(str(idx)), "scanner's private view contains the scan")
	check(Ser.get_dict(m.private_view(0), "known").is_empty(), "other player's private view is empty")

	var hints: Array[GameEvent] = m.apply_card(&"hint", {"player": 1})
	check(hints.size() == 1 and hints[0].type == GameEvent.HINT_RESULT, "hint emits HintResult")
	check(hints[0].private_to == 1, "HintResult is private")
	check(m.mine_indices().has(get_int(hints[0].data, "index")), "hint points at a real mine")

	m.begin_turn(2)
	check(Ser.get_dict(m.private_view(1), "known").is_empty(), "begin_turn clears knowledge")

	m.apply_card(&"scan", {"player": 1})
	m.apply_card(&"mix_up", {"player": 1})
	check(Ser.get_dict(m.private_view(1), "known").is_empty(), "mix_up invalidates old knowledge")


func _test_reverse() -> void:
	var m: JawMachine = _jaw(1)
	var cw: Array[GameEvent] = m.apply_card(&"reverse", {"player": 0, "direction": RoundState.CLOCKWISE})
	check(cw.size() == 1 and cw[0].type == GameEvent.DIRECTION_CHANGED, "reverse emits DirectionChanged")
	check(get_int(cw[0].data, "direction") == RoundState.COUNTER_CLOCKWISE, "reverse flips clockwise -> counter")
	var ccw: Array[GameEvent] = m.apply_card(&"reverse", {"player": 0, "direction": RoundState.COUNTER_CLOCKWISE})
	check(get_int(ccw[0].data, "direction") == RoundState.CLOCKWISE, "reverse flips counter -> clockwise")


func _test_supports() -> void:
	var m: JawMachine = _jaw(1)
	for id: StringName in [&"sabotage", &"removal", &"mix_up", &"scan", &"hint", &"reverse"]:
		check(m.supports_card(id), "jaw supports %s" % id)
	check(not m.supports_card(&"pressure"), "jaw does not support glove cards")
	check(m.get_id() == &"jaw", "machine id is jaw")


func _test_random_rounds() -> void:
	var all_ended: bool = true
	var within_limit: bool = true
	for s: int in 200:
		var m: JawMachine = _jaw(1000 + s)
		var safe_total: int = m.button_count() - m.mine_indices().size()
		var picker: Rng = Rng.new(s)
		var presses: int = 0
		var ended: bool = false
		while not ended and presses <= m.button_count():
			var open: Array[int] = []
			var buttons: Array = Ser.get_array(m.public_view(), "buttons")
			for i: int in buttons.size():
				if str(buttons[i]) == "up":
					open.append(i)
			if open.is_empty():
				break
			var r: TurnResult = m.handle_input(0, {"action": "press", "index": open[picker.pick_index(open.size())]})
			presses += 1
			ended = r.ended_round
		if not ended:
			all_ended = false
		if presses > safe_total + 1:
			within_limit = false
	check(all_ended, "200 random rounds all end")
	check(within_limit, "every round ends within safe buttons + 1 presses")
