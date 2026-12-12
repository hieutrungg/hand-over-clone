extends TestRunner
## Máy Buzz Wire trong cảnh: dựng dây, chuột nắm và kéo vòng, chạm dây, bot chơi hết trận.


func _ready() -> void:
	TranslationServer.set_locale("en")
	_test_scene_manual()
	_test_scene_auto()
	finish()


func _make_scene(seed_value: int, auto: bool) -> TableScene:
	var packed: PackedScene = load("res://game/table.tscn")
	var scene: TableScene = packed.instantiate() as TableScene
	scene.player_count = 3
	scene.machine_id = "wire"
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


func _test_scene_manual() -> void:
	var scene: TableScene = _make_scene(8, false)
	check(scene.session.engine.machine.get_id() == &"wire", "cảnh tạo ván Wire")
	check(scene.wire_view.visible and scene.wire_view.is_built(), "hiện máy Wire")
	check(not scene.box_view.visible and not scene.jaw_view.visible, "ẩn Jaw và Box")
	check(scene.wire_view.segment_count() >= 8, "dây có nhiều đoạn (%d)" % scene.wire_view.segment_count())
	_to_my_turn(scene)
	var engine: RuleEngine = scene.session.engine
	check(engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0, "tới lượt người chơi")
	# Đổi hệ tọa độ: vòng ở đầu dây, nắm và kéo dọc dây bằng đường lệnh như chuột.
	var view: GameView = scene.session.view()
	var ring0: Vector2 = scene.wire_view.ring_wire_position()
	check(ring0.distance_to(Vector2(Ser.get_float({"v": Ser.get_array(view.machine, "ring")[0]}, "v"), Ser.get_float({"v": Ser.get_array(view.machine, "ring")[1]}, "v"))) < 0.01, "vòng nằm ở điểm đầu dây")
	var local_back: Vector2 = scene.wire_view.local_to_wire(scene.wire_view.wire_to_local(Vector2(0.37, 0.22)))
	check(local_back.distance_to(Vector2(0.37, 0.22)) < 0.0001, "ánh xạ tọa độ dây <-> cảnh khứ hồi")
	# Chuột: nắm vòng ở đúng vị trí vòng trên màn hình, kéo tới điểm kế trên dây.
	scene.wire_view.snap_ring()
	var ring_screen: Vector2 = scene.camera.unproject_position(scene.wire_view.ring_world_position())
	var picked: Vector2 = scene.wire_view.screen_to_wire(scene.camera, ring_screen)
	check(picked.distance_to(scene.wire_view.ring_wire_position()) < 0.02, "tia chuột trúng đúng chỗ vòng (%.3f)" % picked.distance_to(scene.wire_view.ring_wire_position()))
	scene._wire_grab(true, ring_screen)
	check(scene._wire_dragging, "bấm chuột trái trên vòng thì nắm được")
	scene._wire_grab(false, ring_screen)
	check(not scene._wire_dragging, "thả chuột thì buông vòng")
	scene._wire_grab(true, Vector2(5, 5))
	check(not scene._wire_dragging, "bấm xa vòng thì không nắm")

	var moves: int = 0
	var lives_before: int = _my_lives(scene.session.view())
	for k: int in 120:
		var v: GameView = scene.session.view()
		if v.phase != RuleEngine.Phase.TURN or not v.is_my_turn():
			break
		var cmd: Dictionary = ViewBot.wire_command(v.machine)
		scene._submit(cmd)
		moves += 1
	check(moves > 3, "kéo vòng bằng nhiều lệnh nhỏ (%d)" % moves)
	check(_my_lives(scene.session.view()) == lives_before, "đi dọc dây không mất mạng")
	check(scene.wire_view.done_segment_count() > 0, "đoạn dây đã qua đổi màu xanh")
	var checkpoint: float = Ser.get_float(scene.session.view().machine, "checkpoint")
	check(checkpoint > 0.3, "đã qua mốc đầu (%.2f)" % checkpoint)

	# Hiệu ứng chạm dây.
	var touch: Array[GameEvent] = [GameEvent.make(GameEvent.WIRE_TOUCH, {"player": 1, "x": 0.5, "y": 0.3})]
	scene._play_effects(touch)
	check(scene.sfx.played.has(Sfx.MINE), "chạm dây phát tiếng buzz")
	check(EventText.format(touch[0], {}) != "", "có mô tả sự kiện chạm dây")
	scene.queue_free()


func _my_lives(view: GameView) -> int:
	for p: Dictionary in view.players:
		if Ser.get_int(p, "id", -1) == view.my_id:
			return Ser.get_int(p, "lives")
	return -1


func _test_scene_auto() -> void:
	var scene: TableScene = _make_scene(5, true)
	var guard: int = 0
	while guard < 8000 and not scene.session.is_over():
		guard += 1
		scene.advance(1.0)
	check(scene.session.is_over(), "bot chơi hết trận Wire trong cảnh (%d bước)" % guard)
	scene.queue_free()
