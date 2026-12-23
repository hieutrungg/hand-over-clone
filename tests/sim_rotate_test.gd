extends TestRunner
## Chọn máy ở phòng chờ và chế độ xoay vòng (T-801): mỗi vòng một máy, thẻ lọc theo máy, ván chạy hết.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_rotation_in_engine()
	_test_lobby_selection()
	_test_difficulty()
	_test_lobby_difficulty()
	_test_room_options()
	finish()


func _test_rotation_in_engine() -> void:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "rotate"
	var names: Array[String] = ["A", "B", "C", "D"]
	var e: RuleEngine = RuleEngine.create(settings, names, 21, _registry)
	e.start_match()
	var seen: Dictionary = {}
	var order: Array[String] = []
	var steps: int = 0
	var brains: Dictionary = {}
	var last_round: int = 0
	while e.phase != RuleEngine.Phase.MATCH_OVER and steps < 20000:
		steps += 1
		if e.match_state.round_state.round_index != last_round:
			last_round = e.match_state.round_state.round_index
			var id: String = String(e.machine.get_id())
			seen[id] = true
			order.append(id)
			check(String(e.cc.machine.get_id()) == id, "ngữ cảnh thẻ dùng đúng máy vòng %d (%s)" % [last_round, id])
		var actor: int = BotBrain.who_must_act(e)
		if actor < 0:
			break
		if not brains.has(actor):
			brains[actor] = BotBrain.new(BotBrain.BASIC, 7 * actor + 1)
		var brain: BotBrain = brains[actor]
		var events: Array[GameEvent] = e.apply(brain.command_for(e, actor))
		if events.is_empty() and not e.last_error.is_empty():
			check(false, "lệnh sai khi xoay vòng (%s): %s" % [order[order.size() - 1], e.last_error])
			break
	check(e.phase == RuleEngine.Phase.MATCH_OVER, "ván xoay vòng chạy hết (%d bước, %d vòng)" % [steps, last_round])
	check(order.size() >= 4 and order[0] == "jaw" and order[1] == "box" and order[2] == "wire" and order[3] == "doll", "thứ tự máy: jaw, box, wire, doll (%s)" % ",".join(order.slice(0, 5)))
	check(seen.size() >= 4, "đủ 4 máy xuất hiện (%d)" % seen.size())


func _test_lobby_selection() -> void:
	var hub: NetTestHub = NetTestHub.make(_balance.duplicate(true), _registry, 9)
	var host: NetClient = hub.add_host_client("Host")
	var guest: NetClient = hub.add_client(11, "Guest")
	hub.pump()
	check(host.lobby_machine == "jaw" and guest.lobby_machine == "jaw", "mặc định máy jaw")
	host.set_machine("doll")
	hub.pump()
	check(host.lobby_machine == "doll" and guest.lobby_machine == "doll", "host đổi máy, mọi người thấy")
	guest.set_machine("box")
	hub.pump()
	check(host.lobby_machine == "doll", "người không phải host không đổi được máy")
	host.set_machine("nonsense")
	hub.pump()
	check(host.lobby_machine == "doll" and host.last_error == "bad_machine", "id máy lạ bị từ chối")
	host.set_machine("rotate")
	hub.pump()
	check(guest.lobby_machine == "rotate", "chọn xoay vòng")
	guest.set_ready(true)
	hub.pump()
	host.request_start()
	hub.pump()
	check(hub.host.in_game() and String(hub.host.engine.machine.get_id()) == "jaw", "ván bắt đầu bằng máy đầu của xoay vòng")
	host.set_machine("wire")
	hub.pump()
	check(Ser.get_string(hub.host.settings, "machine") == "rotate", "đang trong ván thì không đổi máy")


func _test_difficulty() -> void:
	for level: String in ["relaxed", "normal", "hard", "extreme"]:
		var settings: Dictionary = _balance.duplicate(true)
		settings["machine"] = "box"
		settings["difficulty_level"] = level
		var names: Array[String] = ["A", "B", "C"]
		var e: RuleEngine = RuleEngine.create(settings, names, 3, _registry)
		e.start_match()
		var m: float = Ser.get_float(Ser.get_dict(_balance, "difficulty"), level, 1.0)
		check(is_equal_approx(Ser.get_float(e.machine_config(), "gain"), Ser.get_float(Ser.get_dict(_balance, "box"), "gain") * m), "Box độ khó %s: gain nhân %.1f" % [level, m])
	var wire_settings: Dictionary = _balance.duplicate(true)
	wire_settings["machine"] = "wire"
	wire_settings["difficulty_level"] = "extreme"
	var names2: Array[String] = ["A", "B"]
	var w: RuleEngine = RuleEngine.create(wire_settings, names2, 3, _registry)
	w.start_match()
	check(Ser.get_float(w.machine_config(), "tolerance") < Ser.get_float(Ser.get_dict(_balance, "wire"), "tolerance"), "Wire cực khó: vòng dây hẹp hơn")
	var doll_settings: Dictionary = _balance.duplicate(true)
	doll_settings["machine"] = "doll"
	doll_settings["difficulty_level"] = "relaxed"
	var d: RuleEngine = RuleEngine.create(doll_settings, names2, 3, _registry)
	d.start_match()
	check(Ser.get_float(d.machine_config(), "grace_ms_start") > 400.0, "Doll thoải mái: nhân nhượng dài hơn")


func _test_lobby_difficulty() -> void:
	var hub: NetTestHub = NetTestHub.make(_balance.duplicate(true), _registry, 9)
	var host: NetClient = hub.add_host_client("Host")
	var guest: NetClient = hub.add_client(11, "Guest")
	hub.pump()
	check(host.lobby_difficulty == "normal", "độ khó mặc định normal")
	host.set_difficulty("hard")
	hub.pump()
	check(guest.lobby_difficulty == "hard", "host đổi độ khó, mọi người thấy")
	guest.set_difficulty("relaxed")
	hub.pump()
	check(host.lobby_difficulty == "hard", "người không phải host không đổi được độ khó")
	host.set_difficulty("impossible")
	hub.pump()
	check(host.lobby_difficulty == "hard" and host.last_error == "bad_difficulty", "mức lạ bị từ chối")


func _test_room_options() -> void:
	var hub: NetTestHub = NetTestHub.make(_balance.duplicate(true), _registry, 12)
	var host: NetClient = hub.add_host_client("Host")
	var guest: NetClient = hub.add_client(11, "Guest")
	hub.pump()
	host.set_option("lives", 1)
	host.set_option("turn_seconds", 0)
	host.set_option("traps_enabled", false)
	hub.pump()
	check(Ser.get_int(guest.lobby_options, "lives") == 1 and Ser.get_int(guest.lobby_options, "turn_seconds") == 0, "host đổi mạng và giờ lượt, khách thấy")
	check(not Ser.get_bool(guest.lobby_options, "traps_enabled", true), "host tắt Trap, khách thấy")
	guest.set_option("lives", 2)
	hub.pump()
	check(Ser.get_int(host.lobby_options, "lives") == 1, "khách không đổi được tùy chọn")
	host.set_option("lives", 3)
	hub.pump()
	check(Ser.get_int(host.lobby_options, "lives") == 1 and host.last_error == "bad_option", "giá trị ngoài danh sách bị từ chối")
	var settings: Dictionary = _balance.duplicate(true)
	settings["traps_enabled"] = false
	settings["events_enabled"] = false
	var names: Array[String] = ["A", "B"]
	var e: RuleEngine = RuleEngine.create(settings, names, 5, _registry)
	check(not e.registry.has_card(&"trap") and not e.registry.has_card(&"event"), "tắt Trap/Event: thẻ bị loại khỏi danh mục của ván")
	check(_registry.has_card(&"trap") and _registry.has_card(&"event"), "danh mục gốc không bị sửa")
	var drawn_banned: int = 0
	var rng: Rng = Rng.new(2)
	for i: int in 400:
		var id: StringName = e.registry.draw_card(rng, &"jaw", false)
		if id == &"trap" or id == &"event":
			drawn_banned += 1
	check(drawn_banned == 0, "không rút được Trap/Event khi đã tắt")
