extends TestRunner
## Luồng ứng dụng: menu -> mở phòng -> phòng chờ -> rời -> menu; menu -> chơi với bot.


func _ready() -> void:
	var packed: PackedScene = load("res://game/app.tscn")
	var node: Node = packed.instantiate()
	check(node is App, "app.tscn có script App")
	if not node is App:
		finish()
		return
	var app: App = node
	add_child(app)
	await get_tree().process_frame
	check(app._menu != null, "khởi động vào menu")

	check(get_viewport().get_camera_3d() == app._menu.stage._camera, "trang chủ có nền 3D")
	TranslationServer.set_locale("vi")
	app._menu.retranslate()
	# Mọi trang con phải nằm gọn trong cửa sổ 1280x720, không tràn khi có dòng báo lỗi.
	for id: String in ["main", "bots", "friends", "settings"]:
		app._menu.open_page(id)
		app._menu._status.text = "Lỗi"
		await get_tree().process_frame
		await get_tree().process_frame
		var column: Control = app._menu._status.get_parent() as Control
		check(column.get_combined_minimum_size().y <= 700.0, "trang %s vừa màn hình (%.0f)" % [id, column.get_combined_minimum_size().y])
	app._menu._on_machine("simon")
	app._menu._on_level("hard")
	check(Ser.get_string(app.balance, "machine") == "simon" and Ser.get_string(app.balance, "difficulty_level") == "hard", "chọn máy và độ khó ở trang chủ")
	app._menu.show_status("Không vào được phòng")
	check(app._menu._page == "friends" and app._menu._status.text == "Không vào được phòng", "lỗi mạng mở lại trang chơi cùng bạn")

	var port: int = 31000 + int(Time.get_ticks_usec() % 20000)
	app._menu.host_requested.emit("Chủ", port)
	await get_tree().process_frame
	check(app._lobby != null and app._menu == null, "mở phòng thì vào phòng chờ")
	check(app._net != null and app._net.is_host() and app._net.client.lobby.size() == 1, "host có mặt trong phòng chờ")
	check(RoomCode.is_valid(app._net.client.room_code), "phòng chờ hiện mã phòng hợp lệ")
	app._lobby.leave_pressed.emit()
	await get_tree().process_frame
	check(app._menu != null and app._lobby == null and app._net == null, "rời phòng quay về menu")

	app._menu.join_requested.emit("Khách", "127.0.0.1", 1, "ABCDEF")
	await get_tree().process_frame
	check(app._lobby != null, "vào phòng hiện màn chờ kết nối")
	app._lobby.leave_pressed.emit()
	await get_tree().process_frame

	app._menu.play_bots.emit()
	await get_tree().process_frame
	check(app._table != null and app._table.session != null and app._menu == null, "chơi với bot vào bàn chơi")
	check(app._table.machine_id == "simon", "vào đúng máy đã chọn")
	await get_tree().process_frame
	check(get_viewport().get_camera_3d() == app._table.camera, "vào bàn thì dùng camera của bàn")
	app._table.exit_requested.emit()
	await get_tree().process_frame
	check(app._menu != null, "thoát bàn quay về menu")
	app.queue_free()
	finish()
