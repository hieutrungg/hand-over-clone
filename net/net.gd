class_name Net
extends Node
## Vận chuyển gói qua ENet. Host: mở cổng, chạy HostSession, người chơi của host nối trực tiếp (không qua mạng).
## Client: nối tới host, gửi JOIN rồi chuyển gói cho NetClient. Gọi `poll_network` mỗi khung hình
## (node này tự gọi trong _process; test gọi tay).
##
## Giao thức tự định nghĩa trên MultiplayerPeer (không dùng RPC): xem net_protocol.gd.

const DEFAULT_PORT: int = 24680
const MAX_CONNECTIONS: int = 8
const KICK_DELAY_MS: int = 1500

signal client_ready

var host_session: HostSession = null
var client: NetClient = null

var _enet: ENetMultiplayerPeer = null
var _mode: String = "none"
var _local_inbox: Array[Dictionary] = []
var _kicks: Array[Dictionary] = []
var _pending_join: Dictionary = {}
var _join_sent: bool = false
var _close_after_reject: bool = false


func is_host() -> bool:
	return _mode == "host"


func is_active() -> bool:
	return _mode != "none"


## Mở phòng. Trả OK hoặc mã lỗi của ENet (ví dụ cổng đã bị dùng).
func host_room(port: int, player_name: String, registry: CardRegistry, settings: Dictionary, match_seed: int, look: Dictionary = {}) -> Error:
	shutdown()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_CONNECTIONS)
	if err != OK:
		return err
	_enet = peer
	_mode = "host"
	_enet.peer_disconnected.connect(_on_peer_disconnected)
	host_session = HostSession.create(settings, registry, match_seed)
	host_session.send = _host_send
	host_session.kick = _host_kick
	client = NetClient.new()
	client.send = func(msg: Dictionary) -> void: host_session.handle(HostSession.HOST_PEER, msg)
	host_session.add_host(player_name, look)
	return OK


## Vào phòng của host ở `address:port` bằng mã phòng. Kết quả báo qua các signal của `client`.
func join_room(address: String, port: int, player_name: String, code: String, look: Dictionary = {}) -> Error:
	shutdown()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err != OK:
		return err
	_enet = peer
	_mode = "client"
	client = NetClient.new()
	client.send = _client_send
	client.player_name = player_name
	client.rejected.connect(func(_reason: String) -> void: _close_after_reject = true)
	_pending_join = {"name": player_name, "code": RoomCode.normalize(code), "look": look}
	_join_sent = false
	return OK


func shutdown() -> void:
	if _enet != null:
		_enet.close()
	_enet = null
	_mode = "none"
	host_session = null
	_local_inbox.clear()
	_kicks.clear()
	_pending_join = {}


func _process(_delta: float) -> void:
	poll_network(_delta)


func poll_network(dt: float) -> void:
	if _enet == null:
		return
	_enet.poll()
	if _mode == "host":
		_poll_host(dt)
	else:
		_poll_client()


# ---------------------------------------------------------------- host

func _poll_host(dt: float) -> void:
	while _enet != null and _enet.get_available_packet_count() > 0:
		var from: int = _enet.get_packet_peer()
		var msg: Dictionary = NetProtocol.decode(_enet.get_packet())
		if not msg.is_empty() and host_session != null:
			host_session.handle(from, msg)
	if host_session != null:
		host_session.tick(dt)
	_flush_local()
	var now: int = Time.get_ticks_msec()
	for kick: Dictionary in _kicks.duplicate():
		if now >= Ser.get_int(kick, "at") and _enet != null:
			_enet.disconnect_peer(Ser.get_int(kick, "peer"))
			_kicks.erase(kick)


func _flush_local() -> void:
	var guard: int = 0
	while not _local_inbox.is_empty() and guard < 10000:
		guard += 1
		var msg: Dictionary = _local_inbox.pop_front()
		if client != null:
			client.receive(msg)


func _host_send(peer: int, msg: Dictionary) -> void:
	if peer == HostSession.HOST_PEER:
		_local_inbox.append(msg)
		return
	if _enet == null:
		return
	_enet.set_target_peer(peer)
	_enet.put_packet(NetProtocol.encode(msg))


func _host_kick(peer: int) -> void:
	if peer == HostSession.HOST_PEER:
		return
	_kicks.append({"peer": peer, "at": Time.get_ticks_msec() + KICK_DELAY_MS})


func _on_peer_disconnected(peer: int) -> void:
	if host_session != null:
		host_session.peer_disconnected(peer)


# ---------------------------------------------------------------- client

func _poll_client() -> void:
	var status: MultiplayerPeer.ConnectionStatus = _enet.get_connection_status()
	if status == MultiplayerPeer.CONNECTION_CONNECTED and not _join_sent and not _pending_join.is_empty():
		_join_sent = true
		client.join(Ser.get_string(_pending_join, "name"), Ser.get_string(_pending_join, "code"), Ser.get_dict(_pending_join, "look"))
		client_ready.emit()
	while _enet != null and _enet.get_available_packet_count() > 0:
		_enet.get_packet_peer()
		var msg: Dictionary = NetProtocol.decode(_enet.get_packet())
		if not msg.is_empty():
			client.receive(msg)
	if _close_after_reject:
		_close_after_reject = false
		shutdown_client_only()
		return
	if status == MultiplayerPeer.CONNECTION_DISCONNECTED and client != null:
		client.connection_lost("disconnected")


func shutdown_client_only() -> void:
	if _enet != null:
		_enet.close()
	_enet = null
	_mode = "none"


func _client_send(msg: Dictionary) -> void:
	if _enet == null or _enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_enet.set_target_peer(HostSession.HOST_PEER)
	_enet.put_packet(NetProtocol.encode(msg))
