extends TestRunner
## Ghost (T-401): thì thầm một lần mỗi vòng, chỉ là hiệu ứng, ghost không bấm/dùng thẻ được.

var _balance: Dictionary = {}
var _registry: CardRegistry
var _engine: RuleEngine


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_whisper_rules()
	_test_round_reset()
	_test_view()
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


func _test_whisper_rules() -> void:
	_start(3, 21)
	check(_engine.phase == RuleEngine.Phase.TURN, "ván vào lượt đầu")
	var active: int = _engine.active_player()
	var ghost_id: int = (active + 1) % 3
	var other_id: int = (active + 2) % 3
	check(_engine.whispers_left(ghost_id) == 0, "người sống không có lời thì thầm")
	_engine.apply({"type": "ghost_whisper", "player": other_id})
	check(_engine.last_error == "not_ghost", "người sống thì thầm bị từ chối (%s)" % _engine.last_error)

	_ghostify(ghost_id)
	check(_engine.whispers_left(ghost_id) == 1, "ghost có 1 lời thì thầm mỗi vòng")
	var before: String = str(_engine.match_state.serialize()) + str(_engine.machine.serialize())
	var events: Array[GameEvent] = _engine.apply({"type": "ghost_whisper", "player": ghost_id})
	check(events.size() == 1 and events[0].type == GameEvent.GHOST_WHISPER and events[0].is_public(), "thì thầm phát một sự kiện công khai")
	check(Ser.get_int(events[0].data, "target", -1) == active, "lời thì thầm nhắm vào người đang giữ lượt")
	var after: String = str(_engine.match_state.serialize()) + str(_engine.machine.serialize())
	check(before == after, "thì thầm không đổi mìn, thẻ, mạng hay lượt")
	check(_engine.whispers_left(ghost_id) == 0, "dùng xong còn 0 lời")
	_engine.apply({"type": "ghost_whisper", "player": ghost_id})
	check(_engine.last_error == "no_whispers_left", "thì thầm lần hai bị từ chối (%s)" % _engine.last_error)

	_engine.apply({"type": "press", "player": ghost_id, "index": 0})
	check(_engine.last_error == "dead", "ghost không bấm được nút (%s)" % _engine.last_error)
	_engine.apply({"type": "use_card", "player": ghost_id, "card_id": "hint"})
	check(_engine.last_error == "dead", "ghost không dùng được thẻ (%s)" % _engine.last_error)
	check(_engine.active_player() == active, "lệnh của ghost không làm đổi lượt")


func _test_round_reset() -> void:
	_start(3, 33)
	var ghost_id: int = (_engine.active_player() + 1) % 3
	_ghostify(ghost_id)
	_engine.apply({"type": "ghost_whisper", "player": ghost_id})
	check(_engine.whispers_left(ghost_id) == 0, "đã dùng lời thì thầm vòng 1")
	var brain: BotBrain = BotBrain.new(BotBrain.BASIC, 5)
	var guard: int = 0
	var round_one: int = _engine.match_state.round_state.round_index
	while _engine.phase != RuleEngine.Phase.MATCH_OVER and _engine.match_state.round_state.round_index == round_one and guard < 3000:
		guard += 1
		var actor: int = BotBrain.who_must_act(_engine)
		var command: Dictionary = brain.command_for(_engine, actor)
		if command.is_empty():
			break
		_engine.apply(command)
	if _engine.phase == RuleEngine.Phase.MATCH_OVER:
		var winner: PlayerState = _engine.match_state.player_by_id(_engine.winner_id)
		check(winner != null and winner.alive and winner.id != ghost_id, "hết ván còn đúng một người sống, không phải ghost")
		_engine.apply({"type": "ghost_whisper", "player": ghost_id})
		check(_engine.last_error == "match_over", "hết ván không thì thầm được")
	else:
		check(_engine.match_state.round_state.round_index == round_one + 1, "sang vòng mới")
		check(_engine.whispers_left(ghost_id) == 1, "sang vòng mới ghost có lại lời thì thầm")


func _test_view() -> void:
	_start(3, 44)
	var ghost_id: int = (_engine.active_player() + 1) % 3
	_ghostify(ghost_id)
	var view: GameView = GameView.from_engine(_engine, ghost_id)
	check(view.is_ghost() and view.whispers_left == 1, "GameView báo ghost và số lời thì thầm")
	check(view.my_cards.is_empty() and view.playable.is_empty(), "ghost không có thẻ")
	var copy: GameView = GameView.from_dict(view.to_dict())
	check(copy.is_ghost() and copy.whispers_left == 1, "GameView giữ thông tin ghost qua JSON")
	var alive_view: GameView = GameView.from_engine(_engine, _engine.active_player())
	check(not alive_view.is_ghost() and alive_view.whispers_left == 0, "người sống không phải ghost")
	check(NetProtocol.sanitize_command({"type": "ghost_whisper", "player": 0, "x": 1}) == {"type": "ghost_whisper"}, "lệnh ghost_whisper qua được bộ lọc mạng")
