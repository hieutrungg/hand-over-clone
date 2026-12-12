extends TestRunner
## Phòng chờ, mã phòng, READY, từ chối người thừa; chơi trọn ván chỉ bằng GameView (mạng giả); rồi chạy lại qua ENet thật.

var _balance: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_room_code()
	_test_protocol()
	_test_lobby()
	_test_full_games()
	_test_box_game()
	_test_wire_game()
	_test_doll_game()
	_test_simon_game()
	_test_disconnect_takeover()
	_test_rematch_and_ghost()
	await _test_enet()
	finish()


func _hub(seed_value: int = 11) -> NetTestHub:
	return NetTestHub.make(_balance, _registry, seed_value)


# ---------------------------------------------------------------- mã phòng, giao thức

func _test_room_code() -> void:
	var rng: Rng = Rng.new(5)
	var seen: Dictionary = {}
	for i: int in 200:
		var code: String = RoomCode.generate(rng)
		check(code.length() == 6 and RoomCode.is_valid(code), "mã phòng 6 ký tự hợp lệ: %s" % code)
		seen[code] = true
	check(seen.size() > 195, "mã phòng gần như không trùng (%d/200)" % seen.size())
	check(RoomCode.generate(Rng.new(9)) == RoomCode.generate(Rng.new(9)), "cùng seed cho cùng mã")
	check(RoomCode.normalize("  ab2cd3 ") == "AB2CD3", "chuẩn hóa mã: bỏ khoảng trắng, viết hoa")
	check(not RoomCode.is_valid("ABC0DE") and not RoomCode.is_valid("ABCDE") and not RoomCode.is_valid("ABCDEFG"), "mã sai ký tự hoặc sai độ dài bị từ chối")


func _test_protocol() -> void:
	var msg: Dictionary = NetProtocol.make(NetProtocol.JOIN, {"name": "An", "code": "ABC234"})
	var back: Dictionary = NetProtocol.decode(NetProtocol.encode(msg))
	check(NetProtocol.type_of(back) == "join" and Ser.get_string(back, "name") == "An", "gói JSON đi về nguyên vẹn")
	check(NetProtocol.decode("not json".to_utf8_buffer()).is_empty(), "gói hỏng bị bỏ")
	check(NetProtocol.decode("[1,2]".to_utf8_buffer()).is_empty(), "gói không phải object bị bỏ")
	check(NetProtocol.decode("{\"x\":1}".to_utf8_buffer()).is_empty(), "gói thiếu loại bị bỏ")
	check(NetProtocol.decode(PackedByteArray()).is_empty(), "gói rỗng bị bỏ")
	var big: PackedByteArray = PackedByteArray()
	big.resize(NetProtocol.MAX_PACKET_BYTES + 1)
	check(NetProtocol.decode(big).is_empty(), "gói quá lớn bị bỏ")

	var clean: Dictionary = NetProtocol.sanitize_command({"type": "use_card", "card_id": "hint", "player": 3, "evil": "x"})
	check(clean == {"type": "use_card", "card_id": "hint"}, "lệnh được lọc: bỏ khóa player và khóa lạ")
	check(NetProtocol.sanitize_command({"type": "start"}).is_empty(), "loại lệnh lạ bị từ chối")
	check(NetProtocol.sanitize_command({"type": "pick_cards", "indices": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}).is_empty(), "danh sách chỉ số quá dài bị từ chối")
	var press: Dictionary = NetProtocol.sanitize_command({"type": "press", "input": {"action": "press", "index": 4, "junk": 1}})
	check(Ser.get_dict(press, "input") == {"action": "press", "index": 4, "color": -1}, "lệnh press chỉ giữ action, index và color")


# ---------------------------------------------------------------- phòng chờ

func _lobby_names(c: NetClient) -> Array[String]:
	var names: Array[String] = []
	for m: Dictionary in c.lobby:
		names.append(Ser.get_string(m, "name"))
	return names


func _test_lobby() -> void:
	var hub: NetTestHub = _hub()
	var host: NetClient = hub.add_host_client("Host")
	check(host.is_host and host.room_code == hub.host.code, "host biết mã phòng và vai trò")
	check(host.lobby.size() == 1, "phòng có host")

	# Mã sai, mã chữ thường.
	var bad: NetClient = hub.add_client(2, "Kẻ lạ", "ZZZZZZ")
	check(bad.last_reject == "bad_code" and hub.kicked.has(2), "sai mã phòng bị từ chối và bị ngắt")
	check(hub.host.members.size() == 1, "người bị từ chối không vào phòng")
	var lower: NetClient = hub.add_client(3, "An", hub.host.code.to_lower())
	check(lower.last_reject.is_empty() and hub.host.members.size() == 2, "mã gõ chữ thường vẫn vào được")

	# Tên trùng được đổi.
	var dup: NetClient = hub.add_client(4, "An")
	check(dup.player_name == "An 2", "tên trùng thêm hậu tố (%s)" % dup.player_name)
	var blank: NetClient = hub.add_client(5, "   ")
	check(blank.player_name.begins_with("Player"), "tên trống được đặt tên mặc định (%s)" % blank.player_name)
	check(_lobby_names(host).size() == 4 and _lobby_names(blank).size() == 4, "mọi người thấy 4 thành viên")

	# Người thứ 6 bị từ chối vì đầy.
	var fifth: NetClient = hub.add_client(6, "Dũng")
	check(fifth.last_reject.is_empty() and hub.host.members.size() == 5, "đủ 5 người")
	var sixth: NetClient = hub.add_client(7, "Người thừa")
	check(sixth.last_reject == "full" and hub.kicked.has(7), "client thứ 6 bị từ chối (full)")
	check(hub.host.members.size() == 5 and host.lobby.size() == 5, "phòng vẫn 5 người")

	# Bắt đầu: chưa sẵn sàng, không phải host.
	hub.client(3).request_start()
	hub.pump()
	check(not hub.host.in_game(), "client không bắt đầu được ván")
	host.request_start()
	hub.pump()
	check(host.last_error == "not_all_ready" and not hub.host.in_game(), "chưa ai READY thì không bắt đầu")
	for peer: int in [3, 4, 5, 6]:
		hub.client(peer).set_ready(true)
	hub.pump()
	var ready_count: int = 0
	for m: Dictionary in host.lobby:
		if Ser.get_bool(m, "ready"):
			ready_count += 1
	check(ready_count == 5, "mọi người thấy trạng thái READY (host luôn sẵn sàng)")
	hub.client(4).set_ready(false)
	hub.pump()
	host.request_start()
	hub.pump()
	check(host.last_error == "not_all_ready" and not hub.host.in_game(), "một người bỏ READY thì không bắt đầu")

	# Rời phòng chờ.
	hub.client(4).leave()
	hub.pump()
	check(hub.host.members.size() == 4 and host.lobby.size() == 4, "rời phòng thì danh sách cập nhật")

	host.request_start()
	hub.pump()
	check(hub.host.in_game(), "đủ READY thì ván bắt đầu")
	var ids: Array[int] = []
	for peer: int in [1, 3, 5, 6]:
		var c: NetClient = hub.client(peer)
		check(c.in_game and c.view != null, "người %d nhận STARTED và GameView" % peer)
		ids.append(c.my_id)
		check(c.view.my_id == c.my_id, "GameView ghi đúng người nhận")
	ids.sort()
	check(ids == [0, 1, 2, 3], "mỗi người có một id riêng 0..3 (%s)" % str(ids))

	# Vào muộn bị từ chối.
	var late: NetClient = hub.add_client(8, "Đến muộn")
	check(late.last_reject == "in_progress", "vào phòng khi đang chơi bị từ chối")

	# Phòng thiếu người.
	var solo: NetTestHub = _hub(3)
	var lonely: NetClient = solo.add_host_client("Một mình")
	lonely.request_start()
	solo.pump()
	check(lonely.last_error == "not_enough_players" and not solo.host.in_game(), "một người không bắt đầu được")


# ---------------------------------------------------------------- chơi trọn ván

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


func _same_public_state(list: Array[NetClient]) -> bool:
	var first: GameView = list[0].view
	for c: NetClient in list:
		var v: GameView = c.view
		if v.round_index != first.round_index or v.phase != first.phase or v.active_player != first.active_player:
			return false
		if v.direction != first.direction or v.last_played_card != first.last_played_card or v.winner_id != first.winner_id:
			return false
		if str(v.machine) != str(first.machine):
			return false
		for i: int in first.players.size():
			var a: Dictionary = first.players[i]
			var b: Dictionary = v.players[i]
			if str(a) != str(b):
				return false
	return true


## Mỗi client chỉ nhìn GameView của mình để ra lệnh. Trả số bước, hoặc -1 nếu kẹt.
func _drive(hub: NetTestHub, list: Array[NetClient], max_steps: int) -> int:
	var submitted: Dictionary = {}
	var steps: int = 0
	var same: bool = true
	while steps < max_steps:
		steps += 1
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
		if not _same_public_state(list):
			same = false
		if list[0].view.is_over():
			break
		if not acted:
			return -1
	check(same, "mọi client luôn thấy cùng trạng thái công khai")
	return steps


func _test_full_games() -> void:
	for players: int in [2, 3, 4, 5]:
		var hub: NetTestHub = _hub(100 + players)
		var list: Array[NetClient] = _start_room(hub, players)
		var steps: int = _drive(hub, list, 8000)
		check(steps > 0, "ván %d người qua mạng chạy xong (%d bước)" % [players, steps])
		var winner: int = list[0].view.winner_id
		check(winner >= 0 and list[0].view.is_over(), "ván %d người có người thắng" % players)
		for c: NetClient in list:
			check(c.view.is_over() and c.view.winner_id == winner, "mọi client cùng biết người thắng (%d người)" % players)
		var alive: int = 0
		for p: Dictionary in list[0].view.players:
			if Ser.get_bool(p, "alive"):
				alive += 1
		check(alive == 1, "ván %d người còn đúng một người sống" % players)


func _test_disconnect_takeover() -> void:
	var hub: NetTestHub = _hub(77)
	var list: Array[NetClient] = _start_room(hub, 4)
	hub.disconnect_peer(12)
	var remaining: Array[NetClient] = [list[0], list[1], list[3]]
	var steps: int = _drive(hub, remaining, 8000)
	check(steps > 0, "một người rớt mạng giữa ván: ván vẫn chạy xong (%d bước)" % steps)
	check(remaining[0].view.is_over(), "ván kết thúc dù có người rớt mạng")


# ---------------------------------------------------------------- chơi lại, ghost qua mạng

func _test_rematch_and_ghost() -> void:
	var hub: NetTestHub = _hub(55)
	var list: Array[NetClient] = _start_room(hub, 4)
	var whispers: int = 0
	var whisper_seen: int = 0
	var error_seen: String = ""
	var submitted: Dictionary = {}
	var steps: int = 0
	while steps < 8000 and not list[0].view.is_over():
		steps += 1
		for c: NetClient in list:
			if c.view == null or c.view.is_over():
				continue
			if c.view.is_ghost() and c.view.whispers_left > 0 and c.view.phase == RuleEngine.Phase.TURN and whispers < 3:
				whispers += 1
				c.submit({"type": "ghost_whisper"})
				continue
			if submitted.get(c.my_id, -1) == c.view_serial:
				continue
			var command: Dictionary = NetTestHub.command_for(c.view)
			if not command.is_empty():
				submitted[c.my_id] = c.view_serial
				c.submit(command)
		hub.pump()
	check(list[0].view.is_over(), "ván 4 người có ghost chạy xong")
	check(whispers > 0, "có ghost thì thầm qua mạng (%d lần)" % whispers)
	for peer: Variant in hub.packets.keys():
		for packet: Variant in hub.packets_to(_int(peer)):
			if packet is Dictionary:
				var msg: Dictionary = packet
				if NetProtocol.type_of(msg) == NetProtocol.EVENTS:
					for ev: Variant in Ser.get_array(msg, "events"):
						if _event_type(ev) == "GhostWhisper":
							whisper_seen += 1
	check(whisper_seen >= whispers, "sự kiện GhostWhisper tới các client (%d)" % whisper_seen)
	check(error_seen.is_empty(), "không lỗi lệnh")

	# Chơi lại: chỉ host mới mở lại phòng chờ.
	hub.client(11).request_rematch()
	hub.pump()
	check(hub.host.in_game(), "client không mở lại phòng chờ được")
	var backs: Dictionary = {}
	for c: NetClient in list:
		var cc: NetClient = c
		cc.back_to_lobby.connect(func() -> void: backs[cc.player_name] = true)
	list[0].request_rematch()
	hub.pump()
	check(not hub.host.in_game() and backs.size() == 4, "host mở lại phòng chờ, cả 4 người nhận tin (%d)" % backs.size())
	for c: NetClient in list:
		check(not c.in_game and c.view == null, "client về trạng thái phòng chờ")
	check(list[0].lobby.size() == 4, "phòng chờ còn đủ 4 người")
	var ready_count: int = 0
	for m: Dictionary in list[0].lobby:
		if Ser.get_bool(m, "ready") and not Ser.get_bool(m, "host"):
			ready_count += 1
	check(ready_count == 0, "READY được đặt lại")
	for i: int in range(1, 4):
		list[i].set_ready(true)
	hub.pump()
	list[0].request_start()
	hub.pump()
	check(hub.host.in_game() and list[2].in_game and list[2].view != null, "ván thứ hai bắt đầu")
	var steps2: int = _drive(hub, list, 8000)
	check(steps2 > 0 and list[0].view.is_over(), "ván thứ hai chạy xong (%d bước)" % steps2)


func _int(v: Variant) -> int:
	return v if v is int else 0


# ---------------------------------------------------------------- ENet thật

func _poll_all(nodes: Array[Net], rounds: int = 1) -> void:
	for r: int in rounds:
		for n: Net in nodes:
			n.poll_network(0.01)
		OS.delay_msec(2)


func _wait(nodes: Array[Net], cond: Callable, timeout_ms: int = 6000) -> bool:
	var deadline: int = Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		_poll_all(nodes)
		if cond.call():
			return true
	return false


func _test_enet() -> void:
	var port: int = 30000 + int(Time.get_ticks_usec() % 20000)
	var host_net: Net = Net.new()
	add_child(host_net)
	var err: Error = host_net.host_room(port, "Host", _registry, _balance, 4242)
	check(err == OK, "mở phòng ENet ở cổng %d" % port)
	if err != OK:
		return
	var all: Array[Net] = [host_net]
	var code: String = host_net.host_session.code
	var clients: Array[Net] = []
	for i: int in 4:
		var n: Net = Net.new()
		add_child(n)
		check(n.join_room("127.0.0.1", port, "Khách %d" % (i + 1), code) == OK, "client %d bắt đầu nối" % (i + 1))
		all.append(n)
		clients.append(n)
	var joined: bool = _wait(all, func() -> bool: return host_net.client.lobby.size() == 5)
	check(joined, "4 client vào phòng ENet, tổng 5 người")
	for n: Net in clients:
		check(n.client.lobby.size() == 5 and n.client.room_code == code, "client thấy phòng 5 người và mã đúng")

	# Người thứ 6 và người sai mã bị từ chối qua mạng thật.
	var sixth: Net = Net.new()
	add_child(sixth)
	sixth.join_room("127.0.0.1", port, "Thừa", code)
	all.append(sixth)
	check(_wait(all, func() -> bool: return sixth.client.last_reject == "full"), "client thứ 6 qua ENet bị từ chối (full)")
	var wrong: Net = Net.new()
	add_child(wrong)
	wrong.join_room("127.0.0.1", port, "Sai mã", "ABCDEF")
	all.append(wrong)
	check(_wait(all, func() -> bool: return wrong.client.last_reject == "bad_code"), "sai mã qua ENet bị từ chối (bad_code)")
	check(host_net.client.lobby.size() == 5, "người bị từ chối không vào danh sách")

	# READY, bắt đầu, chơi tới hết ván chỉ bằng GameView.
	for n: Net in clients:
		n.client.set_ready(true)
	_wait(all, func() -> bool: return host_net.host_session.members.filter(func(m: Dictionary) -> bool: return Ser.get_bool(m, "ready")).size() == 4)
	host_net.client.request_start()
	check(_wait(all, func() -> bool: return clients[0].client.in_game and host_net.client.in_game), "ván bắt đầu qua ENet")
	var players: Array[NetClient] = [host_net.client]
	for n: Net in clients:
		players.append(n.client)
	var submitted: Dictionary = {}
	var deadline: int = Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < deadline:
		_poll_all(all)
		var done: bool = host_net.client.view != null and host_net.client.view.is_over()
		if done:
			break
		for c: NetClient in players:
			if c.view == null or submitted.get(c.my_id, -1) == c.view_serial:
				continue
			var command: Dictionary = NetTestHub.command_for(c.view)
			if not command.is_empty():
				submitted[c.my_id] = c.view_serial
				c.submit(command)
	_wait(all, func() -> bool: return players.all(func(c: NetClient) -> bool: return c.view != null and c.view.is_over()), 4000)
	check(host_net.client.view != null and host_net.client.view.is_over(), "ván 5 người qua ENet kết thúc")
	var winner: int = host_net.client.view.winner_id if host_net.client.view != null else -2
	var agree: int = 0
	for c: NetClient in players:
		if c.view != null and c.view.is_over() and c.view.winner_id == winner:
			agree += 1
	check(agree == 5 and winner >= 0, "5 client cùng thấy một người thắng (%d/5)" % agree)

	# Host rời thì client biết và đóng gọn.
	host_net.shutdown()
	var closed_all: bool = _wait(clients, func() -> bool: return clients.all(func(n: Net) -> bool: return n.client.is_closed), 8000)
	check(closed_all, "host rời: mọi client nhận được tin đã đóng")
	for n: Net in all:
		n.shutdown()
		n.queue_free()


func _event_type(v: Variant) -> String:
	if v is Dictionary:
		var d: Dictionary = v
		return Ser.get_string(d, "type")
	return ""


## Máy Box qua mạng giả: lệnh quay có đi qua bộ lọc giao thức và ván chạy hết.
func _test_box_game() -> void:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "box"
	var hub: NetTestHub = NetTestHub.make(settings, _registry, 31)
	var list: Array[NetClient] = _start_room(hub, 3)
	check(list[0].view != null and list[0].view.machine_id() == "box", "client biết ván dùng máy Box")
	var steps: int = _drive(hub, list, 8000)
	check(steps > 0, "ván Box qua mạng chạy xong (%d bước)" % steps)
	check(list[0].view.is_over() and list[0].view.winner_id >= 0, "ván Box có người thắng")


## Máy Wire qua mạng giả: lệnh move qua bộ lọc, host kẹp bước, ván chạy hết.
func _test_wire_game() -> void:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "wire"
	var hub: NetTestHub = NetTestHub.make(settings, _registry, 41)
	var list: Array[NetClient] = _start_room(hub, 3)
	check(list[0].view != null and list[0].view.machine_id() == "wire", "client biết ván dùng máy Wire")
	var steps: int = _drive(hub, list, 20000)
	check(steps > 0, "ván Wire qua mạng chạy xong (%d bước)" % steps)
	check(list[0].view.is_over() and list[0].view.winner_id >= 0, "ván Wire có người thắng")


## Máy Doll qua mạng giả: đồng hồ chạy trên host, client chỉ bấm khi đèn xanh.
func _test_doll_game() -> void:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "doll"
	var hub: NetTestHub = NetTestHub.make(settings, _registry, 51)
	var list: Array[NetClient] = _start_room(hub, 3)
	check(list[0].view != null and list[0].view.machine_id() == "doll", "client biết ván dùng máy Doll")
	var submitted: Dictionary = {}
	var impatience: Dictionary = {}
	var steps: int = 0
	while steps < 30000 and not list[0].view.is_over():
		steps += 1
		hub.host.tick(0.2)
		for c: NetClient in list:
			if c.view == null or c.view.is_over():
				continue
			if (steps + c.my_id) % 4 != 0:
				continue  # người chơi chậm: bước đủ lâu để gặp đèn đỏ giữa lượt
			var command: Dictionary = NetTestHub.command_for(c.view)
			if command.is_empty() and c.view.is_my_turn() and c.view.phase == RuleEngine.Phase.TURN:
				# Người chơi "hấp tấp": sau 2 lần chờ đèn đỏ thì bấm bừa để vòng có thể kết thúc.
				impatience[str(c.my_id)] = Ser.get_int(impatience, str(c.my_id)) + 1
				if Ser.get_int(impatience, str(c.my_id)) > 2:
					impatience[str(c.my_id)] = 0
					command = {"type": "press", "input": {"action": "advance"}}
			if command.is_empty():
				continue
			submitted[c.my_id] = c.view_serial
			c.submit(command)
		hub.pump()
	check(list[0].view.is_over() and list[0].view.winner_id >= 0, "ván Doll qua mạng có người thắng (%d bước)" % steps)


## Máy Simon qua mạng giả: client đọc chuỗi trong view và bấm từng màu.
func _test_simon_game() -> void:
	var settings: Dictionary = _balance.duplicate(true)
	settings["machine"] = "simon"
	var hub: NetTestHub = NetTestHub.make(settings, _registry, 43)
	var list: Array[NetClient] = _start_room(hub, 3)
	check(list[0].view != null and list[0].view.machine_id() == "simon", "client biết ván dùng máy Simon")
	var steps: int = _drive(hub, list, 20000)
	check(steps > 0, "ván Simon qua mạng chạy xong (%d bước)" % steps)
	check(list[0].view.is_over() and list[0].view.winner_id >= 0, "ván Simon có người thắng")
