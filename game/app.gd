class_name App
extends Node
## Luồng ứng dụng: menu -> (phòng chờ) -> bàn chơi -> quay lại menu hoặc phòng chờ.
##
## Tham số dòng lệnh (sau `--`), để chạy thử nhiều bản không cần người:
##   `--host-auto=<n>` mở phòng, tự bắt đầu khi đủ n người; `--join=<địa chỉ> --code=<mã>` tự vào phòng;
##   `--name=<tên>`, `--port=<cổng>`, `--seed=<n>`. Bản tự chơi in `ROOM_CODE=...` và `MATCH_OVER ...` ra stdout.

var registry: CardRegistry
var balance: Dictionary = {}

var _menu: MainMenu = null
var _lobby: LobbyScreen = null
var _table: TableScene = null
var _net: Net = null
var _client: NetClient = null
var _layer: CanvasLayer = null
var _auto_players: int = 0
var _auto_join: String = ""
var _auto_code: String = ""
var _auto_name: String = "Bot"
var _auto_port: int = Net.DEFAULT_PORT
var _auto_seed: int = -1
var _shot_path: String = ""


func _ready() -> void:
	GameSettings.load_and_apply()
	balance = _load_json("res://data/balance.json")
	registry = CardRegistry.load_file("res://data/cards.json")
	_parse_args()
	_layer = CanvasLayer.new()
	add_child(_layer)
	if _auto_players > 0:
		_host(_auto_name, _auto_port)
	elif not _auto_join.is_empty():
		_join(_auto_name, _auto_join, _auto_port, _auto_code)
	else:
		show_menu()
	if not _shot_path.is_empty():
		await _save_shot()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			TranslationServer.set_locale(arg.trim_prefix("--lang="))
		elif arg.begins_with("--shot="):
			_shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--machine="):
			balance["machine"] = arg.trim_prefix("--machine=")
		elif arg.begins_with("--difficulty="):
			balance["difficulty_level"] = arg.trim_prefix("--difficulty=")
		elif arg.begins_with("--host-auto="):
			_auto_players = clampi(arg.trim_prefix("--host-auto=").to_int(), 2, 5)
		elif arg.begins_with("--join="):
			_auto_join = arg.trim_prefix("--join=")
		elif arg.begins_with("--code="):
			_auto_code = arg.trim_prefix("--code=")
		elif arg.begins_with("--name="):
			_auto_name = arg.trim_prefix("--name=")
		elif arg.begins_with("--port="):
			_auto_port = arg.trim_prefix("--port=").to_int()
		elif arg.begins_with("--seed="):
			_auto_seed = arg.trim_prefix("--seed=").to_int()


## `--shot=<file.png>`: chụp màn hình menu rồi thoát (công cụ kiểm bằng mắt).
func _save_shot() -> void:
	for i: int in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(_shot_path)
	get_tree().quit()


func _is_auto() -> bool:
	return _auto_players > 0 or not _auto_join.is_empty()


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		return d
	return {}


func _clear() -> void:
	for node: Node in [_menu, _lobby, _table]:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_menu = null
	_lobby = null
	_table = null


func show_menu(message: String = "") -> void:
	_clear()
	_drop_net()
	if _is_auto():
		print("AUTO_ABORT %s" % message)
		get_tree().quit(1)
		return
	_menu = MainMenu.new()
	_layer.add_child(_menu)
	_menu.play_bots.connect(_start_bots)
	_menu.set_machine(Ser.get_string(balance, "machine", "jaw"))
	_menu.machine_changed.connect(func(id: String) -> void: balance["machine"] = id)
	_menu.set_difficulty(Ser.get_string(balance, "difficulty_level", "normal"))
	_menu.difficulty_changed.connect(func(level: String) -> void: balance["difficulty_level"] = level)
	_menu.host_requested.connect(_host)
	_menu.join_requested.connect(_join)
	_menu.wardrobe_requested.connect(_open_wardrobe)
	_menu.quit_requested.connect(func() -> void: get_tree().quit())
	_menu.show_status(message)


## Chọn nhân vật đè lên menu, để tên và địa chỉ đang gõ không mất.
func _open_wardrobe() -> void:
	var screen: WardrobeScreen = WardrobeScreen.new()
	_layer.add_child(screen)
	screen.closed.connect(func() -> void:
		screen.queue_free()
		if _menu != null:
			_menu.stage.refresh_look())


func _drop_net() -> void:
	if _net != null:
		_net.shutdown()
		_net.queue_free()
	_net = null
	_client = null


func _start_bots() -> void:
	_clear()
	_table = TableScene.new()
	_table.machine_id = Ser.get_string(balance, "machine", "")
	add_child(_table)
	_table.exit_requested.connect(show_menu)


func _host(player_name: String, port: int) -> void:
	_new_net()
	var room_seed: int = _auto_seed if _auto_seed >= 0 else int(Time.get_ticks_usec() % 1000000)
	var err: Error = _net.host_room(port, player_name, registry, balance, room_seed, GameSettings.look)
	if err != OK:
		show_menu(EventText.t("ERR_CANT_HOST"))
		return
	if _is_auto():
		print("ROOM_CODE=%s" % _net.host_session.code)
	_attach_client()
	_open_lobby()


func _join(player_name: String, address: String, port: int, code: String) -> void:
	_new_net()
	var err: Error = _net.join_room(address, port, player_name, code, GameSettings.look)
	if err != OK:
		show_menu(EventText.t("ERR_CANT_JOIN"))
		return
	_attach_client()
	_open_lobby()


func _new_net() -> void:
	_drop_net()
	_net = Net.new()
	add_child(_net)


func _attach_client() -> void:
	_client = _net.client
	_client.started.connect(_start_remote)
	_client.back_to_lobby.connect(_on_back_to_lobby)
	_client.rejected.connect(func(reason: String) -> void: show_menu(EventText.error_text(reason)))
	_client.closed.connect(_on_client_closed)
	if _is_auto():
		_client.lobby_changed.connect(_auto_lobby_step)


func _open_lobby() -> void:
	_clear()
	_lobby = LobbyScreen.new()
	_layer.add_child(_lobby)
	_lobby.bind(_client)
	_lobby.ready_changed.connect(_client.set_ready)
	_lobby.start_pressed.connect(_client.request_start)
	_lobby.machine_chosen.connect(_client.set_machine)
	_lobby.difficulty_chosen.connect(_client.set_difficulty)
	_lobby.option_chosen.connect(_client.set_option)
	_lobby.leave_pressed.connect(func() -> void:
		if _client != null:
			_client.leave()
		show_menu())


func _auto_lobby_step() -> void:
	if _client == null:
		return
	if _client.is_host:
		var everyone: bool = _client.lobby.size() >= _auto_players
		for m: Dictionary in _client.lobby:
			if not Ser.get_bool(m, "ready"):
				everyone = false
		if everyone:
			_client.request_start()
	else:
		_client.set_ready(true)


func _start_remote() -> void:
	_clear()
	_table = TableScene.new()
	_table.remote_client = _client
	_table.auto_remote = _is_auto()
	add_child(_table)
	_table.exit_requested.connect(show_menu)


func _on_back_to_lobby() -> void:
	if _client != null:
		_open_lobby()


func _on_client_closed(_reason: String) -> void:
	if _table == null and not _is_auto():
		show_menu(EventText.t("MSG_CONNECTION_LOST"))
	elif _is_auto() and (_table == null or not _table.result.visible):
		print("AUTO_ABORT connection lost")
		get_tree().quit(1)
