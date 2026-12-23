extends TestRunner
## Các lỗi tìm thấy khi review (T-1102): giờ chọn thẻ, giờ của Wire, thời gian chờ khi chơi một mình,
## tay mất đúng bên, người bị loại gục xuống bàn, thống kê đủ người, phòng chờ vừa cửa sổ mặc định.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_draft_timeout()
	_test_elimination_reason()
	_test_draft_keep_timeout()
	_test_wire_limit()
	_test_cards_before_action()
	_test_banned_redraw()
	_test_jaw_difficulty()
	_test_solo_cooldown()
	_test_stats()
	await _test_avatar()
	await _test_lobby_fits()
	await _test_touch()
	await _test_reach_all()
	_test_two_hands()
	_test_known_buttons()
	await _test_draft_swap()
	await _test_hidden_machines_do_not_block()
	await _test_my_turn_aim()
	await _test_locked_card()
	_test_look_network()
	await _test_wardrobe_screen()
	finish()


func _engine(overrides: Dictionary = {}) -> RuleEngine:
	var settings: Dictionary = _balance.duplicate(true)
	settings.merge(overrides, true)
	var names: Array[String] = ["A", "B", "C"]
	var engine: RuleEngine = RuleEngine.create(settings, names, 5, _registry)
	engine.start_match()
	return engine


## Đã động vào máy thì hết pha thẻ, kể cả thao tác chưa xong lượt.
func _test_cards_before_action() -> void:
	for id: String in ["wire", "doll", "simon", "box"]:
		var engine: RuleEngine = _engine({"machine": id})
		engine.advance_time(Ser.get_float(_balance, "draft_seconds") + 1.0)
		var who: int = engine.active_player()
		var me: PlayerState = engine.match_state.player_by_id(who)
		me.cards = [&"pass"]
		check(GameView.from_engine(engine, who).playable == [&"pass"], "%s: đầu lượt dùng được thẻ" % id)
		var input: Dictionary = {"action": "crank"}
		if id == "wire":
			var at: Vector2 = (engine.machine as WireMachine).ring_position()
			input = {"action": "move", "x": at.x + 0.01, "y": at.y}
		elif id == "doll":
			input = {"action": DollMachine.ACTION_ADVANCE}
		elif id == "simon":
			input = {"action": "press", "color": (engine.machine as SimonMachine).sequence()[0]}
		engine.apply({"type": "press", "player": who, "input": input})
		check(engine.active_player() == who, "%s: lượt chưa xong" % id)
		check(GameView.from_engine(engine, who).playable.is_empty(), "%s: thao tác dở dang thì thẻ bị khóa" % id)
		engine.apply({"type": "use_card", "player": who, "card_id": "pass"})
		check(engine.last_error == "card_phase_over" and me.cards.size() == 1, "%s: không bỏ lượt giữa chừng được" % id)


## Phòng tắt Trap/Event thì Shuffle và Replacement cũng không bốc ra.
func _test_banned_redraw() -> void:
	var engine: RuleEngine = _engine({"traps_enabled": false, "events_enabled": false})
	engine.advance_time(Ser.get_float(_balance, "draft_seconds") + 1.0)
	var leaked: int = 0
	for i: int in 200:
		var me: PlayerState = engine.match_state.player_by_id(0)
		me.cards = [&"replacement", &"pass", &"pass", &"pass"]
		CardEffects.play(engine.cc, 0, &"replacement")
		leaked += me.cards.count(&"trap") + me.cards.count(&"event")
	check(leaked == 0, "thẻ bị tắt không lọt vào tay (%d)" % leaked)


func _test_jaw_difficulty() -> void:
	var expected: Dictionary = {"relaxed": 1, "normal": 1, "hard": 2, "extreme": 3}
	for level: String in expected:
		var engine: RuleEngine = _engine({"machine": "jaw", "difficulty_level": level})
		var mines: int = expected[level]
		check((engine.machine as JawMachine).mine_indices().size() == mines, "Jaw mức %s có %d mìn" % [level, mines])


func _test_draft_timeout() -> void:
	var engine: RuleEngine = _engine()
	var limit: float = Ser.get_float(_balance, "draft_seconds")
	engine.apply({"type": "pick_cards", "player": 0, "indices": [0, 1, 2]})
	var mine: Array[StringName] = engine.match_state.player_by_id(0).cards.duplicate()
	engine.advance_time(limit - 1.0)
	check(engine.phase == RuleEngine.Phase.DRAFT, "chưa hết giờ thì vẫn chọn thẻ")
	check(is_equal_approx(GameView.from_engine(engine, 1).turn_timer, 1.0), "GameView báo giờ chọn thẻ còn lại")
	var late: int = 0
	for e: GameEvent in engine.advance_time(1.1):
		if e.type == GameEvent.TURN_TIMEOUT:
			late += 1
	check(engine.phase == RuleEngine.Phase.TURN, "hết giờ chọn thẻ thì ván chạy tiếp")
	check(late == 2, "chỉ hai người chưa chọn bị báo hết giờ (%d)" % late)
	check(engine.match_state.player_by_id(0).cards == mine, "người chọn xong giữ nguyên thẻ")
	check(engine.match_state.player_by_id(1).cards.size() == 3, "người bỏ máy vẫn đủ 3 thẻ")
	var free: RuleEngine = _engine({"turn_seconds": 0})
	free.advance_time(9999.0)
	check(free.phase == RuleEngine.Phase.DRAFT, "phòng không giới hạn giờ thì không tự chọn")


func _test_draft_keep_timeout() -> void:
	var engine: RuleEngine = _engine()
	engine.advance_time(1000.0)
	for p: PlayerState in engine.match_state.players:
		p.cards = [&"pass", &"cleanse"]
	var events: Array[GameEvent] = []
	engine._end_round(events)
	check(engine.draft_stage(0) == RuleEngine.STAGE_CHOICE, "vòng sau có bước KEEP/REPLACE")
	engine.advance_time(1000.0)
	var hand: Array[StringName] = engine.match_state.player_by_id(0).cards
	check(engine.phase == RuleEngine.Phase.TURN and hand.size() == 3 and hand[0] == &"pass", "hết giờ thì KEEP và bù đủ 3 thẻ")


func _test_wire_limit() -> void:
	var expected: Array[Array] = [["wire", 30, 20.0], ["wire", 10, 10.0], ["wire", 0, 0.0], ["jaw", 30, 30.0]]
	for row: Array in expected:
		var engine: RuleEngine = _engine({"machine": row[0], "turn_seconds": row[1]})
		for id: int in 3:
			engine.apply({"type": "pick_cards", "player": id, "indices": [0, 1, 2]})
		check(str(engine.match_state.round_state.turn_timer) == str(row[2]), "giờ lượt %s" % str(row))


func _test_solo_cooldown() -> void:
	var session: LocalSession = LocalSession.create(_balance, "You", 2, 5, _registry)
	session.start()
	CardEffects.eliminate(session.engine.match_state.player_by_id(0), "test")
	session.submit({"type": "gesture", "gesture": 1})
	session.tick(1.5)
	check(not session.submit({"type": "gesture", "gesture": 1}).is_empty(), "ma chơi một mình làm cử chỉ lần hai được")


func _test_stats() -> void:
	TranslationServer.set_locale("en")
	var scene: TableScene = (load("res://game/table.tscn") as PackedScene).instantiate() as TableScene
	scene.player_count = 3
	add_child(scene)
	scene.set_process(false)
	var events: Array[GameEvent] = CardEffects.eliminate(scene.session.engine.match_state.player_by_id(1), "gunman")
	scene._play_effects(events)
	scene._refresh()
	var text: String = scene._stats_text(scene._view())
	check(text.split("\n").size() == 3 and text.contains("You: 0 cards"), "thống kê có đủ mọi người (%s)" % text)
	check(text.contains("Bot 1: 0 cards used / 2 lives lost"), "bị Event loại thì tính mất cả 2 mạng")
	scene.draft.set_timer(12.3)
	check(scene.draft._sub.text.contains("13"), "màn chọn thẻ hiện giây còn lại")
	scene.queue_free()


func _test_avatar() -> void:
	var avatar: Avatar = Avatar.new()
	add_child(avatar)
	avatar.build("X", Color.RED, true, Wardrobe.default_for(0))
	var skeleton: Skeleton3D = avatar._find_skeleton(avatar._model)
	var joints: Array[Vector3] = []
	for bone: String in ["thigh_l", "calf_l", "foot_l"]:
		joints.append(avatar.to_local(skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)))
	check(joints[1].z < joints[0].z - 0.3 and absf(joints[1].y - joints[0].y) < 0.1, "ngồi: đùi đưa ngang về phía bàn")
	check(joints[2].y < joints[1].y - 0.3 and joints[2].y > 0.0, "ngồi: cẳng chân thả xuống, không chìm sàn (%s)" % str(joints))
	for lost: int in [1, 2]:
		avatar.play_hand_loss(2 - lost)
		avatar.apply_state("X", lost, true, false)
		var peak: Array[float] = [0.0, 0.0]
		var start: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < 500:
			for i: int in 2:
				peak[i] = maxf(peak[i], avatar._hands[i].position.y - Avatar.HAND_REST_Y)
			await get_tree().process_frame
		check(peak[lost - 1] > 0.1 and peak[2 - lost] < 0.01, "lần mất %d: tay giật đúng là tay bị băng %s" % [lost, str(peak)])
	var rig: Skeleton3D = avatar._skeleton
	check(rig.get_bone_pose_scale(rig.find_bone("hand_l")).x < 0.01 and avatar._stumps[0].visible, "mất tay: bàn tay biến mất, hiện băng gạc")
	avatar.apply_state("X", 0, true, false)
	await get_tree().process_frame
	await get_tree().process_frame
	check(rig.get_bone_pose_scale(rig.find_bone("hand_l")).x > 0.9 and not avatar._stumps[0].visible, "hồi mạng: bàn tay trở lại")
	for i: int in 2:
		var wrist: Vector3 = rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand_" + Avatar.SIDES[i])).origin)
		check(wrist.distance_to(avatar._hands[i].global_position) < 0.03, "cổ tay %d chạm mốc trên bàn (%.3f)" % [i, wrist.distance_to(avatar._hands[i].global_position)])
	avatar.show_gesture("1")
	await get_tree().create_timer(0.3).timeout
	avatar.show_gesture("2")
	await get_tree().create_timer(2.2).timeout
	check(is_equal_approx(avatar._hands[0].position.y, Avatar.HAND_REST_Y), "cử chỉ chồng nhau xong tay về chỗ cũ")
	avatar.show_gesture("67", true)
	var left_up: bool = false
	var right_up: bool = false
	var until: int = Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var gap: float = avatar._hands[0].position.y - avatar._hands[1].position.y
		left_up = left_up or gap > 0.15
		right_up = right_up or gap < -0.15
	check(left_up and right_up, "67: hai tay nhấp nhô luân phiên")
	await get_tree().create_timer(2.2).timeout
	check(is_equal_approx(avatar._hands[0].position.y, Avatar.HAND_REST_Y) and is_equal_approx(avatar._hands[1].position.y, Avatar.HAND_REST_Y), "67: xong thì hai tay về bàn")
	var head_at: Callable = func() -> Vector3:
		return avatar.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin))
	var seated: Vector3 = head_at.call()
	avatar.apply_state("X", 2, false, false)
	await get_tree().create_timer(1.2).timeout
	var down: Vector3 = head_at.call()
	check(down.y < seated.y - 0.3 and down.y > 0.9 and down.z < seated.z - 0.1, "mất hai tay: gục xuống mặt bàn (%s -> %s)" % [seated, down])
	avatar.apply_state("X", 0, true, false)
	await get_tree().process_frame
	await get_tree().process_frame
	var up: Vector3 = head_at.call()
	check(up.distance_to(seated) < 0.05, "ván mới thì ngồi dậy (%.3f)" % up.distance_to(seated))
	avatar.queue_free()


func _test_lobby_fits() -> void:
	TranslationServer.set_locale("vi")
	var lobby: LobbyScreen = LobbyScreen.new()
	add_child(lobby)
	var client: NetClient = NetClient.new()
	client.is_host = true
	client.room_code = "ABCDEF"
	for i: int in 5:
		client.lobby.append({"name": "Player %d" % i, "ready": true, "host": i == 0})
	lobby.bind(client)
	await get_tree().process_frame
	await get_tree().process_frame
	var column: Control = lobby._leave.get_parent() as Control
	check(column.size.y <= 648.0, "phòng chờ 5 người vừa cửa sổ 648px (%.0f)" % column.size.y)
	lobby.queue_free()


## Chỉ Jaw có mìn: máy khác loại người chơi thì nhật ký phải ghi "hết mạng".
func _test_elimination_reason() -> void:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "box"
	var session: LocalSession = LocalSession.create(settings, "You", 3, 7, _registry)
	var human: BotBrain = BotBrain.new(BotBrain.BASIC, 3)
	var reasons: Array[String] = []
	var events: Array[GameEvent] = session.start()
	for step: int in 4000:
		for e: GameEvent in events:
			if e.type == GameEvent.PLAYER_ELIMINATED:
				reasons.append(Ser.get_string(e.data, "reason"))
		if session.is_over():
			break
		events = session.tick(0.8)
		if session.human_must_act():
			events.append_array(session.submit(human.command_for(session.engine, session.human_id)))
		else:
			events.append_array(session.step_bot())
	check(reasons.has("lives") and not reasons.has("mine"), "Box: không ai bị loại vì mìn (%s)" % str(reasons))


## Tay chạm máy (T-1106): ngón tay tới đúng điểm, mất tay này thì dùng tay kia, xong thì về chỗ cũ.
func _test_touch() -> void:
	var target: Node3D = Node3D.new()
	target.position = Vector3(-0.2, 1.15, -0.55)
	add_child(target)
	for show_body: bool in [true, false]:
		var avatar: Avatar = Avatar.new()
		add_child(avatar)
		avatar.build("X", Color.RED, show_body, Wardrobe.sanitize({"body": 1, "hair": 3, "top": 3, "bottom": 2, "shoes": 1}, 0))
		var rig: Skeleton3D = avatar._skeleton
		for lost: int in 2:
			avatar.apply_state("X", lost, true, false)
			await get_tree().process_frame
			await get_tree().process_frame
			var wrist: int = rig.find_bone("hand_" + Avatar.SIDES[lost])
			# Đo ngoài khung xương: thân nhấp nhô theo nhịp thở, bàn tay thì đứng yên trên bàn.
			var before: Vector3 = rig.to_global(rig.get_bone_global_pose(wrist).origin)
			avatar.touch(target, Vector3.ZERO, 0.5, false)
			await get_tree().create_timer(0.45).timeout
			var tip: Vector3 = rig.to_global(rig.get_bone_global_pose(rig.find_bone("index_04_leaf_" + Avatar.SIDES[lost])).origin)
			var arm: Array[Vector3] = []
			for bone: String in ["upperarm_", "lowerarm_", "hand_"]:
				arm.append(rig.get_bone_global_pose(rig.find_bone(bone + Avatar.SIDES[lost])).origin)
			var grown: float = arm[0].distance_to(arm[1]) + arm[1].distance_to(arm[2]) - rig.get_bone_rest(wrist).origin.length() - rig.get_bone_rest(rig.find_bone("lowerarm_" + Avatar.SIDES[lost])).origin.length()
			check(absf(grown) < 0.01, "tay không bị kéo dài (%.3f)" % grown)
			check(tip.distance_to(target.position) < 0.08, "tay %d chạm điểm (thân %s, lệch %.3f)" % [lost, show_body, tip.distance_to(target.position)])
			await get_tree().create_timer(1.0).timeout
			var drift: float = rig.to_global(rig.get_bone_global_pose(wrist).origin).distance_to(before)
			check(avatar._touch_weight == 0.0 and drift < 0.03, "chạm xong tay %d về chỗ cũ (%.3f)" % [lost, drift])
		avatar.queue_free()
	target.queue_free()


## Ghế nào cũng với tới mọi nút, tay quay, vòng dây.
func _test_reach_all() -> void:
	for id: String in ["jaw", "box", "wire", "doll", "simon"]:
		var scene: TableScene = (load("res://game/table.tscn") as PackedScene).instantiate() as TableScene
		scene.machine_id = id
		scene.player_count = 5
		add_child(scene)
		scene.start_game()
		scene._paused = true
		await get_tree().process_frame
		var spots: Array[Node3D] = []
		var offset: Vector3 = Vector3.ZERO
		match id:
			"jaw":
				offset = Vector3(0, 0.1, 0)
				for i: int in [0, scene.jaw_view.cols - 1, scene.jaw_view.button_count() - 1]:
					spots.append(scene.jaw_view.button_node(i))
			"box":
				spots.append(scene.box_view.handle_node())
			"wire":
				spots.append(scene.wire_view.handle_node())
			"doll":
				offset = Vector3(0, 0.08, 0)
				spots.append(scene.doll_view.button_node())
			"simon":
				offset = Vector3(0, 0.06, 0)
				for c: int in 4:
					spots.append(scene.simon_view.pad_node(c))
		var worst: float = 0.0
		for player: int in range(1, 5):
			var avatar: Avatar = scene._avatars[player]
			var rig: Skeleton3D = avatar._skeleton
			scene._machine_user = player
			scene._aim_machine(avatar.rotation.y, false)
			for machine: Node3D in [scene.jaw_view, scene.box_view, scene.wire_view, scene.doll_view, scene.simon_view]:
				machine.position = scene._machine_at
				machine.rotation.y = scene._machine_yaw
			for spot: Node3D in spots:
				avatar.touch(spot, offset, 5.0, false)
				avatar._touch_weight = 1.0
				avatar._touch_point = spot.to_global(offset)
				await get_tree().process_frame
				await get_tree().process_frame
				var side: String = Avatar.SIDES[avatar._touch_hand]
				var tip: Vector3 = rig.to_global(rig.get_bone_global_pose(rig.find_bone("index_04_leaf_" + side)).origin)
				worst = maxf(worst, tip.distance_to(spot.to_global(offset)))
			avatar._touch_hold = 0.0
			avatar._touch_weight = 0.0
		check(worst < 0.1, "%s: ghế nào cũng với tới (hụt %.3f)" % [id, worst])
		scene.queue_free()
		await get_tree().process_frame


func _test_two_hands() -> void:
	var engine: RuleEngine = _engine()
	var p: PlayerState = engine.match_state.player_by_id(1)
	var events: Array[GameEvent] = []
	engine._lose_life(p, 1, "mine", events)
	check(p.alive and p.hands_lost == 1, "mất một tay thì vẫn chơi")
	engine._lose_life(p, 1, "mine", events)
	check(not p.alive and p.hands_lost == 2, "mất cả hai tay là thua")


## Gỡ mìn thì nút đang biết là mìn thành an toàn; Quét không chỉ lại nút đã biết.
func _test_known_buttons() -> void:
	var stale: int = 0
	var repeated: int = 0
	for s: int in 40:
		var jaw: JawMachine = JawMachine.new()
		jaw.reset_round(Rng.new(s), 1, 3, {"rows": 2, "cols": 2, "mines": 2})
		jaw.begin_turn(0)
		var ctx: Dictionary = {"player": 0}
		for i: int in 4:
			jaw.apply_card(&"hint" if i < 2 else &"scan", ctx)
		var known: Dictionary = Ser.get_dict(jaw.private_view(0), "known")
		repeated += 1 if known.size() < 4 else 0
		jaw.apply_card(&"removal", ctx)
		known = Ser.get_dict(jaw.private_view(0), "known")
		for key: String in known:
			if (str(known[key]) == "mine") != jaw.mine_indices().has(key.to_int()):
				stale += 1
	check(repeated == 0, "Quét/Gợi ý luôn cho biết nút mới (%d lần lặp)" % repeated)
	check(stale == 0, "Gỡ mìn: dấu mìn đã biết được cập nhật (%d sai)" % stale)


## Đủ số thẻ rồi bấm thẻ khác, ở bên nào cũng vậy: thẻ mới thay thẻ chọn sớm nhất.
func _test_draft_swap() -> void:
	var draft: DraftScreen = DraftScreen.new()
	draft.registry = _registry
	add_child(draft)
	draft.show_pick([&"scan", &"hint", &"pass", &"reset"] as Array[StringName], 2)
	for i: int in [0, 1, 3]:
		draft.toggle_card(i)
	check(draft.selected_indices() == [1, 3] and draft.confirm_enabled(), "bấm thẻ bên phải thì đổi được (%s)" % str(draft.selected_indices()))
	draft.toggle_card(0)
	check(draft.selected_indices() == [0, 3], "bấm thẻ bên trái thì đổi được (%s)" % str(draft.selected_indices()))
	draft.toggle_card(3)
	check(draft.selected_indices() == [0] and not draft.confirm_enabled(), "bấm lại thì bỏ chọn")
	draft.queue_free()
	await get_tree().process_frame


## Tới lượt mình thì máy phải về chỗ ngay dù người trước còn đặt tay trên nút, kẻo bấm trượt.
func _test_my_turn_aim() -> void:
	var scene: TableScene = (load("res://game/table.tscn") as PackedScene).instantiate() as TableScene
	scene.machine_id = "jaw"
	scene.player_count = 4
	add_child(scene)
	scene.start_game()
	scene._paused = true
	await get_tree().process_frame
	var other: Avatar = scene._avatars[2]
	scene._machine_user = 2
	scene._aim_machine(other.rotation.y, false)
	other.touch(scene.jaw_view.button_node(0), Vector3.ZERO, 0.25, false)
	await get_tree().create_timer(0.6).timeout
	check(absf(wrapf(scene.jaw_view.rotation.y, -PI, PI)) > 1.0 and other.is_touching(), "máy đang quay về đối thủ")
	scene.session.engine.phase = RuleEngine.Phase.TURN
	scene.session.engine.match_state.round_state.active_player = 0
	scene._refresh()
	await get_tree().create_timer(0.3).timeout
	var off: float = absf(wrapf(scene.jaw_view.rotation.y, -PI, PI))
	check(off < 0.02, "0,3 giây sau khi tới lượt mình thì nút đứng yên đúng chỗ (lệch %.3f rad)" % off)
	scene.queue_free()


## Vùng bấm của máy đang ẩn không được chặn chuột của máy đang chơi.
func _test_hidden_machines_do_not_block() -> void:
	for id: String in ["jaw", "box", "doll", "simon"]:
		var scene: TableScene = (load("res://game/table.tscn") as PackedScene).instantiate() as TableScene
		scene.machine_id = id
		add_child(scene)
		scene.start_game()
		# Dừng cảnh để máy đứng yên, quay mặt về ghế của mình.
		scene.set_process(false)
		for view: Node3D in [scene.jaw_view, scene.box_view, scene.doll_view, scene.simon_view]:
			view.rotation.y = 0.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		var total: int = 0
		var hits: int = 0
		var targets: Array[Node3D] = []
		match id:
			"jaw":
				for i: int in scene.jaw_view.button_count():
					targets.append(scene.jaw_view.button_node(i))
			"box":
				targets.append(scene.box_view.handle_node())
			"doll":
				targets.append(scene.doll_view.button_node())
			"simon":
				for c: int in 4:
					targets.append(scene.simon_view.pad_node(c))
		for i: int in targets.size():
			var at: Vector2 = scene.camera.unproject_position(targets[i].global_position + Vector3(0, 0.05, 0))
			var hit: bool = false
			match id:
				"jaw":
					hit = scene.jaw_view.button_index_at(scene.camera, at) == i
				"box":
					hit = scene.box_view.crank_hit_at(scene.camera, at)
				"doll":
					hit = scene.doll_view.button_hit_at(scene.camera, at)
				"simon":
					hit = scene.simon_view.color_hit_at(scene.camera, at) == i
			total += 1
			hits += int(hit)
		check(hits == total and total > 0, "%s: chuột bấm trúng mọi nút (%d/%d)" % [id, hits, total])
		scene.queue_free()
		await get_tree().process_frame


## Thẻ đang khóa vẫn bấm được và nói lý do thay vì im lặng.
func _test_locked_card() -> void:
	TranslationServer.set_locale("vi")
	var scene: TableScene = (load("res://game/table.tscn") as PackedScene).instantiate() as TableScene
	scene.player_count = 3
	add_child(scene)
	scene.set_process(false)
	var engine: RuleEngine = scene.session.engine
	engine.phase = RuleEngine.Phase.TURN
	engine.match_state.round_state.active_player = 1
	engine.match_state.player_by_id(0).cards = [&"reset"]
	scene._refresh()
	var button: Button = scene.hud._hand_box.get_child(0) as Button
	check(not button.disabled and button.modulate.a < 1.0, "thẻ chưa dùng được thì mờ nhưng vẫn bấm được")
	button.pressed.emit()
	check(scene.hud._prompt.text == EventText.t("ERR_NOT_YOUR_TURN"), "bấm thẻ khi chưa tới lượt thì báo lý do")
	check(engine.match_state.player_by_id(0).cards.size() == 1, "thẻ không bị mất")
	scene.queue_free()
	await get_tree().process_frame


## Ngoại hình đi qua mạng: dữ liệu bậy bị sửa về mặc định, dữ liệu đúng tới được mọi người.
func _test_look_network() -> void:
	var sent: Array[Dictionary] = []
	var host: HostSession = HostSession.create(_balance, _registry, 3)
	host.send = func(_peer: int, msg: Dictionary) -> void: sent.append(msg)
	host.add_host("H", {"body": 1, "hair": 2, "top": 3})
	host.handle(2, NetProtocol.make(NetProtocol.JOIN, {"name": "B", "code": host.code, "look": {"body": 99, "hair": -4, "top": "x", "bottom": 2, "evil": 1}}))
	var members: Array = Ser.get_array(sent[sent.size() - 1], "members")
	var first: Dictionary = members[0]
	var second: Dictionary = members[1]
	check(Ser.get_int(Ser.get_dict(first, "look"), "top") == 3, "ngoại hình của host tới phòng chờ")
	var look: Dictionary = Ser.get_dict(second, "look")
	var expected: Dictionary = Wardrobe.default_for(1)
	expected["bottom"] = 2
	check(look == expected, "ngoại hình bậy bị sửa về mặc định (%s)" % str(look))


func _test_wardrobe_screen() -> void:
	TranslationServer.set_locale("vi")
	var screen: WardrobeScreen = WardrobeScreen.new()
	add_child(screen)
	screen.look = Wardrobe.default_for(0)
	screen.choose("body", 1)
	check(Ser.get_int(screen.look, "hair") == Wardrobe.HAIR_LONG, "đổi sang nữ thì tóc dài")
	screen.choose("hair", 0)
	screen.choose("body", 0)
	check(Ser.get_int(screen.look, "hair") == 0, "đã tự chọn tóc thì đổi giới tính không ghi đè")
	for key: String in Wardrobe.OPTIONS:
		var count: int = Wardrobe.OPTIONS[key]
		for i: int in count:
			screen.choose(key, i)
			check(EventText.t("WARD_%s" % key.to_upper()) != "WARD_%s" % key.to_upper(), "có chữ cho %s" % key)
	await get_tree().process_frame
	await get_tree().process_frame
	var bodies: Array[Button] = screen._buttons["body"]
	var shop: Control = bodies[0].get_parent().get_parent() as Control
	check(shop.get_combined_minimum_size().y <= 608.0, "cửa hàng vừa cửa sổ 648px (%.0f)" % shop.get_combined_minimum_size().y)
	screen.queue_free()
