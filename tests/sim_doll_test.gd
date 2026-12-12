extends TestRunner
## DollMachine (T-702): xanh/đỏ theo thời gian, coyote time, bị bắt, bot, qua RuleEngine.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_machine_alone()
	_test_grace()
	_test_engine()
	_test_full_matches()
	_test_sanitize()
	finish()


func _machine(round_index: int = 1) -> DollMachine:
	var m: DollMachine = DollMachine.new()
	m.reset_round(Rng.new(3), round_index, 3, get_dict(_balance, "doll"))
	m.begin_turn(0)
	return m


func _test_machine_alone() -> void:
	var m: DollMachine = _machine()
	check(m.get_id() == &"doll" and m.phase() == DollMachine.GREEN, "bắt đầu ở đèn xanh")
	var flips: int = 0
	var seen_red: bool = false
	for i: int in 400:
		for ev: GameEvent in m.tick(0.1):
			if ev.type == GameEvent.DOLL_SIGNAL:
				flips += 1
				if Ser.get_string(ev.data, "phase") == DollMachine.RED:
					seen_red = true
	check(flips >= 6 and seen_red, "tick đổi xanh/đỏ nhiều lần (%d lần trong 40 giây)" % flips)
	var m2: DollMachine = _machine()
	m2.force_phase(DollMachine.GREEN)
	var r: TurnResult = null
	for k: int in m2.steps_required - 1:
		r = m2.handle_input(0, {"action": "advance"})
		check(r.valid and r.continues and r.damage == 0, "bước %d lúc xanh hợp lệ, chưa xong lượt" % (k + 1))
	r = m2.handle_input(0, {"action": "advance"})
	check(r.valid and not r.continues and r.damage == 0 and not r.ended_round, "đủ bước: lượt xong an toàn")
	check(not m2.handle_input(0, {"action": "bogus"}).valid, "thao tác lạ bị từ chối")
	var v: Dictionary = m2.public_view()
	check(Ser.get_string(v, "id") == "doll" and not v.has("time_left"), "public_view không lộ đồng hồ")
	check(m.serialize().has("time_left"), "serialize có đồng hồ cho host")


func _test_grace() -> void:
	var m: DollMachine = _machine(1)
	check(is_equal_approx(m.grace_ms(), 400.0), "vòng 1: grace 400 ms")
	check(is_equal_approx(_machine(2).grace_ms(), 400.0), "vòng 2: grace 400 ms")
	check(is_equal_approx(_machine(3).grace_ms(), 300.0) and is_equal_approx(_machine(5).grace_ms(), 100.0), "vòng 3/5: giảm 100 ms mỗi vòng")
	check(is_equal_approx(_machine(9).grace_ms(), 0.0), "grace không âm")
	m.force_phase(DollMachine.RED)
	m.advance_clock(0.3)
	var ok: TurnResult = m.handle_input(0, {"action": "advance"})
	check(ok.valid and ok.damage == 0, "đỏ nhưng trong 400 ms: được bỏ qua")
	m.advance_clock(0.2)
	var caught: TurnResult = m.handle_input(0, {"action": "advance"})
	check(caught.valid and caught.damage == 1 and caught.ended_round, "đỏ quá grace: bị bắt, mất 1 mạng, vòng kết thúc")
	check(not m.handle_input(0, {"action": "advance"}).valid, "hết vòng thì từ chối")


func _engine(seed_value: int, players: int = 3) -> RuleEngine:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "doll"
	var names: Array[String] = []
	for i: int in players:
		names.append("P%d" % i)
	var e: RuleEngine = RuleEngine.create(settings, names, seed_value, _registry)
	e.start_match()
	return e


func _test_engine() -> void:
	var e: RuleEngine = _engine(5)
	check(e.machine.get_id() == &"doll", "engine dựng máy doll")
	var guard: int = 0
	while e.phase == RuleEngine.Phase.DRAFT and guard < 100:
		guard += 1
		var actor: int = BotBrain.who_must_act(e)
		e.apply(BotBrain.new(BotBrain.BASIC, actor + 1).command_for(e, actor))
	check(e.phase == RuleEngine.Phase.TURN, "qua draft tới lượt")
	var player: int = e.active_player()
	var machine: DollMachine = e.machine as DollMachine
	machine.force_phase(DollMachine.GREEN)
	var presses: int = 0
	var last: Array[GameEvent] = []
	while e.active_player() == player and presses < 30 and e.phase == RuleEngine.Phase.TURN:
		presses += 1
		last = e.apply({"type": "press", "player": player, "input": {"action": "advance"}})
	check(presses == machine.steps_required, "cần đúng %d bước để xong lượt (%d)" % [machine.steps_required, presses])
	check(e.active_player() != player, "xong bước thì chuyển lượt")
	# Bước khi đỏ quá hạn: mất mạng.
	var p2: int = e.active_player()
	var lives_before: int = e.match_state.player_by_id(p2).lives
	machine.force_phase(DollMachine.RED)
	machine.advance_clock(5.0)
	e.apply({"type": "press", "player": p2, "input": {"action": "advance"}})
	check(e.match_state.player_by_id(p2).lives == lives_before - 1, "bị bắt: mất 1 mạng")
	# Đồng hồ thật qua advance_time tạo sự kiện đổi đèn.
	var signals: int = 0
	for i: int in 300:
		for ev: GameEvent in e.advance_time(0.1):
			if ev.type == GameEvent.DOLL_SIGNAL:
				signals += 1
		if e.phase != RuleEngine.Phase.TURN:
			break
	check(signals > 0 or e.phase != RuleEngine.Phase.TURN, "advance_time phát sự kiện đổi đèn (%d)" % signals)


func _test_full_matches() -> void:
	var finished: int = 0
	var caught: int = 0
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
				check(false, "bot ra lệnh sai ở Doll (seed %d): %s" % [s, e.last_error])
				break
			for ev: GameEvent in events:
				if ev.type == GameEvent.DOLL_CAUGHT:
					caught += 1
		if e.phase == RuleEngine.Phase.MATCH_OVER:
			finished += 1
	check(finished == seeds.size(), "%d/%d trận Doll chơi hết" % [finished, seeds.size()])
	check(caught > 0, "có người bị bắt trong các trận (%d)" % caught)


func _test_sanitize() -> void:
	var ok: Dictionary = NetProtocol.sanitize_command({"type": "press", "input": {"action": "advance"}})
	check(not ok.is_empty() and Ser.get_string(Ser.get_dict(ok, "input"), "action") == "advance", "lệnh advance qua bộ lọc")
	check(NetProtocol.sanitize_command({"type": "press", "input": {"action": "auto_run"}}).is_empty(), "client không gửi được auto_run")
