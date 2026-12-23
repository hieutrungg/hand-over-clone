extends TestRunner
## SimonMachine: chuỗi màu, bấm đúng/sai, độ dài tăng dần, kết thúc vòng, bot, qua RuleEngine và bộ lọc mạng.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_machine_alone()
	_test_wrong_and_end()
	_test_cards()
	_test_reported_length()
	_test_bots_use_cards()
	_test_engine()
	_test_full_matches()
	_test_sanitize()
	finish()


func _machine(seed_value: int = 3) -> SimonMachine:
	var m: SimonMachine = SimonMachine.new()
	m.reset_round(Rng.new(seed_value), 1, 3, get_dict(_balance, "simon"))
	m.begin_turn(0)
	return m


func _engine(seed_value: int, players: int = 3) -> RuleEngine:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "simon"
	var names: Array[String] = []
	for i: int in players:
		names.append("P%d" % i)
	var e: RuleEngine = RuleEngine.create(settings, names, seed_value, _registry)
	e.start_match()
	return e


func _play_full(m: SimonMachine) -> TurnResult:
	var seq: Array[int] = m.sequence()
	var r: TurnResult = null
	for i: int in seq.size():
		r = m.handle_input(0, {"action": "press", "color": seq[i]})
	return r


func _test_machine_alone() -> void:
	var m: SimonMachine = _machine()
	check(m.get_id() == &"simon" and m.sequence().size() == 3, "chuỗi đầu dài 3")
	var first: Array[int] = m.sequence()
	var r: TurnResult = m.handle_input(0, {"action": "press", "color": first[0]})
	check(r.valid and r.continues and r.damage == 0, "màu đúng đầu tiên: lượt chưa xong")
	check(not m.handle_input(0, {"action": "press", "color": 9}).valid, "màu ngoài 0..3 bị từ chối")
	check(not m.handle_input(0, {"action": "bogus"}).valid, "thao tác lạ bị từ chối")
	m.begin_turn(0)
	var done: TurnResult = _play_full(m)
	check(done.valid and not done.continues and done.damage == 0 and not done.ended_round, "bấm đúng cả chuỗi: lượt xong an toàn")
	check(m.sequence().size() == 4 and m.sequence().slice(0, 3) == first, "chuỗi dài thêm 1, giữ phần cũ")
	var v: Dictionary = m.public_view()
	check(Ser.get_string(v, "id") == "simon" and Ser.get_int(v, "length") == 4 and Ser.get_array(v, "sequence").size() == 4, "public_view có chuỗi")
	var serial_before: int = Ser.get_int(v, "serial")
	m.begin_turn(1)
	check(Ser.get_int(m.public_view(), "serial") == serial_before + 1, "mỗi lượt serial tăng để phát lại chuỗi")


func _test_wrong_and_end() -> void:
	var m: SimonMachine = _machine(5)
	var seq: Array[int] = m.sequence()
	var r: TurnResult = m.handle_input(0, {"action": "press", "color": (seq[0] + 1) % 4})
	check(r.valid and not r.safe and r.damage == 1 and not r.ended_round and not r.continues, "bấm sai: mất 1 mạng, lượt xong, vòng chưa hết")
	check(m.sequence() == seq, "sai thì chuỗi giữ nguyên cho người sau")
	var m2: SimonMachine = _machine(7)
	var last: TurnResult = null
	var guard: int = 0
	while guard < 20 and (last == null or not last.ended_round):
		guard += 1
		m2.begin_turn(0)
		last = _play_full(m2)
	check(last != null and last.ended_round and last.damage == 0, "đạt độ dài tối đa: vòng kết thúc không ai mất mạng")
	check(m2.sequence().size() == m2.max_len, "chuỗi dừng ở max_len (%d)" % m2.max_len)
	check(not m2.handle_input(0, {"action": "press", "color": 0}).valid, "sau khi hết vòng không nhận thêm lệnh")
	var rnd: Dictionary = _machine().random_input(Rng.new(1))
	check(Ser.get_string(rnd, "action") == "press" and Ser.get_int(rnd, "color", -1) >= 0, "random_input là một cú bấm màu")


func _test_engine() -> void:
	var e: RuleEngine = _engine(5)
	check(e.machine.get_id() == &"simon", "engine dựng máy simon")
	var guard: int = 0
	while e.phase == RuleEngine.Phase.DRAFT and guard < 100:
		guard += 1
		var actor: int = BotBrain.who_must_act(e)
		e.apply(BotBrain.new(BotBrain.BASIC, actor + 1).command_for(e, actor))
	check(e.phase == RuleEngine.Phase.TURN, "qua draft tới lượt")
	var player: int = e.active_player()
	var machine: SimonMachine = e.machine as SimonMachine
	var seq: Array[int] = machine.sequence()
	var count: int = 0
	while e.active_player() == player and count < 20 and e.phase == RuleEngine.Phase.TURN:
		e.apply({"type": "press", "player": player, "input": {"action": "press", "color": seq[count]}})
		count += 1
	check(count == seq.size(), "cần đúng %d cú bấm để xong lượt (%d)" % [seq.size(), count])
	check(e.active_player() != player, "xong chuỗi thì chuyển lượt")
	var p2: int = e.active_player()
	var lives: int = e.match_state.player_by_id(p2).lives
	var wrong: int = (machine.sequence()[0] + 1) % 4
	e.apply({"type": "press", "player": p2, "input": {"action": "press", "color": wrong}})
	check(e.match_state.player_by_id(p2).lives == lives - 1, "bấm sai: mất 1 mạng")
	var rotate_settings: Dictionary = _balance.duplicate(true)
	rotate_settings["machine"] = "rotate"
	var names: Array[String] = ["A", "B"]
	var r: RuleEngine = RuleEngine.create(rotate_settings, names, 4, _registry)
	check(RuleEngine.ROTATION.has("simon"), "xoay vòng có simon")
	check(r != null, "tạo được engine xoay vòng")


func _test_full_matches() -> void:
	var finished: int = 0
	var wrongs: int = 0
	var seeds: Array[int] = [1, 2, 3, 4, 5, 6]
	for s: int in seeds:
		var e: RuleEngine = _engine(s, 2 + (s % 4))
		var brains: Dictionary = {}
		var steps: int = 0
		while e.phase != RuleEngine.Phase.MATCH_OVER and steps < 8000:
			steps += 1
			var actor: int = BotBrain.who_must_act(e)
			if actor < 0:
				break
			if not brains.has(actor):
				brains[actor] = BotBrain.new(BotBrain.BASIC, s * 31 + actor)
			var brain: BotBrain = brains[actor]
			var events: Array[GameEvent] = e.apply(brain.command_for(e, actor))
			if events.is_empty() and not e.last_error.is_empty():
				check(false, "bot ra lệnh sai ở Simon (seed %d): %s" % [s, e.last_error])
				break
			for ev: GameEvent in events:
				if ev.type == GameEvent.SIMON_WRONG:
					wrongs += 1
		if e.phase == RuleEngine.Phase.MATCH_OVER:
			finished += 1
	check(finished == seeds.size(), "%d/%d trận Simon chơi hết" % [finished, seeds.size()])
	check(wrongs > 0, "có người bấm sai trong các trận (%d)" % wrongs)


func _test_sanitize() -> void:
	var ok: Dictionary = NetProtocol.sanitize_command({"type": "press", "input": {"action": "press", "color": 2}})
	check(not ok.is_empty() and Ser.get_int(Ser.get_dict(ok, "input"), "color") == 2, "lệnh bấm màu qua bộ lọc")
	check(NetProtocol.sanitize_command({"type": "press", "input": {"action": "auto_run"}}).is_empty(), "client không gửi được auto_run")


## Nhật ký báo đúng số màu người chơi vừa bấm khi có Stretch/Shorten.
func _test_reported_length() -> void:
	var m: SimonMachine = _machine()
	m.apply_card(&"stretch", {"player": 0, "target": 1})
	m.begin_turn(1)
	var expected: int = m.base_length() + 1
	var last: TurnResult = null
	for color: int in m.sequence():
		last = m.handle_input(1, {"action": "press", "color": color})
		for e: GameEvent in last.events:
			check(Ser.get_int(e.data, "length") == expected, "%s báo chuỗi %d màu" % [e.type, expected])
	check(not last.continues and m.base_length() == expected, "xong lượt kéo dài thì chuỗi gốc chỉ thêm một màu")


func _test_bots_use_cards() -> void:
	var used: Dictionary = {}
	for s: int in 40:
		var engine: RuleEngine = _engine(s)
		var bot: BotBrain = BotBrain.new(BotBrain.BASIC, s)
		var events: Array[GameEvent] = engine.start_match()
		for step: int in 400:
			for e: GameEvent in events:
				if e.type == GameEvent.CARD_USED:
					used[Ser.get_string(e.data, "card_id")] = true
			if engine.phase == RuleEngine.Phase.MATCH_OVER:
				break
			events = engine.apply(bot.command_for(engine, BotBrain.who_must_act(engine)))
	for id: String in ["shorten", "stretch", "echo"]:
		check(used.has(id), "bot có dùng thẻ %s" % id)


func _test_cards() -> void:
	var m: SimonMachine = _machine(9)
	check(m.supports_card(&"echo") and m.supports_card(&"shorten") and m.supports_card(&"stretch") and not m.supports_card(&"scan"), "máy Simon hỗ trợ ba thẻ riêng")
	var serial: int = Ser.get_int(m.public_view(), "serial")
	m.apply_card(&"echo", {"player": 0})
	check(Ser.get_int(m.public_view(), "serial") == serial + 1, "Echo phát lại chuỗi (serial tăng)")
	var before: Array[int] = m.sequence()
	m.apply_card(&"shorten", {"player": 0})
	check(m.sequence().size() == before.size() - 1 and m.sequence() == before.slice(0, before.size() - 1), "Shorten bỏ màu cuối trong lượt này")
	check(m.base_length() == before.size(), "chuỗi gốc không đổi sau Shorten")
	var done: TurnResult = _play_full(m)
	check(done.valid and m.base_length() == before.size() + 1, "xong lượt rút gọn: chuỗi gốc vẫn dài thêm 1")
	m.apply_card(&"stretch", {"player": 0, "target": 1})
	m.begin_turn(1)
	check(m.sequence().size() == m.base_length() + 1, "Stretch: người kế phải bấm thêm 1 màu (%d)" % m.sequence().size())
	m.begin_turn(2)
	check(m.sequence().size() == m.base_length(), "Stretch chỉ áp một lượt")
	var e: RuleEngine = _engine(3, 3)
	check(e.registry.ids_for_machine(&"simon").has(&"echo") and not e.registry.ids_for_machine(&"jaw").has(&"echo"), "ba thẻ chỉ có ở Simon")
