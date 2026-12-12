class_name MatchState
extends RefCounted

## settings: bản sao các giá trị từ balance.json cùng lựa chọn phòng (máy, độ khó, mạng, giờ lượt...).
var settings: Dictionary = {}
var players: Array[PlayerState] = []
var rng_seed: int = 0
var round_state: RoundState = RoundState.new()


static func create(p_settings: Dictionary, names: Array[String], p_seed: int) -> MatchState:
	var m: MatchState = MatchState.new()
	m.settings = p_settings.duplicate(true)
	m.rng_seed = p_seed
	var lives: int = Ser.get_int(p_settings, "lives", 3)
	for i: int in names.size():
		var p: PlayerState = PlayerState.new()
		p.id = i
		p.player_name = names[i]
		p.seat = i
		p.lives = lives
		m.players.append(p)
	return m


func player_by_id(player_id: int) -> PlayerState:
	for p: PlayerState in players:
		if p.id == player_id:
			return p
	return null


func alive_players() -> Array[PlayerState]:
	var result: Array[PlayerState] = []
	for p: PlayerState in players:
		if p.alive:
			result.append(p)
	return result


## Id người còn sống kế tiếp sau `from_id` theo `direction` (+1 / -1), đi vòng quanh bàn theo ghế.
## Nếu chỉ còn `from_id` sống thì trả chính nó; không còn ai sống thì trả -1.
func next_alive_id(from_id: int, direction: int) -> int:
	var from_player: PlayerState = player_by_id(from_id)
	if from_player == null or players.is_empty():
		return -1
	var count: int = players.size()
	var step: int = 1 if direction >= 0 else -1
	for offset: int in range(1, count + 1):
		var idx: int = posmod(from_player.seat + step * offset, count)
		for p: PlayerState in players:
			if p.seat == idx and p.alive:
				return p.id
	return -1


func serialize() -> Dictionary:
	var player_dicts: Array[Dictionary] = []
	for p: PlayerState in players:
		player_dicts.append(p.serialize())
	return {
		"settings": settings.duplicate(true),
		"players": player_dicts,
		"rng_seed": str(rng_seed),
		"round": round_state.serialize(),
	}


static func deserialize(d: Dictionary) -> MatchState:
	var m: MatchState = MatchState.new()
	m.settings = Ser.get_dict(d, "settings").duplicate(true)
	m.rng_seed = Ser.get_string(d, "rng_seed", "0").to_int()
	m.round_state = RoundState.deserialize(Ser.get_dict(d, "round"))
	for pd: Variant in Ser.get_array(d, "players"):
		if pd is Dictionary:
			var player_dict: Dictionary = pd
			m.players.append(PlayerState.deserialize(player_dict))
	return m
