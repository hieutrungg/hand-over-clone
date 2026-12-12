extends TestRunner
## Dựng cảnh chính và chơi hết trận qua cảnh: một lần bot chơi thay người, một lần "người" bấm qua đúng các control giao diện.


func _ready() -> void:
	TranslationServer.set_locale("en")
	_test_auto_match()
	_test_human_driven_match()
	finish()


func _make_scene(players: int, seed_value: int, auto: bool) -> TableScene:
	var packed: PackedScene = load("res://game/table.tscn")
	var node: Node = packed.instantiate()
	check(node is TableScene, "main.tscn có script TableScene")
	var scene: TableScene = node
	scene.player_count = players
	if auto:
		scene.auto_human = BotBrain.new(BotBrain.BASIC, 3)
	add_child(scene)
	scene.seed_value = seed_value
	scene.start_game()
	return scene


func _test_auto_match() -> void:
	var scene: TableScene = _make_scene(4, 21, true)
	check(scene.jaw_view.button_count() == 18, "máy Jaw có 18 nút")
	check(scene.get_child_count() > 6, "cảnh đã dựng bàn, đèn, camera")
	var steps: int = 0
	var hand_ok: bool = true
	while not scene.session.is_over() and steps < 4000:
		scene.advance(1.0)
		steps += 1
		var me: PlayerState = scene.session.engine.match_state.player_by_id(0)
		if me.alive and scene.session.engine.phase == RuleEngine.Phase.TURN:
			var shown: int = scene.hud.hand_button_count()
			if shown != me.cards.size():
				hand_ok = false
	check(scene.session.is_over(), "ván trong cảnh kết thúc (%d bước)" % steps)
	check(hand_ok, "số thẻ trên HUD luôn khớp tay bài")
	check(scene.result.visible, "hiện màn kết thúc")
	check(not scene.result.winner_text().is_empty(), "màn kết thúc ghi người thắng")
	check(scene.hud.log_text().contains("wins the match"), "log có dòng kết thúc trận")
	check(scene.hud.log_text().contains(" begins"), "log có dòng bắt đầu vòng")
	check(scene.hud.log_text().contains("presses button"), "log có dòng bấm nút")
	check(scene.jaw_view.is_closed() or scene.session.engine.phase == RuleEngine.Phase.MATCH_OVER, "hàm đóng ở cuối")

	# Chơi lại từ màn kết thúc.
	scene.result.press_play_again()
	check(not scene.result.visible, "chơi lại thì ẩn màn kết thúc")
	check(scene.session.engine.phase == RuleEngine.Phase.DRAFT and scene.session.engine.match_state.round_state.round_index == 1, "ván mới bắt đầu ở vòng 1")
	check(scene.hud.log_text().contains("The match begins") and not scene.hud.log_text().contains("wins the match"), "log được xóa khi chơi lại")

	# Đổi ngôn ngữ bằng phím L.
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_L
	key.pressed = true
	scene._unhandled_input(key)
	check(TranslationServer.get_locale().begins_with("vi"), "phím L đổi sang tiếng Việt")
	scene._unhandled_input(key)
	check(TranslationServer.get_locale().begins_with("en"), "phím L đổi lại tiếng Anh")
	scene.queue_free()


func _human_press(scene: TableScene) -> void:
	var engine: RuleEngine = scene.session.engine
	var buttons: Array = Ser.get_array(engine.machine.public_view(), "buttons")
	for i: int in buttons.size():
		if str(buttons[i]) == JawMachine.STATE_UP:
			scene.jaw_view.click_index(i)
			return


func _test_human_driven_match() -> void:
	var scene: TableScene = _make_scene(3, 8, false)
	var engine: RuleEngine = scene.session.engine
	var drafted: bool = false
	var kept: bool = false
	var played: int = 0
	var steps: int = 0
	var rejected_shown: bool = false
	while not scene.session.is_over() and steps < 6000:
		steps += 1
		scene.advance(1.0)
		if scene.session.is_over() or not scene.session.human_must_act():
			continue
		if engine.phase == RuleEngine.Phase.DRAFT:
			var stage: String = engine.draft_stage(0)
			if stage == RuleEngine.STAGE_CHOICE:
				check(scene.draft.visible and scene.draft.mode() == "choice", "hiện lựa chọn KEEP/REPLACE")
				scene.draft.choice_made.emit("KEEP")
				kept = true
			elif stage == RuleEngine.STAGE_PICK:
				check(scene.draft.visible and scene.draft.mode() == "pick", "hiện màn chọn thẻ")
				check(not scene.draft.confirm_enabled(), "chưa chọn thì CONFIRM bị khóa")
				var need: int = engine.draft_need(0)
				for i: int in need + 1:
					scene.draft.toggle_card(i)
				check(scene.draft.selected_indices().size() == need, "không chọn quá %d thẻ" % need)
				check(scene.draft.confirm_enabled(), "chọn đủ thì CONFIRM mở")
				scene.draft.confirm()
				drafted = true
		elif engine.phase == RuleEngine.Phase.TURN:
			if engine.infant_target() == 0:
				scene._submit({"type": "infant_response", "in_time": true})
				continue
			if not rejected_shown:
				rejected_shown = true
				scene._on_card_pressed(&"khong_co")
				check(scene.hud.log_text().contains("not allowed"), "lệnh sai hiện lỗi trong log")
			var me: PlayerState = engine.match_state.player_by_id(0)
			if engine.presses_done() == 0 and played < 40:
				for id: StringName in me.cards:
					if CardEffects.check_play(engine.cc, 0, id, engine.played_this_turn(), 2).is_empty():
						scene.hud.card_pressed.emit(id)
						played += 1
						break
			if engine.phase == RuleEngine.Phase.TURN and engine.active_player() == 0 and engine.presses_done() < engine.presses_required():
				_human_press(scene)
	check(scene.session.is_over(), "ván người chơi qua giao diện kết thúc (%d bước)" % steps)
	check(drafted, "người chơi đã chọn thẻ qua màn chọn thẻ")
	check(kept or scene.session.engine.match_state.round_state.round_index == 1, "đã qua bước KEEP/REPLACE khi nhiều vòng")
	check(played > 0, "người chơi đã dùng thẻ qua HUD")
	check(scene.result.visible, "hiện màn kết thúc")
	check(not scene.draft.visible, "màn chọn thẻ ẩn khi hết trận")
	scene.queue_free()
