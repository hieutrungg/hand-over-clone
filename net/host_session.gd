class_name HostSession
extends RefCounted
## Phòng và ván chơi phía host. Không biết gì về mạng thật: nhận gói qua `handle`, gửi qua `send`.
## Host là nguồn sự thật: client chỉ gửi lệnh, host kiểm tra rồi gửi lại sự kiện và GameView riêng cho từng người.

const HOST_PEER: int = 1
const MAX_NAME: int = 16

## send(peer: int, msg: Dictionary) -> void
var send: Callable = Callable()
## kick(peer: int) -> void: transport ngắt kết nối người bị từ chối.
var kick: Callable = Callable()

var code: String = ""
var max_players: int = 5
var min_players: int = 2
var settings: Dictionary = {}
var registry: CardRegistry
var engine: RuleEngine = null
## {peer, name, ready, player_id}
var members: Array[Dictionary] = []
var match_seed: int = 0

var _bots: Dictionary = {}
var _slots_taken: int = 0


static func create(p_settings: Dictionary, p_registry: CardRegistry, p_seed: int) -> HostSession:
	var s: HostSession = HostSession.new()
	s.settings = p_settings.duplicate(true)
	s.registry = p_registry
	s.match_seed = p_seed
	var players: Dictionary = Ser.get_dict(p_settings, "players")
	s.max_players = clampi(Ser.get_int(players, "max", 5), 2, 5)
	s.min_players = maxi(Ser.get_int(players, "min", 2), 2)
	s.code = RoomCode.generate(Rng.new(p_seed))
	return s


func in_game() -> bool:
	return engine != null


## Host tự vào phòng của mình (peer 1).
func add_host(player_name: String, look: Dictionary = {}) -> void:
	_add_member(HOST_PEER, player_name, look)
	_welcome(HOST_PEER)
	_broadcast_lobby()


# ---------------------------------------------------------------- gói từ client

func handle(peer: int, msg: Dictionary) -> void:
	match NetProtocol.type_of(msg):
		NetProtocol.JOIN:
			_on_join(peer, msg)
		NetProtocol.READY:
			_on_ready(peer, msg)
		NetProtocol.REMATCH:
			_on_rematch(peer)
		NetProtocol.SET_MACHINE:
			_on_set_machine(peer, msg)
		NetProtocol.SET_DIFFICULTY:
			_on_set_difficulty(peer, msg)
		NetProtocol.SET_OPTION:
			_on_set_option(peer, msg)
		NetProtocol.START:
			_on_start(peer)
		NetProtocol.COMMAND:
			_on_command(peer, msg)
		NetProtocol.LEAVE:
			peer_disconnected(peer)


## Transport báo một peer đã mất kết nối.
func peer_disconnected(peer: int) -> void:
	var member: Dictionary = _member(peer)
	if member.is_empty():
		return
	if engine == null:
		members.erase(member)
		_broadcast_lobby()
		return
	# Đang trong ván: bot của host chơi thay, ván không bị kẹt.
	member["peer"] = -1
	var player_id: int = Ser.get_int(member, "player_id", -1)
	_bots[player_id] = BotBrain.new(BotBrain.BASIC, match_seed + player_id)
	_pump_bots()


func _on_join(peer: int, msg: Dictionary) -> void:
	if not _member(peer).is_empty():
		return
	if engine != null:
		_reject(peer, "in_progress")
		return
	if RoomCode.normalize(Ser.get_string(msg, "code")) != code:
		_reject(peer, "bad_code")
		return
	if members.size() >= max_players:
		_reject(peer, "full")
		return
	_add_member(peer, Ser.get_string(msg, "name"), Ser.get_dict(msg, "look"))
	_welcome(peer)
	_broadcast_lobby()


## Các tùy chọn phòng host được đổi: khóa -> giá trị cho phép.
const OPTIONS: Dictionary = {
	# Mỗi mạng là một bàn tay: mất cả hai tay là thua.
	"lives": [1, 2],
	"turn_seconds": [10, 15, 20, 30, 0],
	"traps_enabled": [true, false],
	"events_enabled": [true, false],
}


func option_values() -> Dictionary:
	var d: Dictionary = {}
	for key: String in OPTIONS.keys():
		var allowed: Array = OPTIONS[key]
		d[key] = settings.get(key, allowed[0])
	return d


func _on_set_option(peer: int, msg: Dictionary) -> void:
	if peer != HOST_PEER or engine != null:
		return
	var key: String = Ser.get_string(msg, "key")
	if not OPTIONS.has(key):
		_error(peer, "bad_option")
		return
	var allowed: Array = OPTIONS[key]
	var value: Variant = msg.get("value")
	var ok: bool = false
	for candidate: Variant in allowed:
		if typeof(candidate) == typeof(value) and candidate == value:
			ok = true
		elif candidate is int and value is float:
			var f: float = value
			var ci: int = candidate
			if is_equal_approx(f, float(ci)):
				value = ci
				ok = true
	if not ok:
		_error(peer, "bad_option")
		return
	settings[key] = value
	_broadcast_lobby()


## Host đổi độ khó ở phòng chờ; chỉ nhận các mức có trong balance.json.
func _on_set_difficulty(peer: int, msg: Dictionary) -> void:
	if peer != HOST_PEER or engine != null:
		return
	var level: String = Ser.get_string(msg, "level")
	if not Ser.get_dict(settings, "difficulty").has(level):
		_error(peer, "bad_difficulty")
		return
	settings["difficulty_level"] = level
	_broadcast_lobby()


## Host đổi máy ở phòng chờ; id lạ bị bỏ qua.
func _on_set_machine(peer: int, msg: Dictionary) -> void:
	if peer != HOST_PEER or engine != null:
		return
	var id: String = Ser.get_string(msg, "machine")
	if id != RuleEngine.ROTATE and RuleEngine.make_machine(id) == null:
		_error(peer, "bad_machine")
		return
	settings["machine"] = id
	_broadcast_lobby()


func _on_ready(peer: int, msg: Dictionary) -> void:
	var member: Dictionary = _member(peer)
	if member.is_empty() or engine != null:
		return
	member["ready"] = Ser.get_bool(msg, "ready")
	_broadcast_lobby()


func _on_start(peer: int) -> void:
	if peer != HOST_PEER or engine != null:
		return
	if members.size() < min_players:
		_error(peer, "not_enough_players")
		return
	for m: Dictionary in members:
		if not Ser.get_bool(m, "ready") and Ser.get_int(m, "peer") != HOST_PEER:
			_error(peer, "not_all_ready")
			return
	var names: Array[String] = []
	for m: Dictionary in members:
		names.append(Ser.get_string(m, "name"))
	engine = RuleEngine.create(settings, names, match_seed, registry)
	for i: int in members.size():
		members[i]["player_id"] = i
	for m: Dictionary in members:
		_send(Ser.get_int(m, "peer"), NetProtocol.make(NetProtocol.STARTED, {"my_id": Ser.get_int(m, "player_id")}))
	_broadcast(engine.start_match())


func _on_command(peer: int, msg: Dictionary) -> void:
	var member: Dictionary = _member(peer)
	if member.is_empty() or engine == null:
		return
	var command: Dictionary = NetProtocol.sanitize_command(Ser.get_dict(msg, "cmd"))
	if command.is_empty():
		_error(peer, "bad_command")
		return
	# Người gửi luôn là chính họ: client không giả danh được người khác.
	command["player"] = Ser.get_int(member, "player_id", -1)
	var events: Array[GameEvent] = engine.apply(command)
	if events.is_empty() and not engine.last_error.is_empty():
		_error(peer, engine.last_error)
		return
	_broadcast(events)


## Đồng hồ lượt: host gọi mỗi khung hình.
func tick(dt: float) -> void:
	if engine == null or engine.phase == RuleEngine.Phase.MATCH_OVER:
		return
	var events: Array[GameEvent] = engine.advance_time(dt)
	if not events.is_empty():
		_broadcast(events)


# ---------------------------------------------------------------- gửi

func _broadcast(events: Array[GameEvent]) -> void:
	_pump_bots_into(events)
	for m: Dictionary in members:
		var peer: int = Ser.get_int(m, "peer", -1)
		if peer < 0:
			continue
		var player_id: int = Ser.get_int(m, "player_id", -1)
		var visible: Array[Dictionary] = []
		for e: GameEvent in events:
			if e.is_public() or e.private_to == player_id:
				visible.append(e.to_dict())
		if not visible.is_empty():
			_send(peer, NetProtocol.make(NetProtocol.EVENTS, {"events": visible}))
		_send(peer, NetProtocol.make(NetProtocol.VIEW, {"view": GameView.from_engine(engine, player_id).to_dict()}))


## Cho bot (của người đã rời) ra lệnh cho tới khi tới lượt một người thật. Sự kiện thêm vào `events`.
func _pump_bots_into(events: Array[GameEvent]) -> void:
	var guard: int = 0
	while engine != null and engine.phase != RuleEngine.Phase.MATCH_OVER and guard < 500:
		guard += 1
		var actor: int = BotBrain.who_must_act(engine)
		var brain: BotBrain = _bot(actor)
		if brain == null:
			return
		var command: Dictionary = brain.command_for(engine, actor)
		if command.is_empty():
			return
		var more: Array[GameEvent] = engine.apply(command)
		if more.is_empty() and not engine.last_error.is_empty():
			return
		events.append_array(more)


func _pump_bots() -> void:
	var events: Array[GameEvent] = []
	_pump_bots_into(events)
	if not events.is_empty():
		_broadcast(events)


func _bot(player_id: int) -> BotBrain:
	var v: Variant = _bots.get(player_id)
	if v is BotBrain:
		var brain: BotBrain = v
		return brain
	return null


func _broadcast_lobby() -> void:
	var list: Array[Dictionary] = []
	for m: Dictionary in members:
		list.append({
			"name": Ser.get_string(m, "name"),
			"ready": Ser.get_bool(m, "ready") or Ser.get_int(m, "peer") == HOST_PEER,
			"host": Ser.get_int(m, "peer") == HOST_PEER,
			"look": Ser.get_dict(m, "look"),
		})
	for m: Dictionary in members:
		_send(Ser.get_int(m, "peer"), NetProtocol.make(NetProtocol.LOBBY, {
			"members": list,
			"max": max_players,
			"code": code,
			"machine": Ser.get_string(settings, "machine", "jaw"),
			"difficulty": Ser.get_string(settings, "difficulty_level", "normal"),
			"options": option_values(),
		}))


func _reject(peer: int, reason: String) -> void:
	_send(peer, NetProtocol.make(NetProtocol.REJECT, {"reason": reason}))
	if kick.is_valid():
		kick.call(peer)


func _error(peer: int, error_code: String) -> void:
	_send(peer, NetProtocol.make(NetProtocol.ERROR, {"code": error_code}))


func _send(peer: int, msg: Dictionary) -> void:
	if peer >= 0 and send.is_valid():
		send.call(peer, msg)


# ---------------------------------------------------------------- thành viên

func _member(peer: int) -> Dictionary:
	for m: Dictionary in members:
		if Ser.get_int(m, "peer", -1) == peer:
			return m
	return {}


func _add_member(peer: int, raw_name: String, raw_look: Dictionary) -> void:
	_slots_taken += 1
	var base: String = raw_name.strip_edges().left(MAX_NAME)
	if base.is_empty():
		base = "Player %d" % _slots_taken
	var chosen: String = base
	var suffix: int = 2
	while _name_taken(chosen):
		chosen = "%s %d" % [base, suffix]
		suffix += 1
	members.append({"peer": peer, "name": chosen, "ready": false, "player_id": -1, "look": Wardrobe.sanitize(raw_look, members.size())})


func _name_taken(name_to_check: String) -> bool:
	for m: Dictionary in members:
		if Ser.get_string(m, "name") == name_to_check:
			return true
	return false


## Báo cho người vừa vào biết tên được gán (có thể khác tên đã gõ nếu trùng) và mã phòng.
func _welcome(peer: int) -> void:
	_send(peer, NetProtocol.make(NetProtocol.WELCOME, {"name": Ser.get_string(_member(peer), "name"), "code": code}))


## Sau khi ván kết thúc, host đưa mọi người về phòng chờ. Người đã rớt mạng bị bỏ, READY được đặt lại.
func _on_rematch(peer: int) -> void:
	if peer != HOST_PEER or engine == null or engine.phase != RuleEngine.Phase.MATCH_OVER:
		return
	engine = null
	_bots.clear()
	match_seed += 1
	var kept: Array[Dictionary] = []
	for m: Dictionary in members:
		if Ser.get_int(m, "peer", -1) >= 0:
			m["ready"] = false
			m["player_id"] = -1
			kept.append(m)
	members = kept
	for m: Dictionary in members:
		_send(Ser.get_int(m, "peer"), NetProtocol.make(NetProtocol.BACK_TO_LOBBY))
	_broadcast_lobby()
