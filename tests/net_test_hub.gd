class_name NetTestHub
extends RefCounted
## Mạng giả trong bộ nhớ cho test: nối HostSession với nhiều NetClient. Mọi gói đi qua JSON như mạng thật,
## và được ghi lại theo người nhận để kiểm tra rò rỉ thông tin.

var host: HostSession
var clients: Dictionary = {}
var packets: Dictionary = {}
var kicked: Array[int] = []

var _queue: Array[Dictionary] = []


static func make(settings: Dictionary, registry: CardRegistry, match_seed: int) -> NetTestHub:
	var hub: NetTestHub = NetTestHub.new()
	hub.host = HostSession.create(settings, registry, match_seed)
	hub.host.send = hub._on_host_send
	hub.host.kick = func(peer: int) -> void: hub.kicked.append(peer)
	return hub


func _on_host_send(peer: int, msg: Dictionary) -> void:
	var bytes: PackedByteArray = NetProtocol.encode(msg)
	var decoded: Dictionary = NetProtocol.decode(bytes)
	if not packets.has(peer):
		packets[peer] = []
	var list: Array = packets_to(peer)
	list.append(decoded)
	packets[peer] = list
	_queue.append({"peer": peer, "msg": decoded})


func add_host_client(player_name: String) -> NetClient:
	var c: NetClient = _new_client(HostSession.HOST_PEER, player_name)
	host.add_host(player_name)
	pump()
	return c


## Client với peer id `peer` gửi JOIN (đúng mã nếu `code` rỗng).
func add_client(peer: int, player_name: String, code: String = "") -> NetClient:
	var c: NetClient = _new_client(peer, player_name)
	c.join(player_name, host.code if code.is_empty() else code)
	pump()
	return c


func _new_client(peer: int, player_name: String) -> NetClient:
	var c: NetClient = NetClient.new()
	c.player_name = player_name
	c.send = func(msg: Dictionary) -> void:
		host.handle(peer, NetProtocol.decode(NetProtocol.encode(msg)))
	clients[peer] = c
	return c


func client(peer: int) -> NetClient:
	var v: Variant = clients.get(peer)
	if v is NetClient:
		var c: NetClient = v
		return c
	return null


## Chuyển hết gói đang chờ tới client.
func pump() -> void:
	var guard: int = 0
	while not _queue.is_empty() and guard < 100000:
		guard += 1
		var item: Dictionary = _queue.pop_front()
		var c: NetClient = client(Ser.get_int(item, "peer", -1))
		if c != null:
			c.receive(Ser.get_dict(item, "msg"))


func disconnect_peer(peer: int) -> void:
	host.peer_disconnected(peer)
	clients.erase(peer)
	pump()


func packets_to(peer: int) -> Array:
	var v: Variant = packets.get(peer)
	if v is Array:
		var a: Array = v
		return a
	return []


static func command_for(view: GameView) -> Dictionary:
	return ViewBot.command_for(view)
