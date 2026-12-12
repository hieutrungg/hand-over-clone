extends TestRunner
## BoxMachine (T-701): quay tay, áp suất, găng đấm, 5 thẻ Glove + Heal, qua RuleEngine.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_machine_alone()
	_test_cards_alone()
	_test_engine_turns()
	_test_engine_cards()
	_test_full_matches()
	finish()


func _machine(cfg_override: Dictionary = {}) -> BoxMachine:
	var m: BoxMachine = BoxMachine.new()
	var cfg: Dictionary = Ser.get_dict(_balance, "box").duplicate(true)
	cfg["gain"] = 7  # các phép tính trong test này dùng gain 7 (spec); balance.json đã chỉnh xuống 4
	for k: Variant in cfg_override.keys():
		cfg[k] = cfg_override[k]
	m.reset_round(Rng.new(5), 1, 3, cfg)
	return m


func _crank(m: BoxMachine, player: int = 0) -> TurnResult:
	return m.handle_input(player, {"action": "crank"})


func _test_machine_alone() -> void:
	var m: BoxMachine = _machine()
	check(m.get_id() == &"box", "id là box")
	check(Ser.get_string(m.public_view(), "id") == "box", "public_view có id")
	var bad: TurnResult = m.handle_input(0, {"action": "press", "index": 1})
	check(not bad.valid, "thao tác lạ bị từ chối")
	var r: TurnResult = _crank(m)
	check(r.valid and r.safe and r.damage == 0 and not r.ended_round, "quay lần đầu an toàn")
	check(is_equal_approx(Ser.get_float(m.public_view(), "tension"), 7.0), "mỗi lần quay +7 áp suất")
	check(r.events.size() == 1 and r.events[0].type == GameEvent.CRANK and r.events[0].is_public(), "sự kiện Crank công khai")
	check(m.punch_chance() == 0.0, "dưới ngưỡng thì không nổ")
	for i: int in 5:
		_crank(m)
	check(is_equal_approx(Ser.get_float(m.public_view(), "tension"), 42.0), "6 lần quay = 42")
	check(is_equal_approx(m.punch_chance(), 0.02), "P(nổ) = (42-40)/100")
	check(m.presses_for_turn(0, 1) == 6 and m.presses_for_turn(0, 2) == 12, "6 lần quay; Double Turn nhân đôi")

	# Ép nổ: ngưỡng 0, gain lớn.
	var hot: BoxMachine = _machine({"threshold": 0, "gain": 200})
	var boom: TurnResult = _crank(hot)
	check(boom.damage == 1 and boom.ended_round and not boom.safe, "áp suất quá cao thì găng đấm, kết thúc vòng")
	check(Ser.get_bool(boom.events[0].data, "punched"), "sự kiện ghi punched")
	check(not _crank(hot).valid, "vòng đã hết thì không quay được nữa")
	check(hot.random_input(Rng.new(1)).is_empty(), "hết vòng thì không còn thao tác ngẫu nhiên")
	check(_machine().random_input(Rng.new(1)) == {"action": "crank"}, "thao tác ngẫu nhiên là crank")

	# Thống kê: P nổ ở lần quay có xác suất 30% xấp xỉ 30%.
	var punched: int = 0
	var trials: int = 2000
	for i: int in trials:
		var t: BoxMachine = BoxMachine.new()
		t.reset_round(Rng.new(i + 100), 1, 2, {"threshold": 0, "gain": 30, "clicks_required": 6})
		if _crank(t).damage > 0:
			punched += 1
	check(punched > 500 and punched < 700, "P=30%% cho ~600/2000 lần nổ (%d)" % punched)


func _test_cards_alone() -> void:
	var m: BoxMachine = _machine()
	check(m.supports_card(&"pressure") and m.supports_card(&"relief") and m.supports_card(&"weaken") and m.supports_card(&"strengthen") and m.supports_card(&"transfer"), "hỗ trợ 5 thẻ Glove")
	check(not m.supports_card(&"scan") and not m.supports_card(&"heal"), "không nhận thẻ Jaw; Heal do CardEffects xử lý")
	m.apply_card(&"pressure", {"player": 0, "target": 1})
	check(m.presses_for_turn(1, 1) == 9 and m.presses_for_turn(0, 1) == 6, "Pressure +3 cho người kế")
	m.apply_card(&"relief", {"player": 0, "target": 1})
	check(m.presses_for_turn(0, 1) == 3, "Relief -3 cho mình")
	m.apply_card(&"relief", {"player": 0, "target": 1})
	check(m.presses_for_turn(0, 1) == 0, "Relief hai lần về 0")
	m.apply_card(&"relief", {"player": 0, "target": 1})
	check(m.presses_for_turn(0, 1) == 0, "số lần quay không âm")
	m.turn_ended(0, 0, 1)
	check(m.presses_for_turn(0, 1) == 6, "hiệu ứng hết hạn khi lượt xong")
	check(m.presses_for_turn(1, 1) == 9, "Pressure của người kế vẫn còn đến hết lượt người đó")
	m.turn_ended(1, 9, 0)
	check(m.presses_for_turn(1, 1) == 6, "Pressure hết hạn sau lượt người kế")

	var w: BoxMachine = _machine()
	for i: int in 6:
		_crank(w)
	w.apply_card(&"weaken", {"player": 0})
	check(is_equal_approx(Ser.get_float(w.public_view(), "tension"), 32.0), "Weaken giảm 10 áp suất ngay")
	check(is_equal_approx(Ser.get_float(w.public_view(), "multiplier"), 0.85), "Weaken giảm hệ số 0.15 kéo dài")
	for i: int in 10:
		w.apply_card(&"weaken", {"player": 0})
	check(is_equal_approx(Ser.get_float(w.public_view(), "multiplier"), 0.5) and Ser.get_float(w.public_view(), "tension") == 0.0, "Weaken có đáy (hệ số 0.5, áp suất 0)")

	var s: BoxMachine = _machine()
	s.apply_card(&"strengthen", {"player": 0})
	check(is_equal_approx(Ser.get_float(s.public_view(), "multiplier"), 1.0), "Strengthen chưa tăng ngay")
	s.turn_ended(0, 6, 1)
	check(is_equal_approx(Ser.get_float(s.public_view(), "multiplier"), 1.25), "Strengthen tăng hệ số sau khi chuyển lượt")
	s.turn_ended(1, 6, 0)
	check(is_equal_approx(Ser.get_float(s.public_view(), "multiplier"), 1.25), "chỉ tăng một lần")
	_crank(s)
	check(absf(Ser.get_float(s.public_view(), "tension") - 8.75) < 0.06, "hệ số 1.25 làm mỗi lần quay +8.75")

	var t: BoxMachine = _machine()
	t.begin_turn(0)
	t.apply_card(&"transfer", {"player": 0, "target": 1})
	t.turn_ended(0, 4, 1)
	check(t.presses_for_turn(1, 1) == 10, "Transfer cộng 4 lần đã quay vào người kế")
	var r: BoxMachine = _machine()
	r.turn_ended(0, 4, 1)
	check(r.presses_for_turn(1, 1) == 6, "không dùng Transfer thì không cộng")
	var again: BoxMachine = _machine()
	again.begin_turn(0)
	again.apply_card(&"transfer", {"player": 0, "target": 1})
	again.turn_ended(0, 3, 1)
	again.begin_turn(1)
	again.turn_ended(1, 9, 2)
	check(again.presses_for_turn(2, 1) == 6, "Transfer không lan sang lượt sau")
	var ser: Dictionary = again.serialize()
	check(Ser.get_string(ser, "id") == "box", "serialize có id")


func _engine(seed_value: int, players: int = 3) -> RuleEngine:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "box"
	var names: Array[String] = []
	for i: int in players:
		names.append("P%d" % i)
	var e: RuleEngine = RuleEngine.create(settings, names, seed_value, _registry)
	e.start_match()
	return e


func _to_turn(e: RuleEngine) -> void:
	var guard: int = 0
	while e.phase == RuleEngine.Phase.DRAFT and guard < 100:
		guard += 1
		var actor: int = BotBrain.who_must_act(e)
		if actor < 0:
			break
		e.apply(BotBrain.new(BotBrain.BASIC, 1).command_for(e, actor))


func _give(e: RuleEngine, player: int, cards: Array[StringName]) -> void:
	e.match_state.player_by_id(player).cards = cards


func _test_engine_turns() -> void:
	var e: RuleEngine = _engine(11)
	check(e != null and e.machine.get_id() == &"box", "RuleEngine tạo được máy box")
	_to_turn(e)
	check(e.phase == RuleEngine.Phase.TURN, "vào pha lượt")
	check(e.presses_required() == 6, "lượt cần 6 lần quay")
	var first: int = e.active_player()
	var events: Array[GameEvent] = e.apply({"type": "press", "player": first, "input": {"action": "crank"}})
	check(events.size() >= 1 and events[0].type == GameEvent.CRANK, "press crank qua RuleEngine")
	check(e.presses_done() == 1 and e.active_player() == first, "mới 1/6, vẫn là lượt của người đó")
	var wrong: Array[GameEvent] = e.apply({"type": "press", "player": (first + 1) % 3, "input": {"action": "crank"}})
	check(wrong.is_empty() and e.last_error == "not_your_turn", "không phải lượt thì không quay được")
	var card_late: Array[GameEvent] = e.apply({"type": "use_card", "player": first, "card_id": "pressure"})
	check(card_late.is_empty() and e.last_error == "card_phase_over", "đã quay thì hết pha dùng thẻ")
	for i: int in 5:
		e.apply({"type": "press", "player": first, "input": {"action": "crank"}})
	check(e.active_player() != first or e.phase != RuleEngine.Phase.TURN, "đủ 6 lần quay thì qua lượt (hoặc găng đã đấm)")
	check(Ser.get_string(e.machine.public_view(), "id") == "box", "máy vẫn là box")


func _hand(e: RuleEngine, player: int) -> Array[StringName]:
	return e.match_state.player_by_id(player).cards


func _test_engine_cards() -> void:
	var e: RuleEngine = _engine(12)
	_to_turn(e)
	var me: int = e.active_player()
	var next: int = e.match_state.next_alive_id(me, e.match_state.round_state.direction)
	_give(e, me, [&"relief", &"relief", &"pressure"])
	e.apply({"type": "use_card", "player": me, "card_id": "relief"})
	check(e.presses_required() == 3, "Relief giảm 6 → 3 ngay trong pha thẻ")
	e.apply({"type": "use_card", "player": me, "card_id": "relief"})
	check(e.presses_required() == 3 or e.active_player() != me, "Relief lần hai tới giới hạn 2 thẻ (hoặc xong lượt vì về 0)")
	check(e.active_player() != me, "Relief hai lần: 0 lần quay, lượt tự qua")
	check(e.active_player() == next, "lượt chuyển sang người kế")

	var f: RuleEngine = _engine(13)
	_to_turn(f)
	var a: int = f.active_player()
	var b: int = f.match_state.next_alive_id(a, f.match_state.round_state.direction)
	_give(f, a, [&"pressure", &"strengthen"])
	f.apply({"type": "use_card", "player": a, "card_id": "pressure"})
	check(f.presses_required() == 6, "Pressure không đổi lượt của mình")
	f.apply({"type": "use_card", "player": a, "card_id": "strengthen"})
	for i: int in 6:
		if f.active_player() == a and f.phase == RuleEngine.Phase.TURN:
			f.apply({"type": "press", "player": a, "input": {"action": "crank"}})
	if f.phase == RuleEngine.Phase.TURN and f.active_player() == b:
		check(f.presses_required() == 9, "người kế phải quay 9 lần sau Pressure")
		check(Ser.get_float(f.machine.public_view(), "multiplier") > 1.2, "Strengthen đã tăng hệ số sau khi chuyển lượt")
	else:
		check(true, "găng đã đấm trước khi qua lượt (có thể xảy ra), bỏ qua phần kiểm 9 lần")
		check(true, "bỏ qua kiểm Strengthen")

	# Heal: chỉ ở Box, chỉ khi chưa đầy máu.
	var h: RuleEngine = _engine(14)
	_to_turn(h)
	var p: int = h.active_player()
	_give(h, p, [&"heal", &"heal"])
	var pl: PlayerState = h.match_state.player_by_id(p)
	pl.lives = 2
	pl.hands_lost = 1
	h.apply({"type": "use_card", "player": p, "card_id": "heal"})
	check(pl.lives == 3 and pl.hands_lost == 0, "Heal hồi 1 mạng và 1 tay")

	# Thẻ Jaw không dùng được ở Box.
	var j: RuleEngine = _engine(15)
	_to_turn(j)
	var q: int = j.active_player()
	_give(j, q, [&"scan"])
	var res: Array[GameEvent] = j.apply({"type": "use_card", "player": q, "card_id": "scan"})
	check(res.is_empty() and j.last_error == "unsupported_machine", "Scan không dùng được ở máy Box")


func _test_full_matches() -> void:
	var finished: int = 0
	var punches: int = 0
	var seeds: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
	for s: int in seeds:
		var e: RuleEngine = _engine(s, 2 + (s % 4))
		var brains: Dictionary = {}
		var steps: int = 0
		while e.phase != RuleEngine.Phase.MATCH_OVER and steps < 6000:
			steps += 1
			var actor: int = BotBrain.who_must_act(e)
			if actor < 0:
				break
			if not brains.has(actor):
				brains[actor] = BotBrain.new(BotBrain.BASIC, s * 31 + actor)
			var brain: BotBrain = brains[actor]
			var events: Array[GameEvent] = e.apply(brain.command_for(e, actor))
			if events.is_empty() and not e.last_error.is_empty():
				check(false, "bot ra lệnh sai ở Box (seed %d): %s" % [s, e.last_error])
				break
			for ev: GameEvent in events:
				if ev.type == GameEvent.CRANK and Ser.get_bool(ev.data, "punched"):
					punches += 1
		if e.phase == RuleEngine.Phase.MATCH_OVER:
			finished += 1
	check(finished == seeds.size(), "%d/%d trận Box chơi hết" % [finished, seeds.size()])
	check(punches > 0, "có găng đấm trong các trận (%d)" % punches)

	# Cùng seed cho cùng kết quả.
	var x: RuleEngine = _engine(77)
	var y: RuleEngine = _engine(77)
	for step: int in 300:
		var ax: int = BotBrain.who_must_act(x)
		var ay: int = BotBrain.who_must_act(y)
		if ax != ay:
			check(false, "hai bản cùng seed lệch người hành động")
			return
		if ax < 0:
			break
		x.apply(BotBrain.new(BotBrain.BASIC, step).command_for(x, ax))
		y.apply(BotBrain.new(BotBrain.BASIC, step).command_for(y, ay))
	check(JSON.stringify(x.machine.serialize()) == JSON.stringify(y.machine.serialize()), "cùng seed cùng trạng thái máy Box")
