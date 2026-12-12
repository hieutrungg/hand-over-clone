extends TestRunner
## Âm thanh tạo bằng code và hiệu ứng theo sự kiện (T-601).


func _ready() -> void:
	_test_sounds()
	_test_event_mapping()
	await _test_scene_effects()
	finish()


func _peak(stream: AudioStreamWAV) -> float:
	var peak: float = 0.0
	var i: int = 0
	while i + 1 < stream.data.size():
		peak = maxf(peak, absf(float(stream.data.decode_s16(i))) / 32768.0)
		i += 2
	return peak


func _test_sounds() -> void:
	var sfx: Sfx = Sfx.new()
	for sound: StringName in Sfx.FILE_SOUNDS:
		check(sfx.stream_of(sound) is AudioStreamOggVorbis, "%s lấy từ file CC0" % sound)
	for sound: StringName in Sfx.NAMES:
		check(sfx.has_sound(sound), "có âm thanh %s" % sound)
		var s: AudioStream = sfx.stream_of(sound)
		check(s != null and s.get_length() > 0.03, "%s có độ dài" % sound)
		if s is AudioStreamWAV:
			var wav: AudioStreamWAV = s
			check(wav.data.size() > 200 and _peak(wav) > 0.05 and _peak(wav) <= 1.0, "%s không câm và không vỡ tiếng" % sound)
			check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s phát một lần" % sound)
	sfx.free()


func _make_event(type: StringName, data: Dictionary) -> Array[GameEvent]:
	var list: Array[GameEvent] = [GameEvent.make(type, data)]
	return list


func _test_event_mapping() -> void:
	var sfx: Sfx = Sfx.new()
	sfx.enabled = false
	sfx.play_for_events(_make_event(GameEvent.BUTTON_PRESSED, {"player": 1, "result": "safe"}), 0)
	sfx.play_for_events(_make_event(GameEvent.BUTTON_PRESSED, {"player": 1, "result": "mine"}), 0)
	sfx.play_for_events(_make_event(GameEvent.LIFE_LOST, {"player": 1}), 0)
	sfx.play_for_events(_make_event(GameEvent.TRAP_TRIGGERED, {"player": 1}), 0)
	sfx.play_for_events(_make_event(GameEvent.GHOST_WHISPER, {"player": 1, "target": 0}), 0)
	sfx.play_for_events(_make_event(GameEvent.TURN_STARTED, {"player": 1}), 0)
	sfx.play_for_events(_make_event(GameEvent.TURN_STARTED, {"player": 0}), 0)
	sfx.play_for_events(_make_event(GameEvent.MATCH_ENDED, {"winner": 0}), 0)
	sfx.play_for_events(_make_event(GameEvent.MATCH_ENDED, {"winner": 2}), 0)
	var expected: Array[StringName] = [Sfx.SAFE, Sfx.MINE, Sfx.CHOP, Sfx.TRAP, Sfx.WHISPER, Sfx.TURN, Sfx.WIN, Sfx.LOSE]
	check(sfx.played == expected, "sự kiện → âm thanh đúng (%s)" % str(sfx.played))
	var secret: Array[GameEvent] = [GameEvent.make(GameEvent.SCAN_RESULT, {"index": 1, "state": "mine"}, 0)]
	sfx.play_for_events(secret, 0)
	check(sfx.played.size() == expected.size(), "sự kiện riêng tư không phát tiếng")
	sfx.free()


func _test_scene_effects() -> void:
	TranslationServer.set_locale("en")
	var packed: PackedScene = load("res://game/table.tscn")
	var scene: TableScene = packed.instantiate() as TableScene
	scene.player_count = 4
	add_child(scene)
	scene.seed_value = 5
	scene.start_game()
	check(scene.sfx != null, "cảnh có bộ âm thanh")
	var avatar_count: int = scene._avatars.size()
	check(avatar_count == 4, "có 4 avatar")
	var lost: Array[GameEvent] = [GameEvent.make(GameEvent.LIFE_LOST, {"player": 1, "lives": 2, "hands_left": 1, "reason": "mine"})]
	scene._play_effects(lost)
	check(scene.sfx.played.has(Sfx.CHOP), "mất tay phát tiếng chặt")
	check(scene._shake > 0.3, "mất tay làm rung camera")
	check(scene._flash.color.a > 0.1, "mất tay chớp đỏ màn hình")
	var trap: Array[GameEvent] = [GameEvent.make(GameEvent.TRAP_TRIGGERED, {"player": 1})]
	scene._play_effects(trap)
	await get_tree().create_timer(0.3).timeout
	check(scene._lamp_scale < 0.2, "bẫy làm tối đèn (%.2f)" % scene._lamp_scale)
	await get_tree().create_timer(0.9).timeout
	check(scene._lamp_scale > 0.95, "đèn sáng lại sau bẫy (%.2f)" % scene._lamp_scale)
	scene._animate_atmosphere(5.0)
	check(scene.camera.position.distance_to(TableScene.CAMERA_POS) < 0.001, "camera về chỗ cũ sau khi rung")
	scene.queue_free()
