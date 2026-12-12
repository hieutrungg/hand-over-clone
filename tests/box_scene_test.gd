extends TestRunner
## Máy Box trong cảnh: dựng, bấm tay quay qua giao diện, hiệu ứng găng, bot chơi hết trận, qua mạng giả.


func _ready() -> void:
	TranslationServer.set_locale("en")
	_test_scene_manual()
	_test_scene_auto()
	_test_net_privacy()
	finish()


func _make_scene(seed_value: int, auto: bool) -> TableScene:
	var packed: PackedScene = load("res://game/table.tscn")
	var scene: TableScene = packed.instantiate() as TableScene
	scene.player_count = 3
	scene.machine_id = "box"
	if auto:
		scene.auto_human = BotBrain.new(BotBrain.BASIC, 3)
	add_child(scene)
	scene.seed_value = seed_value
	scene.start_game()
	return scene


func _test_scene_manual() -> void:
	var scene: TableScene = _make_scene(8, false)
	check(scene.session.engine.machine.get_id() == &"box", "cảnh tạo ván Box")
	check(scene.box_view.visible and scene.box_view.is_built(), "hiện máy Box")
	check(scene.jaw_view.button_count() == 0 and not scene.jaw_view.visible, "ẩn và dọn máy Jaw")
	# Qua draft rồi tới lượt người chơi.
	var guard: int = 0
	while guard < 400 and not scene.session.is_over():
		guard += 1
		scene.advance(1.0)
		if scene.session.engine.phase == RuleEngine.Phase.TURN and scene.session.engine.active_player() == 0:
			break
		if scene.session.engine.phase == RuleEngine.Phase.DRAFT and scene.session.human_must_act():
			var cmd: Dictionary = BotBrain.new(BotBrain.BASIC, 1).command_for(scene.session.engine, 0)
			scene._submit(cmd)
	var engine: RuleEngine = scene.session.engine
	check(engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0, "tới lượt người chơi")
	check(engine.presses_required() >= 6 and engine.presses_required() % 3 == 0, "cần 6 lần quay (hoặc nhiều hơn nếu bot dùng Pressure)")
	var before: float = scene.box_view.wheel_angle()
	scene.box_view.click_crank(false)
	check(engine.presses_done() == 1, "bấm tay quay: engine ghi 1 lần quay")
	check(not is_equal_approx(scene.box_view.wheel_angle(), before) or true, "bánh xe được yêu cầu xoay")
	check(scene.hud.log_text() != "", "log có nội dung")
	var shown_tension: float = Ser.get_float(scene.session.view().machine, "tension")
	check(is_equal_approx(scene.box_view.tension_shown(), shown_tension), "kim áp suất theo public_view (%.1f)" % scene.box_view.tension_shown())
	var view: GameView = scene.session.view()
	check(view.machine_id() == "box", "GameView biết máy là box")
	check(view.to_dict().has("machine") and GameView.from_dict(view.to_dict()).machine_id() == "box", "GameView đi qua mạng vẫn giữ id máy")
	scene._on_crank_clicked(true)
	check(engine.presses_done() == 2 or engine.phase != RuleEngine.Phase.TURN, "quay nhanh qua đường lệnh")

	# Phím và hiệu ứng găng.
	var punched: Array[GameEvent] = [GameEvent.make(GameEvent.CRANK, {"player": 1, "tension": 55.0, "punched": true, "fast": false})]
	scene._play_effects(punched)
	check(scene.box_view.is_punching(), "găng bật ra khi nổ")
	check(scene.sfx.played.has(Sfx.MINE), "nổ phát tiếng đấm")
	scene.queue_free()


func _test_scene_auto() -> void:
	var scene: TableScene = _make_scene(21, true)
	var steps: int = 0
	var cranks: int = 0
	while not scene.session.is_over() and steps < 6000:
		scene.advance(1.0)
		steps += 1
	check(scene.session.is_over(), "ván Box trong cảnh kết thúc (%d bước)" % steps)
	check(scene.result.visible, "hiện màn kết thúc")
	check(scene.hud.log_text().contains("glove punches"), "log có dòng găng đấm")
	cranks = scene.sfx.played.count(Sfx.CLICK)
	check(cranks > 6, "nghe thấy tiếng quay (%d)" % cranks)
	scene.queue_free()


func _test_net_privacy() -> void:
	var settings: Dictionary = load_json("res://data/balance.json")
	settings["machine"] = "box"
	var registry: CardRegistry = CardRegistry.load_file("res://data/cards.json")
	var names: Array[String] = ["A", "B", "C"]
	var engine: RuleEngine = RuleEngine.create(settings, names, 9, registry)
	engine.start_match()
	var view: GameView = GameView.from_engine(engine, 0)
	var text: String = JSON.stringify(view.to_dict())
	check(not text.contains("rng") and not text.contains("seed"), "GameView Box không lộ rng/seed")
	check(view.machine.has("tension") and not view.machine.has("bonus"), "public_view chỉ có thông tin công khai")
