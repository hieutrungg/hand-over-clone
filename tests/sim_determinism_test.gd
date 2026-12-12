extends TestRunner


func _ready() -> void:
	_test_rng_sequence()
	_test_shuffle()
	_test_weighted()
	_test_rng_state_restore()
	_test_match_state()
	_test_next_alive()
	_test_events()
	_test_ser()
	finish()


func _sequence(seed_value: int, n: int) -> Array[int]:
	var rng: Rng = Rng.new(seed_value)
	var out: Array[int] = []
	for i: int in n:
		out.append(rng.next_int(0, 999))
	return out


func _test_rng_sequence() -> void:
	check(_sequence(42, 200) == _sequence(42, 200), "same seed -> same sequence")
	check(_sequence(42, 200) != _sequence(43, 200), "different seed -> different sequence")
	var rng: Rng = Rng.new(7)
	check(rng.pick_index(0) == -1, "pick_index(0) == -1")
	var ok: bool = true
	for i: int in 500:
		var v: int = rng.pick_index(5)
		if v < 0 or v > 4:
			ok = false
	check(ok, "pick_index stays in range")


func _test_shuffle() -> void:
	var a: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var b: Array[int] = a.duplicate()
	Rng.new(5).shuffle(a)
	Rng.new(5).shuffle(b)
	check(a == b, "shuffle deterministic for same seed")
	var sorted_a: Array[int] = a.duplicate()
	sorted_a.sort()
	check(sorted_a == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], "shuffle keeps all elements")
	var c: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	Rng.new(6).shuffle(c)
	check(a != c, "different seed shuffles differently")


func _test_weighted() -> void:
	var rng: Rng = Rng.new(1)
	var only_last: Array[int] = [0, 0, 5]
	var only_first: Array[int] = [3, 0, 0]
	var none: Array[int] = [0, 0]
	var ok: bool = true
	for i: int in 200:
		if rng.weighted_index(only_last) != 2 or rng.weighted_index(only_first) != 0:
			ok = false
	check(ok, "weighted_index respects zero weights")
	check(rng.weighted_index(none) == -1, "weighted_index all zero -> -1")


func _test_rng_state_restore() -> void:
	var a: Rng = Rng.new(99)
	for i: int in 10:
		a.next_int(0, 100)
	var saved: Dictionary = parse_dict(JSON.stringify(a.serialize()))
	var b: Rng = Rng.from_dict(saved)
	var seq_a: Array[int] = []
	var seq_b: Array[int] = []
	for i: int in 20:
		seq_a.append(a.next_int(0, 1000000))
		seq_b.append(b.next_int(0, 1000000))
	check(seq_a == seq_b, "restored rng (via JSON) continues the same sequence")


func _make_match(seed_value: int) -> MatchState:
	var balance: Dictionary = load_json("res://data/balance.json")
	var names: Array[String] = ["An", "Binh", "Chi"]
	return MatchState.create(balance, names, seed_value)


func _json(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


func _test_match_state() -> void:
	var m1: MatchState = _make_match(123)
	var m2: MatchState = _make_match(123)
	check(m1.players.size() == 3, "3 players created")
	check(m1.players[0].lives == 3, "lives from balance.json")
	check(m1.players[2].seat == 2, "seat assigned")
	check(_json(m1.serialize()) == _json(m2.serialize()), "same inputs -> identical serialized JSON")
	m1.players[1].cards.append(&"scan")
	m1.players[1].effects.append({"id": "silence", "expires": "turn_end"})
	m1.round_state.last_played_card = &"scan"
	m1.round_state.direction = RoundState.COUNTER_CLOCKWISE
	var first: String = _json(m1.serialize())
	var back: MatchState = MatchState.deserialize(parse_dict(first))
	check(_json(back.serialize()) == first, "serialize -> JSON -> deserialize -> serialize is identical")
	check(back.players[1].cards.size() == 1 and back.players[1].cards[0] == &"scan", "cards survive roundtrip")
	check(back.rng_seed == 123, "rng_seed survives roundtrip")


func _test_next_alive() -> void:
	var m: MatchState = _make_match(1)
	check(m.next_alive_id(0, 1) == 1, "next clockwise from 0 is 1")
	check(m.next_alive_id(0, -1) == 2, "next counter-clockwise from 0 wraps to 2")
	m.players[1].alive = false
	check(m.next_alive_id(0, 1) == 2, "dead player skipped clockwise")
	check(m.next_alive_id(2, 1) == 0, "wraps clockwise from last seat")
	check(m.alive_players().size() == 2, "alive_players excludes dead")
	m.players[2].alive = false
	check(m.next_alive_id(0, 1) == 0, "only one alive -> returns itself")
	m.players[0].alive = false
	check(m.next_alive_id(0, 1) == -1, "nobody alive -> -1")
	check(m.next_alive_id(99, 1) == -1, "unknown id -> -1")


func _test_events() -> void:
	var pub: GameEvent = GameEvent.make(GameEvent.CARD_USED, {"player": 1, "card_id": "scan"})
	var priv: GameEvent = GameEvent.make(GameEvent.SCAN_RESULT, {"index": 4, "state": "safe"}, 2)
	check(pub.is_public(), "public event is public")
	check(not priv.is_public(), "private event is not public")
	var back: GameEvent = GameEvent.from_dict(parse_dict(JSON.stringify(priv.to_dict())))
	check(back.type == GameEvent.SCAN_RESULT, "event type survives JSON")
	check(back.private_to == 2, "event private_to survives JSON")
	check(get_int(back.data, "index") == 4, "event data survives JSON")


func _test_ser() -> void:
	var d: Dictionary = {"a": 3.0, "b": "x", "c": true}
	check(Ser.get_int(d, "a") == 3, "Ser.get_int from float")
	check(Ser.get_int(d, "missing", 7) == 7, "Ser.get_int fallback")
	check(Ser.get_string(d, "b") == "x", "Ser.get_string")
	check(Ser.get_bool(d, "c"), "Ser.get_bool")
	check(Ser.get_string(d, "a", "z") == "z", "Ser.get_string wrong type -> fallback")
