extends TestRunner
## Thông tin riêng không rời host: vị trí mìn, thẻ của người khác, seed, Scan/Hint/Steal của người khác.
## Mọi gói host gửi được ghi lại và kiểm tra.

const SEED: int = 987654321
const FORBIDDEN_KEYS: Array[String] = ["mines", "mine_indices", "knowledge", "seed", "rng_seed", "rng_state", "pressed", "cards", "settings"]

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_packets_over_whole_games()
	_test_info_cards()
	_test_spoofing()
	finish()


func _start_room(hub: NetTestHub, players: int) -> Array[NetClient]:
	var list: Array[NetClient] = [hub.add_host_client("Host")]
	for i: int in range(1, players):
		var c: NetClient = hub.add_client(10 + i, "P%d" % i)
		c.set_ready(true)
		list.append(c)
	hub.pump()
	list[0].request_start()
	hub.pump()
	return list


## Tìm khóa cấm ở mọi cấp của một gói.
func _forbidden_key_in(value: Variant) -> String:
	if value is Dictionary:
		var d: Dictionary = value
		for key: Variant in d.keys():
			if FORBIDDEN_KEYS.has(str(key)):
				return str(key)
			var inner: String = _forbidden_key_in(d[key])
			if not inner.is_empty():
				return inner
	elif value is Array:
		var a: Array = value
		for item: Variant in a:
			var inner2: String = _forbidden_key_in(item)
			if not inner2.is_empty():
				return inner2
	return ""


func _step(hub: NetTestHub, list: Array[NetClient], submitted: Dictionary) -> bool:
	var acted: bool = false
	for c: NetClient in list:
		if c.view == null or c.view.is_over() or submitted.get(c.my_id, -1) == c.view_serial:
			continue
		var command: Dictionary = NetTestHub.command_for(c.view)
		if command.is_empty():
			continue
		submitted[c.my_id] = c.view_serial
		c.submit(command)
		acted = true
	hub.pump()
	return acted


## Khớp GameView của client với trạng thái thật của host: chỉ khác ở chỗ ẩn thông tin.
func _consistent_with_host(hub: NetTestHub, list: Array[NetClient]) -> bool:
	var engine: RuleEngine = hub.host.engine
	var pressed: Array = Ser.get_array(engine.machine.serialize(), "pressed")
	for c: NetClient in list:
		var v: GameView = c.view
		var me: PlayerState = engine.match_state.player_by_id(c.my_id)
		if v.my_cards != me.cards:
			return false
		var buttons: Array = Ser.get_array(v.machine, "buttons")
		for i: int in buttons.size():
			var state: String = str(buttons[i])
			if state != "up" and not _flag(pressed, i):
				return false
			if state == "up" and _flag(pressed, i):
				return false
		for p: Dictionary in v.players:
			var real: PlayerState = engine.match_state.player_by_id(Ser.get_int(p, "id", -1))
			if Ser.get_int(p, "card_count") != real.cards.size():
				return false
	return true


func _test_packets_over_whole_games() -> void:
	for players: int in [2, 3, 5]:
		var hub: NetTestHub = NetTestHub.make(_balance, _registry, SEED + players)
		var list: Array[NetClient] = _start_room(hub, players)
		var submitted: Dictionary = {}
		var consistent: bool = true
		var steps: int = 0
		while steps < 8000 and not list[0].view.is_over():
			steps += 1
			if not _step(hub, list, submitted):
				break
			if hub.host.engine != null and not _consistent_with_host(hub, list):
				consistent = false
		check(list[0].view.is_over(), "ván %d người chạy xong để kiểm gói tin (%d bước)" % [players, steps])
		check(consistent, "GameView luôn khớp host, chỉ ẩn mìn và thẻ người khác (%d người)" % players)

		var packet_count: int = 0
		var leak: String = ""
		var wrong_recipient: bool = false
		var seed_leak: bool = false
		for c: NetClient in list:
			var peer: int = 1 if c == list[0] else 10 + list.find(c)
			for packet: Variant in hub.packets_to(peer):
				packet_count += 1
				if packet is Dictionary:
					var msg: Dictionary = packet
					var bad: String = _forbidden_key_in(msg)
					if not bad.is_empty():
						leak = bad
					if str(msg).contains(str(SEED + players)):
						seed_leak = true
					if NetProtocol.type_of(msg) == NetProtocol.EVENTS:
						for ev: Variant in Ser.get_array(msg, "events"):
							if ev is Dictionary:
								var e: GameEvent = _to_event(ev)
								if not e.is_public() and e.private_to != c.my_id:
									wrong_recipient = true
					if NetProtocol.type_of(msg) == NetProtocol.VIEW:
						var view: Dictionary = Ser.get_dict(msg, "view")
						if Ser.get_int(view, "my_id", -1) != c.my_id:
							wrong_recipient = true
		check(packet_count > 50, "đã ghi %d gói tin (%d người)" % [packet_count, players])
		check(leak.is_empty(), "không gói nào có khóa cấm (%s) (%d người)" % [leak, players])
		check(not seed_leak, "seed không xuất hiện trong gói nào (%d người)" % players)
		check(not wrong_recipient, "sự kiện riêng và GameView chỉ gửi đúng người (%d người)" % players)


## Scan/Hint/Steal: chỉ người dùng (và nạn nhân của Steal) nhận được kết quả.
func _test_info_cards() -> void:
	var hub: NetTestHub = NetTestHub.make(_balance, _registry, SEED)
	var list: Array[NetClient] = _start_room(hub, 4)
	_to_turn(hub, list)
	var engine: RuleEngine = hub.host.engine
	var active: int = engine.active_player()
	var active_client: NetClient = list[active]
	# Đếm gói đã có trước khi dùng thẻ để chỉ xét gói mới.
	var before: Dictionary = {}
	for peer: Variant in hub.packets.keys():
		before[peer] = hub.packets_to(_as_int(peer)).size()

	engine.match_state.player_by_id(active).cards = [&"hint", &"scan"]
	active_client.submit({"type": "use_card", "card_id": "hint"})
	hub.pump()
	check(hub.host.engine.last_error == "" and not active_client.view.known.is_empty(), "người dùng Hint thấy hiểu biết riêng của mình")
	var mine_known: String = ""
	for key: Variant in active_client.view.known.keys():
		mine_known = str(key)
	var real_mines: Array[int] = []
	var jaw_json: Dictionary = engine.machine.serialize()
	var mine_flags: Array = Ser.get_array(jaw_json, "mines")
	for i: int in mine_flags.size():
		if _flag(mine_flags, i):
			real_mines.append(i)
	check(real_mines.has(mine_known.to_int()), "Hint chỉ đúng một mìn thật")

	var hint_events_to_others: int = 0
	var others_know: bool = false
	for c: NetClient in list:
		if c == active_client:
			continue
		if not c.view.known.is_empty():
			others_know = true
		var peer: int = 1 if c == list[0] else 10 + list.find(c)
		var packets: Array = hub.packets_to(peer)
		for i: int in range(_count(before, peer), packets.size()):
			var msg: Dictionary = Ser.get_dict({"p": packets[i]}, "p")
			if NetProtocol.type_of(msg) == NetProtocol.EVENTS:
				for ev: Variant in Ser.get_array(msg, "events"):
					if ev is Dictionary:
						var e: GameEvent = _to_event(ev)
						if e.type == GameEvent.HINT_RESULT or e.type == GameEvent.SCAN_RESULT:
							hint_events_to_others += 1
	check(not others_know, "người khác không thấy hiểu biết của người dùng Hint")
	check(hint_events_to_others == 0, "người khác không nhận sự kiện HintResult")

	# Steal: người trộm và nạn nhân biết; người thứ ba không.
	var thief_id: int = engine.active_player()
	var thief: NetClient = list[thief_id]
	engine.match_state.player_by_id(thief_id).cards = [&"steal"]
	for p: PlayerState in engine.match_state.players:
		if p.id != thief_id:
			p.cards = [&"hint"]
	var marks: Dictionary = {}
	for peer: Variant in hub.packets.keys():
		marks[peer] = hub.packets_to(_as_int(peer)).size()
	thief.submit({"type": "use_card", "card_id": "steal"})
	hub.pump()
	var got_steal: Array[int] = []
	var got_notice: Array[int] = []
	for c: NetClient in list:
		var peer2: int = 1 if c == list[0] else 10 + list.find(c)
		var packets2: Array = hub.packets_to(peer2)
		for i: int in range(_count(marks, peer2), packets2.size()):
			var msg2: Dictionary = Ser.get_dict({"p": packets2[i]}, "p")
			if NetProtocol.type_of(msg2) == NetProtocol.EVENTS:
				for ev2: Variant in Ser.get_array(msg2, "events"):
					if ev2 is Dictionary:
						var e2: GameEvent = _to_event(ev2)
						if e2.type == GameEvent.STEAL_RESULT:
							got_steal.append(c.my_id)
						elif e2.type == GameEvent.STOLEN_NOTICE:
							got_notice.append(c.my_id)
	check(got_steal == [thief_id], "chỉ người trộm nhận StealResult (%s)" % str(got_steal))
	check(got_notice.size() == 1 and got_notice[0] != thief_id, "chỉ nạn nhân nhận StolenNotice (%s)" % str(got_notice))
	# Số thẻ của người khác chỉ thấy dưới dạng số lượng.
	var viewer: NetClient = list[(thief_id + 2) % 4]
	for p: Dictionary in viewer.view.players:
		check(not p.has("cards") and p.has("card_count"), "GameView chỉ có số thẻ của người khác")
	check(viewer.view.my_cards.size() == engine.match_state.player_by_id(viewer.my_id).cards.size(), "my_cards khớp tay thật của chính mình")


## Client không giả danh, không gửi lệnh bậy được.
func _test_spoofing() -> void:
	var hub: NetTestHub = NetTestHub.make(_balance, _registry, SEED + 7)
	var list: Array[NetClient] = _start_room(hub, 3)
	_to_turn(hub, list)
	var engine: RuleEngine = hub.host.engine
	var active: int = engine.active_player()
	var other: NetClient = list[(active + 1) % 3]
	var before: String = str(engine.match_state.serialize())

	# Giả danh người đang có lượt.
	other.submit({"type": "press", "index": 0, "player": active})
	hub.pump()
	check(other.last_error == "not_your_turn", "giả danh người có lượt bị từ chối (%s)" % other.last_error)
	check(str(engine.match_state.serialize()) == before, "lệnh giả danh không đổi trạng thái")

	# Dùng thẻ của người khác, lệnh lạ, rác.
	other.submit({"type": "use_card", "card_id": "hint", "player": active})
	hub.pump()
	check(other.last_error in ["not_your_turn", "not_in_hand"], "dùng thẻ giả danh bị từ chối (%s)" % other.last_error)
	other.submit({"type": "start_match"})
	hub.pump()
	check(other.last_error == "bad_command", "lệnh lạ bị từ chối")
	other.submit({"type": "press", "index": "abc"})
	hub.pump()
	check(other.last_error == "not_your_turn" or other.last_error == "bad_index", "tham số sai kiểu không làm host lỗi (%s)" % other.last_error)
	check(str(engine.match_state.serialize()) == before, "lệnh rác không đổi trạng thái")

	# Gói không phải JSON hay thiếu loại bị host bỏ qua (qua Net thật, decode trả {} nên không tới được HostSession).
	check(NetProtocol.decode("{\"t\":1}".to_utf8_buffer()).is_empty(), "gói có loại sai kiểu bị bỏ")

	# Người có lượt vẫn chơi được bình thường sau chuỗi lệnh rác.
	var good: NetClient = list[active]
	var cmd: Dictionary = NetTestHub.command_for(good.view)
	good.submit(cmd)
	hub.pump()
	check(good.last_error.is_empty() or good.last_error != "not_your_turn", "người đúng lượt vẫn chơi được")

	# Client không tự bắt đầu hay mở lại ván.
	var started_before: bool = hub.host.in_game()
	other.request_start()
	hub.pump()
	check(started_before and hub.host.engine == engine, "client gửi START không làm ván khởi động lại")


func _flag(list: Array, i: int) -> bool:
	var v: Variant = list[i]
	return v is bool and v


func _as_int(v: Variant) -> int:
	return v if v is int else 0


func _count(d: Dictionary, key: int) -> int:
	return _as_int(d.get(key))


func _to_event(v: Variant) -> GameEvent:
	if v is Dictionary:
		var d: Dictionary = v
		return GameEvent.from_dict(d)
	return GameEvent.new()


## Chơi qua giai đoạn chọn thẻ để tới lượt đầu tiên.
func _to_turn(hub: NetTestHub, list: Array[NetClient]) -> void:
	var submitted: Dictionary = {}
	var guard: int = 0
	while hub.host.engine.phase == RuleEngine.Phase.DRAFT and guard < 200:
		guard += 1
		if not _step(hub, list, submitted):
			break
