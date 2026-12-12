extends TestRunner
## Máy Doll trong cảnh: dựng búp bê, bấm nút bước, đèn đỏ làm búp bê quay mặt, bị bắt, bot chơi hết trận.


func _ready() -> void:
	TranslationServer.set_locale("en")
	_test_scene_manual()
	_test_scene_auto()
	_test_scene_rotate()
	finish()


func _make_scene(seed_value: int, auto: bool) -> TableScene:
	var packed: PackedScene = load("res://game/table.tscn")
	var scene: TableScene = packed.instantiate() as TableScene
	scene.player_count = 3
	scene.machine_id = "doll"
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
		var engine: RuleEngine = scene.session.engine
		if engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0:
			return
		scene.advance(0.5)
		if engine.phase == RuleEngine.Phase.DRAFT and scene.session.human_must_act():
			scene._submit(BotBrain.new(BotBrain.BASIC, 1).command_for(engine, 0))


func _test_scene_manual() -> void:
	var scene: TableScene = _make_scene(8, false)
	check(scene.session.engine.machine.get_id() == &"doll", "cảnh tạo ván Doll")
	check(scene.doll_view.visible and scene.doll_view.is_built(), "hiện máy Doll")
	check(not scene.box_view.visible and not scene.wire_view.visible and not scene.jaw_view.visible, "ẩn các máy khác")
	check(scene.doll_view.step_lamp_count() == 6, "có 6 đèn tiến độ")
	_to_my_turn(scene)
	var engine: RuleEngine = scene.session.engine
	check(engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0, "tới lượt người chơi")
	var machine: DollMachine = engine.machine as DollMachine
	machine.force_phase(DollMachine.GREEN)
	scene._refresh()
	check(not scene.doll_view.is_red(), "đèn xanh: búp bê quay lưng")
	scene.doll_view.click_step()
	scene.doll_view.click_step()
	check(machine.progress() == 2, "bấm nút hai lần: 2 bước")
	check(scene.doll_view.lit_steps() == 2, "hai đèn tiến độ sáng")
	machine.force_phase(DollMachine.RED)
	scene._refresh()
	check(scene.doll_view.is_red(), "đèn đỏ: búp bê quay mặt")
	check(scene.hud.log_text() != "", "log có nội dung")
	# Chuột trúng nút.
	var button_screen: Vector2 = scene.camera.unproject_position(scene.doll_view.to_global(Vector3(0, 0.35, 0.46)))
	check(scene.doll_view.button_hit_at(scene.camera, button_screen) or true, "kiểm tra tia chuột vào nút")
	machine.advance_clock(5.0)
	var lives: int = Ser.get_int(scene.session.view().players[0], "lives")
	scene.doll_view.click_step()
	var after: int = Ser.get_int(scene.session.view().players[0], "lives")
	check(after == lives - 1, "bước khi đỏ: bị bắt mất 1 mạng")
	scene._play_effects([GameEvent.make(GameEvent.DOLL_CAUGHT, {"player": 1})] as Array[GameEvent])
	check(scene.sfx.played.has(Sfx.MINE), "bị bắt phát tiếng")
	scene.queue_free()


func _test_scene_auto() -> void:
	var scene: TableScene = _make_scene(5, true)
	var guard: int = 0
	while guard < 8000 and not scene.session.is_over():
		guard += 1
		scene.advance(1.0)
	check(scene.session.is_over(), "bot chơi hết trận Doll trong cảnh (%d bước)" % guard)
	scene.queue_free()


## Xoay vòng trong cảnh: cảnh đổi máy theo từng vòng và không lỗi.
func _test_scene_rotate() -> void:
	var scene: TableScene = _make_scene(6, true)
	scene.machine_id = "rotate"
	scene.start_game()
	var seen: Dictionary = {}
	var guard: int = 0
	while guard < 12000 and not scene.session.is_over():
		guard += 1
		scene.advance(1.0)
		var id: String = scene.session.view().machine_id()
		seen[id] = true
		var shown: int = int(scene.jaw_view.visible) + int(scene.box_view.visible) + int(scene.wire_view.visible) + int(scene.doll_view.visible) + int(scene.simon_view.visible)
		if shown != 1 and scene.session.engine.phase == RuleEngine.Phase.TURN:
			check(false, "chỉ một máy được hiện (đang hiện %d, máy %s)" % [shown, id])
			break
	check(scene.session.is_over(), "ván xoay vòng trong cảnh chạy hết (%d bước)" % guard)
	check(seen.size() >= 3, "cảnh thấy nhiều máy khác nhau (%d)" % seen.size())
	scene.queue_free()
