extends TestRunner
## Cử chỉ 1–4 (T-501): ai cũng làm được, chống spam theo thời gian, không ảnh hưởng luật.

var _balance: Dictionary = {}
var _registry: CardRegistry
var _engine: RuleEngine


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_rules()
	_test_net()
	finish()


func _start(seed_value: int) -> void:
	var names: Array[String] = ["A", "B", "C"]
	_engine = RuleEngine.create(_balance, names, seed_value, _registry)
	_engine.start_match()


func _test_rules() -> void:
	_start(3)
	# Được dùng cả trong lúc chọn thẻ.
	var events: Array[GameEvent] = _engine.apply({"type": "gesture", "player": 1, "gesture": 2})
	check(events.size() == 1 and events[0].type == GameEvent.GESTURE and events[0].is_public(), "cử chỉ phát sự kiện công khai")
	check(Ser.get_int(events[0].data, "player") == 1 and Ser.get_int(events[0].data, "gesture") == 2, "sự kiện ghi đúng người và cử chỉ")
	_engine.apply({"type": "gesture", "player": 1, "gesture": 3})
	check(_engine.last_error == "gesture_cooldown", "làm liên tiếp bị từ chối (%s)" % _engine.last_error)
	events = _engine.apply({"type": "gesture", "player": 2, "gesture": 1})
	check(events.size() == 1, "người khác không bị ảnh hưởng thời gian chờ")
	_engine.advance_time(0.5)
	_engine.apply({"type": "gesture", "player": 1, "gesture": 3})
	check(_engine.last_error == "gesture_cooldown", "chưa đủ thời gian chờ")
	_engine.advance_time(0.6)
	events = _engine.apply({"type": "gesture", "player": 1, "gesture": 4})
	check(events.size() == 1, "đủ thời gian chờ thì làm lại được")

	for bad: int in [0, 5, -1, 99]:
		_engine.apply({"type": "gesture", "player": 0, "gesture": bad})
		check(_engine.last_error == "bad_gesture", "cử chỉ %d không hợp lệ" % bad)
	_engine.apply({"type": "gesture", "player": 9, "gesture": 1})
	check(_engine.last_error == "no_such_player", "người không tồn tại bị từ chối")

	# Không đổi trạng thái luật.
	_start(4)
	var before: String = str(_engine.match_state.serialize()) + str(_engine.machine.serialize())
	_engine.apply({"type": "gesture", "player": 0, "gesture": 1})
	var after: String = str(_engine.match_state.serialize()) + str(_engine.machine.serialize())
	check(before == after, "cử chỉ không đổi mìn, thẻ, mạng hay lượt")

	# Ghost vẫn làm được.
	CardEffects.eliminate(_engine.match_state.player_by_id(2), "test")
	events = _engine.apply({"type": "gesture", "player": 2, "gesture": 4})
	check(events.size() == 1, "ghost làm được cử chỉ")


func _test_net() -> void:
	var hub: NetTestHub = NetTestHub.make(_balance, _registry, 12)
	var host: NetClient = hub.add_host_client("Host")
	for i: int in range(1, 3):
		hub.add_client(10 + i, "P%d" % i).set_ready(true)
	hub.pump()
	host.request_start()
	hub.pump()
	var seen: Dictionary = {}
	for peer: int in [1, 11, 12]:
		var c: NetClient = hub.client(peer)
		c.events_received.connect(func(events: Array[GameEvent]) -> void:
			for e: GameEvent in events:
				if e.type == GameEvent.GESTURE:
					seen[str(peer)] = Ser.get_int(e.data, "gesture"))
	hub.client(11).submit({"type": "gesture", "gesture": 3, "player": 0})
	hub.pump()
	check(seen.size() == 3 and Ser.get_int(seen, "1") == 3 and Ser.get_int(seen, "12") == 3, "cử chỉ tới cả 3 người qua mạng")
	var from_id: int = hub.client(11).my_id
	var ok: bool = true
	for p: Variant in hub.packets_to(1):
		if p is Dictionary:
			var msg: Dictionary = p
			if NetProtocol.type_of(msg) == NetProtocol.EVENTS:
				for ev: Variant in Ser.get_array(msg, "events"):
					if ev is Dictionary:
						var d: Dictionary = ev
						if Ser.get_string(d, "type") == "Gesture" and Ser.get_int(Ser.get_dict(d, "data"), "player") != from_id:
							ok = false
	check(ok, "cử chỉ gắn đúng người gửi dù client giả khóa player")
	hub.client(11).submit({"type": "gesture", "gesture": 2})
	hub.pump()
	check(hub.client(11).last_error == "gesture_cooldown", "spam cử chỉ qua mạng bị chặn")
