extends TestRunner
## Các lỗi tìm thấy khi review (T-1102): giờ chọn thẻ, giờ của Wire, thời gian chờ khi chơi một mình,
## tay mất đúng bên, ma mờ đi, thống kê đủ người, phòng chờ vừa cửa sổ mặc định.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_draft_timeout()
	_test_elimination_reason()
	_test_draft_keep_timeout()
	_test_wire_limit()
	_test_solo_cooldown()
	_test_stats()
	await _test_avatar()
	await _test_lobby_fits()
	finish()


func _engine(overrides: Dictionary = {}) -> RuleEngine:
	var settings: Dictionary = _balance.duplicate(true)
	settings.merge(overrides, true)
	var names: Array[String] = ["A", "B", "C"]
	var engine: RuleEngine = RuleEngine.create(settings, names, 5, _registry)
	engine.start_match()
	return engine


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
	check(text.contains("Bot 1: 0 cards used / 3 lives lost"), "bị Event loại thì tính mất cả 3 mạng")
	scene.draft.set_timer(12.3)
	check(scene.draft._sub.text.contains("13"), "màn chọn thẻ hiện giây còn lại")
	scene.queue_free()


func _test_avatar() -> void:
	var avatar: Avatar = Avatar.new()
	add_child(avatar)
	avatar.build("X", Color.RED, true, 0)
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
	var meshes: Array[Node] = avatar._model.find_children("*", "MeshInstance3D", true, false)
	avatar.apply_state("X", 2, false, false)
	check(not meshes.is_empty() and (meshes[0] as MeshInstance3D).transparency > 0.5, "ma thì mô hình mờ đi")
	avatar.apply_state("X", 0, true, false)
	check((meshes[0] as MeshInstance3D).transparency == 0.0, "ván mới thì hết mờ")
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
