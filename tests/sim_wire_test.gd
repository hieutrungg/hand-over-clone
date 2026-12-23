extends TestRunner
## Máy Buzz Wire: hình học dây, chạm dây, mốc, kết thúc vòng, bot, lệnh mạng.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_puzzles_valid()
	_test_walk_along_wire()
	_test_touch()
	_test_speed_clamp_no_tunnel()
	_test_no_shortcut()
	_test_rounds_and_engine()
	_test_net_sanitize()
	_test_full_game_all_bots()
	finish()


func _machine(index: int) -> WireMachine:
	var m: WireMachine = WireMachine.new()
	m.reset_round(Rng.new(1), index, 3, get_dict(_balance, "wire"))
	m.begin_turn(0)
	return m


func _test_puzzles_valid() -> void:
	var puzzles: Array = Ser.get_array(get_dict(_balance, "wire"), "puzzles")
	check(puzzles.size() >= 3, "có ít nhất 3 puzzle (%d)" % puzzles.size())
	for i: int in puzzles.size():
		var m: WireMachine = _machine(i + 1)
		check(m.wire_length() > 1.0, "puzzle %s đủ dài (%.2f)" % [m.puzzle_id(), m.wire_length()])
		var start: Vector2 = m.point_at_progress(0.0)
		check(start.x >= 0.0 and start.x <= 1.0 and start.y >= 0.0 and start.y <= 0.6, "puzzle %s điểm đầu trong khung" % m.puzzle_id())


func _walk_to_checkpoint(m: WireMachine) -> TurnResult:
	var last: TurnResult = null
	for k: int in 200:
		var goal: Vector2 = m.point_at_progress(minf(m.progress() + m.max_step * 0.8, m.target_progress()))
		last = m.handle_input(0, {"action": "move", "x": goal.x, "y": goal.y})
		if not last.valid or not last.continues:
			return last
	return last


func _test_walk_along_wire() -> void:
	var m: WireMachine = _machine(1)
	var first: TurnResult = m.handle_input(0, {"action": "move", "x": m.ring_position().x + 0.02, "y": m.ring_position().y})
	check(first.valid and first.continues and first.damage == 0, "một bước hợp lệ chỉ báo 'đang tiếp tục'")
	var done: TurnResult = _walk_to_checkpoint(m)
	check(done != null and done.valid and not done.continues and done.damage == 0, "dẫn tới mốc: lượt xong an toàn")
	check(absf(m.checkpoint() - m.progress()) < 0.001 and m.checkpoint() > 0.3, "mốc cập nhật (%.2f)" % m.checkpoint())
	# Tới cuối dây kết thúc vòng.
	var rounds: int = 0
	while not Ser.get_bool(m.public_view(), "ended") and rounds < 20:
		m.begin_turn(0)
		var r: TurnResult = _walk_to_checkpoint(m)
		check(r.valid and r.damage == 0, "đi dọc dây không bao giờ chạm")
		rounds += 1
	check(Ser.get_bool(m.public_view(), "ended"), "đi hết dây: vòng kết thúc (%d lượt)" % rounds)
	check(not m.handle_input(0, {"action": "move", "x": 0.5, "y": 0.3}).valid, "hết vòng thì từ chối thao tác")


## Kéo vòng ra xa dây theo hướng (dx, dy); trả kết quả của lần đầu bị chạm (hoặc lần cuối).
func _push_away(m: WireMachine, dx: float, dy: float) -> TurnResult:
	var r: TurnResult = null
	for i: int in 30:
		var at: Vector2 = m.ring_position()
		r = m.handle_input(0, {"action": "move", "x": at.x + dx, "y": at.y + dy})
		if not r.continues:
			break
	return r


func _test_touch() -> void:
	var m: WireMachine = _machine(1)
	var ring: Vector2 = m.ring_position()
	var r: TurnResult = _push_away(m, 0.0, 1.0)
	check(r.valid and r.damage == 1 and not r.safe and not r.continues, "kéo ra khỏi dây là chạm: mất 1 mạng")
	check(m.ring_position().distance_to(ring) < 0.001, "chạm thì vòng về mốc")
	var timeout: TurnResult = m.handle_input(0, {"action": "timeout"})
	check(timeout.valid and timeout.damage == 1, "hết giờ cũng là chạm")
	check(not m.handle_input(0, {"action": "nonsense"}).valid, "thao tác lạ bị từ chối")
	var nan_move: TurnResult = m.handle_input(0, {"action": "move", "x": NAN, "y": 0.2})
	check(not nan_move.valid, "tọa độ NaN bị từ chối")


## Góc nhọn của zigzag: băng ngang sang nhánh bên cạnh là chạm dây; đi dọc dây thì qua được hết mọi puzzle.
func _test_no_shortcut() -> void:
	var m: WireMachine = _machine(3)
	check(m.puzzle_id() == "zigzag", "puzzle 3 là zigzag")
	var corner: float = Vector2(0.07, 0.12).distance_to(Vector2(0.178, 0.48))
	while m.progress() < corner - 0.151:
		var ahead: Vector2 = m.point_at_progress(minf(m.progress() + 0.03, corner - 0.15))
		m.handle_input(0, {"action": "move", "x": ahead.x, "y": ahead.y})
	var across: Vector2 = m.point_at_progress(corner + 0.15)
	var hop: TurnResult = null
	for k: int in 4:
		hop = m.handle_input(0, {"action": "move", "x": across.x, "y": across.y})
		if not hop.continues:
			break
	check(hop.damage == 1, "băng tắt qua góc nhọn là chạm dây")
	for i: int in range(1, 5):
		var walker: WireMachine = _machine(i)
		var turns: int = 0
		var last: TurnResult = null
		while turns < 20 and (last == null or (last.damage == 0 and not last.ended_round)):
			walker.begin_turn(0)
			last = _walk_to_checkpoint(walker)
			turns += 1
		check(last.ended_round and last.damage == 0, "đi dọc dây tới hết puzzle %s" % walker.puzzle_id())


func _test_speed_clamp_no_tunnel() -> void:
	# Dây zigzag: gửi điểm ở xa bên kia một khoảng trống không được "nhảy" qua.
	var m: WireMachine = _machine(3)
	var r: TurnResult = _push_away(m, 0.0, 1.0)
	check(r.valid and r.damage == 1, "kéo liên tục ra ngoài dây rồi cũng bị tính là chạm")
	var m2: WireMachine = _machine(1)
	var before: Vector2 = m2.ring_position()
	var aim: Vector2 = m2.point_at_progress(0.2)
	var r2: TurnResult = m2.handle_input(0, {"action": "move", "x": aim.x, "y": aim.y})
	check(r2.valid and m2.ring_position().distance_to(before) <= m2.max_step + 0.0001, "bước bị kẹp ở max_step")


func _test_rounds_and_engine() -> void:
	var ids: Dictionary = {}
	for i: int in 4:
		ids[_machine(i + 1).puzzle_id()] = true
	check(ids.size() >= 3, "vòng khác nhau dùng puzzle khác nhau (%d)" % ids.size())
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "wire"
	var engine: RuleEngine = RuleEngine.create(settings, ["A", "B", "C"], 7, _registry)
	engine.start_match()
	check(engine.machine.get_id() == &"wire", "engine dựng máy wire")
	var view: Dictionary = engine.machine.public_view()
	check(Ser.get_string(view, "id") == "wire" and Ser.get_array(view, "points").size() >= 2, "public_view có id và danh sách điểm")


func _test_net_sanitize() -> void:
	var ok: Dictionary = NetProtocol.sanitize_command({"type": "press", "input": {"action": "move", "x": 0.4, "y": 0.2}})
	check(not ok.is_empty() and Ser.get_dict(ok, "input").has("x"), "lệnh move qua bộ lọc giữ tọa độ")
	var cheat: Dictionary = NetProtocol.sanitize_command({"type": "press", "input": {"action": "auto_run"}})
	check(cheat.is_empty(), "client không gửi được auto_run")
	var huge: Dictionary = NetProtocol.sanitize_command({"type": "press", "input": {"action": "move", "x": 1e9, "y": -1e9}})
	check(not huge.is_empty() and Ser.get_float(Ser.get_dict(huge, "input"), "x") <= 2.0, "tọa độ khổng lồ bị kẹp")


func _test_full_game_all_bots() -> void:
	for seed_value: int in [1, 2, 3]:
		var settings: Dictionary = _balance.duplicate(true)
		settings["machine"] = "wire"
		var engine: RuleEngine = RuleEngine.create(settings, ["A", "B", "C", "D"], seed_value, _registry)
		engine.start_match()
		var brains: Dictionary = {}
		var steps: int = 0
		while engine.phase != RuleEngine.Phase.MATCH_OVER and steps < 6000:
			steps += 1
			var actor: int = BotBrain.who_must_act(engine)
			if actor < 0:
				break
			if not brains.has(actor):
				brains[actor] = BotBrain.new(BotBrain.BASIC, seed_value * 31 + actor)
			var brain: BotBrain = brains[actor]
			engine.apply(brain.command_for(engine, actor))
		check(engine.phase == RuleEngine.Phase.MATCH_OVER, "ván Wire toàn bot seed %d chạy xong (%d bước)" % [seed_value, steps])
