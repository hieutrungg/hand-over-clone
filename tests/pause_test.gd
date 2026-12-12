extends TestRunner
## Menu tạm dừng: mở/đóng, đứng yên khi tạm dừng, âm lượng, trợ giúp theo máy.


func _ready() -> void:
	TranslationServer.set_locale("en")
	var packed: PackedScene = load("res://game/table.tscn")
	var scene: TableScene = packed.instantiate() as TableScene
	scene.player_count = 3
	scene.machine_id = "jaw"
	add_child(scene)
	scene.seed_value = 4
	scene.start_game()
	check(not scene.pause_menu.visible, "menu tạm dừng ẩn lúc đầu")
	scene._toggle_pause()
	check(scene.pause_menu.visible and scene._paused, "mở menu tạm dừng")
	GameSettings.set_volume(0.5)
	check(absf(GameSettings.volume() - 0.5) < 0.02, "đặt âm lượng 50%")
	GameSettings.set_volume(0.8)
	scene._toggle_pause()
	check(not scene.pause_menu.visible and not scene._paused, "đóng menu")
	for id: String in ["jaw", "box", "wire", "doll", "rotate"]:
		scene.pause_menu.open(id)
		check(scene.pause_menu._help.text.find("HELP_") == -1 and scene.pause_menu._help.text.length() > 40, "trợ giúp %s đã dịch" % id)
		scene.pause_menu.close()
	TranslationServer.set_locale("vi")
	scene.pause_menu.open("wire")
	check(scene.pause_menu._help.text.find("Chạm dây") != -1, "trợ giúp tiếng Việt")
	TranslationServer.set_locale("en")
	scene.queue_free()
	finish()
