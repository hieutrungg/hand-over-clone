extends TestRunner
## Màn kết quả: thống kê cuối trận, đếm ngược về phòng chờ chỉ phát một lần.


func _ready() -> void:
	TranslationServer.set_locale("en")
	await _test_countdown()
	await _test_stats_from_match()
	finish()


func _test_countdown() -> void:
	var screen: ResultScreen = ResultScreen.new()
	add_child(screen)
	var fired: Array[int] = [0]
	screen.countdown_finished.connect(func() -> void: fired[0] += 1)
	screen.show_result("Bot", false, 3, "A: 2 cards used / 1 lives lost")
	check(screen._stats.text.contains("2 cards used"), "hiện dòng thống kê")
	screen.start_countdown(0.2)
	check(screen._countdown.text.contains("1"), "hiện số giây còn lại")
	await get_tree().create_timer(0.6).timeout
	check(fired[0] == 1, "hết giờ phát tín hiệu đúng một lần")
	screen.start_countdown(5.0)
	screen.hide_result()
	await get_tree().create_timer(0.3).timeout
	check(fired[0] == 1 and screen._countdown.text.is_empty(), "ẩn kết quả thì hủy đếm ngược")
	screen.queue_free()


func _test_stats_from_match() -> void:
	var scene: TableScene = (load("res://game/table.tscn") as PackedScene).instantiate() as TableScene
	scene.player_count = 3
	scene.machine_id = "jaw"
	scene.auto_human = BotBrain.new(BotBrain.BASIC, 3)
	add_child(scene)
	scene.seed_value = 11
	scene.start_game()
	var guard: int = 0
	while not scene.session.is_over() and guard < 6000:
		scene.advance(0.5)
		guard += 1
	scene.advance(0.5)
	check(scene._result_shown, "ván bot kết thúc (%d bước)" % guard)
	check(not scene._stats.is_empty(), "đã đếm thống kê")
	check(scene.result._stats.text.contains("lives lost"), "màn kết quả có thống kê")
	check(scene.result._remaining == 0.0, "chơi một mình không đếm ngược")
	scene.start_game()
	check(scene._stats.is_empty(), "ván mới xóa thống kê")
	scene.queue_free()
