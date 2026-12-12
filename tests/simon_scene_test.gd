extends TestRunner
## Máy Simon trong cảnh: dựng ô màu, phát lại chuỗi, chuột bấm ô, bấm sai mất mạng, bot chơi hết trận.


func _ready() -> void:
	TranslationServer.set_locale("en")
	_test_manual()
	_test_auto()
	finish()


func _make_scene(seed_value: int, auto: bool) -> TableScene:
	var packed: PackedScene = load("res://game/table.tscn")
	var scene: TableScene = packed.instantiate() as TableScene
	scene.player_count = 3
	scene.machine_id = "simon"
	if auto:
		scene.auto_human = BotBrain.new(BotBrain.BASIC, 3)
	add_child(scene)
	scene.seed_value = seed_value
	scene.start_game()
	return scene


func _to_my_turn(scene: TableScene) -> void:
	var guard: int = 0
	while guard < 600 and not scene.session.is_over():
		guard += 1
		scene.advance(1.0)
		var engine: RuleEngine = scene.session.engine
		if engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0:
			return
		if engine.phase == RuleEngine.Phase.DRAFT and scene.session.human_must_act():
			scene._submit(BotBrain.new(BotBrain.BASIC, 1).command_for(engine, 0))


func _my_lives(view: GameView) -> int:
	for p: Dictionary in view.players:
		if Ser.get_int(p, "id", -1) == view.my_id:
			return Ser.get_int(p, "lives")
	return -1


func _test_manual() -> void:
	var scene: TableScene = _make_scene(8, false)
	check(scene.session.engine.machine.get_id() == &"simon", "cảnh tạo ván Simon")
	check(scene.simon_view.visible and scene.simon_view.is_built(), "hiện máy Simon")
	check(not scene.box_view.visible and not scene.wire_view.visible and not scene.doll_view.visible and not scene.jaw_view.visible, "ẩn bốn máy kia")
	_to_my_turn(scene)
	var engine: RuleEngine = scene.session.engine
	check(engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0, "tới lượt người chơi")
	check(scene.simon_view.serial_shown() > 0, "đã phát chuỗi cho lượt này (serial %d)" % scene.simon_view.serial_shown())
	# Trong lúc chuỗi đang nháy thì chuột bị bỏ qua.
	scene.simon_view.play_sequence()
	check(scene.simon_view.is_playing(), "đang phát lại chuỗi")
	var before: int = Ser.get_int(scene.session.view().machine, "index")
	scene.simon_view.click_color(0)
	check(Ser.get_int(scene.session.view().machine, "index") == before, "bấm khi đang phát lại bị bỏ qua")
	scene.simon_view.stop_playback()
	check(not scene.simon_view.is_playing() and scene.simon_view.lit_pad_count() == 0, "dừng phát lại: mọi ô tắt")
	# Tia chuột trúng đúng ô: chiếu từ vị trí ô trên màn hình.
	var view: GameView = scene.session.view()
	var seq: Array = Ser.get_array(view.machine, "sequence")
	var first: int = Ser.get_int({"c": seq[0]}, "c")
	var screen: Vector2 = scene.camera.unproject_position(scene.simon_view.to_global(Vector3(SimonView.PAD_POS[first].x, 0.35, SimonView.PAD_POS[first].y)))
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(scene.simon_view.color_hit_at(scene.camera, screen) == first, "tia chuột trúng ô màu (%d)" % scene.simon_view.color_hit_at(scene.camera, screen))
	scene.simon_view.click_color(first)
	check(Ser.get_int(scene.session.view().machine, "index") == 1, "bấm đúng màu đầu: index = 1")
	# Phím mũi tên và bấm sai: mất mạng, lượt chuyển.
	var lives_before: int = _my_lives(scene.session.view())
	var wrong: int = (Ser.get_int({"c": seq[1]}, "c") + 1) % 4
	scene.simon_view.click_color(wrong)
	check(_my_lives(scene.session.view()) == lives_before - 1, "bấm sai màu mất 1 mạng")
	scene.queue_free()


func _test_auto() -> void:
	var scene: TableScene = _make_scene(5, true)
	var guard: int = 0
	while guard < 6000 and not scene.session.is_over():
		guard += 1
		scene.advance(1.0)
	check(scene.session.is_over(), "bot chơi hết trận Simon trong cảnh (%d bước)" % guard)
	scene.queue_free()
