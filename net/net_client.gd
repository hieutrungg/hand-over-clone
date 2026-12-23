class_name NetClient
extends RefCounted
## Phía người chơi: gửi lệnh, nhận sự kiện và GameView. Không biết luật, không giữ thông tin ẩn.

signal lobby_changed
signal started
signal back_to_lobby
signal events_received(events: Array[GameEvent])
signal view_changed
signal rejected(reason: String)
signal error_received(code: String)
signal closed(reason: String)

## send(msg: Dictionary) -> void, do transport gán.
var send: Callable = Callable()
var player_name: String = ""
var room_code: String = ""
## Danh sách phòng chờ: [{name, ready, host, look}]
var lobby: Array[Dictionary] = []
var max_players: int = 5
var lobby_machine: String = "jaw"
var lobby_difficulty: String = "normal"
var lobby_options: Dictionary = {}
var is_host: bool = false
var in_game: bool = false
var my_id: int = -1
var view: GameView = null
var last_reject: String = ""
var last_error: String = ""
var is_closed: bool = false

var view_serial: int = 0
var _view_time_ms: int = 0


func join(p_name: String, code: String, look: Dictionary = {}) -> void:
	player_name = p_name
	_send(NetProtocol.make(NetProtocol.JOIN, {"name": p_name, "code": code, "look": look}))


func set_ready(ready: bool) -> void:
	_send(NetProtocol.make(NetProtocol.READY, {"ready": ready}))


func set_machine(machine_id: String) -> void:
	_send(NetProtocol.make(NetProtocol.SET_MACHINE, {"machine": machine_id}))


func set_option(key: String, value: Variant) -> void:
	_send(NetProtocol.make(NetProtocol.SET_OPTION, {"key": key, "value": value}))


func set_difficulty(level: String) -> void:
	_send(NetProtocol.make(NetProtocol.SET_DIFFICULTY, {"level": level}))


func request_start() -> void:
	_send(NetProtocol.make(NetProtocol.START))


func submit(command: Dictionary) -> void:
	_send(NetProtocol.make(NetProtocol.COMMAND, {"cmd": command}))


func request_rematch() -> void:
	_send(NetProtocol.make(NetProtocol.REMATCH))


func leave() -> void:
	_send(NetProtocol.make(NetProtocol.LEAVE))


func _send(msg: Dictionary) -> void:
	if send.is_valid():
		send.call(msg)


## Giây còn lại của lượt tính từ lúc nhận GameView gần nhất.
func timer_left() -> float:
	if view == null:
		return 0.0
	var elapsed: float = float(Time.get_ticks_msec() - _view_time_ms) / 1000.0
	return maxf(view.turn_timer - elapsed, 0.0)


func receive(msg: Dictionary) -> void:
	match NetProtocol.type_of(msg):
		NetProtocol.WELCOME:
			player_name = Ser.get_string(msg, "name", player_name)
			room_code = Ser.get_string(msg, "code", room_code)
		NetProtocol.LOBBY:
			_on_lobby(msg)
		NetProtocol.BACK_TO_LOBBY:
			in_game = false
			view = null
			my_id = -1
			back_to_lobby.emit()
		NetProtocol.STARTED:
			my_id = Ser.get_int(msg, "my_id", -1)
			in_game = true
			started.emit()
		NetProtocol.EVENTS:
			var events: Array[GameEvent] = []
			for v: Variant in Ser.get_array(msg, "events"):
				if v is Dictionary:
					var d: Dictionary = v
					events.append(GameEvent.from_dict(d))
			events_received.emit(events)
		NetProtocol.VIEW:
			view = GameView.from_dict(Ser.get_dict(msg, "view"))
			_view_time_ms = Time.get_ticks_msec()
			view_serial += 1
			view_changed.emit()
		NetProtocol.REJECT:
			last_reject = Ser.get_string(msg, "reason")
			rejected.emit(last_reject)
		NetProtocol.ERROR:
			last_error = Ser.get_string(msg, "code")
			error_received.emit(last_error)
		NetProtocol.CLOSED:
			connection_lost(Ser.get_string(msg, "reason", "closed"))


## Transport báo mất kết nối.
func connection_lost(reason: String) -> void:
	if is_closed:
		return
	is_closed = true
	closed.emit(reason)


func _on_lobby(msg: Dictionary) -> void:
	lobby = []
	for v: Variant in Ser.get_array(msg, "members"):
		if v is Dictionary:
			var m: Dictionary = v
			lobby.append(m.duplicate(true))
	max_players = Ser.get_int(msg, "max", 5)
	lobby_machine = Ser.get_string(msg, "machine", lobby_machine)
	lobby_difficulty = Ser.get_string(msg, "difficulty", lobby_difficulty)
	lobby_options = Ser.get_dict(msg, "options")
	room_code = Ser.get_string(msg, "code", room_code)
	for m: Dictionary in lobby:
		if Ser.get_string(m, "name") == player_name:
			is_host = Ser.get_bool(m, "host")
	lobby_changed.emit()
