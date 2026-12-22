extends TestRunner
## Ghost cược vào người sẽ thắng: chỉ thống kê, chỉ ghost, chỉ cược người sống khác mình, có kết quả cuối trận.

var _balance: Dictionary = {}
var _registry: CardRegistry
var _engine: RuleEngine


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_rules()
	_test_settlement()
	_test_net_sanitize()
	finish()


func _start(players: int, seed_value: int) -> void:
	var names: Array[String] = []
	for i: int in players:
		names.append("P%d" % i)
	_engine = RuleEngine.create(_balance, names, seed_value, _registry)
	_engine.start_match()
	for p: PlayerState in _engine.match_state.alive_players():
		if _engine.draft_stage(p.id) == RuleEngine.STAGE_CHOICE:
			_engine.apply({"type": "choose_keep_replace", "player": p.id, "choice": "KEEP"})
		if _engine.draft_stage(p.id) == RuleEngine.STAGE_PICK:
			var indices: Array[int] = []
			for i: int in _engine.draft_need(p.id):
				indices.append(i)
			_engine.apply({"type": "pick_cards", "player": p.id, "indices": indices})


func _ghostify(player_id: int) -> void:
	CardEffects.eliminate(_engine.match_state.player_by_id(player_id), "test")


func _test_rules() -> void:
	_start(4, 5)
	_ghostify(3)
	check(_engine.bet_of(3) == -1, "chưa cược thì là -1")
	_engine.apply({"type": "ghost_bet", "player": 0, "target": 1})
	check(_engine.last_error == "not_ghost", "người sống không cược được (%s)" % _engine.last_error)
	_engine.apply({"type": "ghost_bet", "player": 3, "target": 3})
	check(_engine.last_error == "bad_bet_target", "không cược chính mình")
	_engine.apply({"type": "ghost_bet", "player": 3, "target": 9})
	check(_engine.last_error == "bad_bet_target", "không cược người không tồn tại")
	var before: String = str(_engine.match_state.serialize()) + str(_engine.machine.serialize())
	var events: Array[GameEvent] = _engine.apply({"type": "ghost_bet", "player": 3, "target": 1})
	check(events.size() == 1 and events[0].type == GameEvent.GHOST_BET and events[0].is_public(), "cược phát một sự kiện công khai")
	check(_engine.bet_of(3) == 1, "ghi nhận cược")
	check(before == str(_engine.match_state.serialize()) + str(_engine.machine.serialize()), "cược không đổi mìn, thẻ, mạng hay lượt")
	_engine.apply({"type": "ghost_bet", "player": 3, "target": 2})
	check(_engine.last_error == "bet_cooldown" and _engine.bet_of(3) == 1, "cược dồn dập bị chặn (%s)" % _engine.last_error)
	_engine.advance_clock(1.1)
	_engine.apply({"type": "ghost_bet", "player": 3, "target": 2})
	check(_engine.bet_of(3) == 2, "hết thời gian chờ thì đổi cược được")
	_ghostify(2)
	_engine.apply({"type": "ghost_bet", "player": 3, "target": 2})
	check(_engine.last_error == "bad_bet_target", "không cược người đã thành ma")
	var view: GameView = GameView.from_engine(_engine, 3)
	check(view.my_bet == 2, "GameView mang lời cược của mình")
	check(GameView.from_dict(view.to_dict()).my_bet == 2, "lời cược đi qua to_dict/from_dict")


func _test_settlement() -> void:
	_start(3, 8)
	_ghostify(2)
	_engine.apply({"type": "ghost_bet", "player": 2, "target": 0})
	var events: Array[GameEvent] = []
	_run_to_end(events)
	var ended: bool = false
	var result: GameEvent = null
	for e: GameEvent in events:
		if e.type == GameEvent.MATCH_ENDED:
			ended = true
		if e.type == GameEvent.BET_RESULT:
			result = e
	check(ended, "ván kết thúc khi chỉ còn một người")
	check(result != null and Ser.get_int(result.data, "player", -1) == 2, "có kết quả cược của ghost 2")
	if result != null:
		check(Ser.get_bool(result.data, "won") == (_engine.winner_id == 0), "kết quả cược khớp người thắng (%d)" % _engine.winner_id)


## Cho bot chơi hết ván bằng luật thật, thu mọi sự kiện.
func _run_to_end(out: Array[GameEvent]) -> void:
	var brain: BotBrain = BotBrain.new(BotBrain.BASIC, 3)
	var guard: int = 0
	while _engine.phase != RuleEngine.Phase.MATCH_OVER and guard < 4000:
		guard += 1
		var actor: int = BotBrain.who_must_act(_engine)
		if actor < 0:
			return
		var command: Dictionary = brain.command_for(_engine, actor)
		if command.is_empty() or not _engine.match_state.player_by_id(actor).alive:
			out.append_array(_engine.advance_time(1000.0))
		else:
			out.append_array(_engine.apply(command))


func _test_net_sanitize() -> void:
	var clean: Dictionary = NetProtocol.sanitize_command({"type": "ghost_bet", "target": 2, "junk": 1})
	check(Ser.get_string(clean, "type") == "ghost_bet" and Ser.get_int(clean, "target") == 2 and not clean.has("junk"), "sanitize giữ type và target")
