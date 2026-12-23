extends TestRunner
## 1000 ván bot, 2 đến 5 người: không kẹt, không lệnh hợp lệ nào bị từ chối, đúng một người thắng.

const GAMES: int = 1000
const MAX_COMMANDS: int = 6000
const DUEL_GAMES: int = 1000

var _balance: Dictionary = {}
var _registry: CardRegistry
var _bad_reports: int = 0


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_fuzz()
	_test_basic_beats_random()
	finish()


func _report(ok: bool, msg: String) -> void:
	# Chỉ in 15 lỗi đầu để khỏi ngập log nếu hỏng hàng loạt.
	if ok:
		check(true, msg)
		return
	_bad_reports += 1
	if _bad_reports <= 15:
		check(false, msg)
	else:
		check(false, "(lược bớt)")


## Chạy một ván. `kinds[i]` là kiểu bot của người i. Trả thống kê.
func _play_game(kinds: Array[String], seed_value: int, with_timeouts: bool) -> Dictionary:
	var names: Array[String] = []
	var brains: Array[BotBrain] = []
	for i: int in kinds.size():
		names.append("P%d" % i)
		brains.append(BotBrain.new(kinds[i], seed_value * 31 + i))
	var jaw: JawMachine = JawMachine.new()
	var engine: RuleEngine = RuleEngine.create(_balance, names, seed_value, _registry, jaw)
	var chaos: Rng = Rng.new(seed_value + 555)
	var stats: Dictionary = {"ok": false, "rounds": 0, "max_turns": 0, "commands": 0, "winner": -1}
	var buttons: int = 0
	var turns: int = 0
	engine.start_match()
	buttons = jaw.button_count()
	var commands: int = 0
	while engine.phase != RuleEngine.Phase.MATCH_OVER and commands < MAX_COMMANDS:
		commands += 1
		var events: Array[GameEvent] = []
		if with_timeouts and engine.phase == RuleEngine.Phase.TURN and chaos.chance(0.03):
			events = engine.advance_time(1000.0)
		else:
			var actor: int = BotBrain.who_must_act(engine)
			if actor < 0:
				_report(false, "không ai phải hành động nhưng ván chưa hết (seed %d)" % seed_value)
				return stats
			var command: Dictionary = brains[actor].command_for(engine, actor)
			if command.is_empty():
				_report(false, "bot không ra lệnh được (seed %d, phase %d)" % [seed_value, engine.phase])
				return stats
			events = engine.apply(command)
			if events.is_empty() and not engine.last_error.is_empty():
				_report(false, "lệnh hợp lệ bị từ chối: %s %s (seed %d)" % [engine.last_error, str(command), seed_value])
				return stats
		for e: GameEvent in events:
			if e.type == GameEvent.ROUND_STARTED:
				turns = 0
				buttons = jaw.button_count()
			elif e.type == GameEvent.TURN_STARTED:
				turns += 1
				stats["max_turns"] = maxi(Ser.get_int(stats, "max_turns"), turns)
				if turns > 2 * buttons:
					_report(false, "vòng quá %d lượt (seed %d)" % [2 * buttons, seed_value])
					return stats
	stats["commands"] = commands
	stats["rounds"] = engine.match_state.round_state.round_index
	if engine.phase != RuleEngine.Phase.MATCH_OVER:
		_report(false, "ván không kết thúc sau %d lệnh (seed %d)" % [commands, seed_value])
		return stats
	stats["winner"] = engine.winner_id
	stats["ok"] = _check_final_state(engine, seed_value)
	return stats


func _check_final_state(engine: RuleEngine, seed_value: int) -> bool:
	var ok: bool = true
	var alive: Array[PlayerState] = engine.match_state.alive_players()
	if alive.size() != 1 or alive[0].id != engine.winner_id:
		_report(false, "không đúng một người thắng (seed %d)" % seed_value)
		ok = false
	for p: PlayerState in engine.match_state.players:
		var sane: bool = p.lives >= 0 and p.lives <= 2 and p.alive == (p.lives > 0) and p.alive != p.ghost
		if not sane:
			_report(false, "trạng thái người chơi %d sai: lives=%d alive=%s ghost=%s (seed %d)" % [p.id, p.lives, p.alive, p.ghost, seed_value])
			ok = false
		if not p.alive and (not p.cards.is_empty() or not p.effects.is_empty()):
			_report(false, "người đã loại còn thẻ hoặc hiệu ứng (seed %d)" % seed_value)
			ok = false
		if p.cards.size() > 30:
			_report(false, "tay quá nhiều thẻ (%d) (seed %d)" % [p.cards.size(), seed_value])
			ok = false
	return ok


func _test_fuzz() -> void:
	var finished: int = 0
	var rounds_total: int = 0
	var rounds_max: int = 0
	var turns_max: int = 0
	var commands_total: int = 0
	var wins_by_seat: Dictionary = {}
	for g: int in GAMES:
		var players: int = 2 + g % 4
		var kinds: Array[String] = []
		for i: int in players:
			kinds.append(BotBrain.BASIC if (g + i) % 3 != 0 else BotBrain.RANDOM)
		var stats: Dictionary = _play_game(kinds, 10000 + g, g % 5 == 0)
		if not Ser.get_bool(stats, "ok"):
			continue
		finished += 1
		var rounds: int = Ser.get_int(stats, "rounds")
		rounds_total += rounds
		rounds_max = maxi(rounds_max, rounds)
		turns_max = maxi(turns_max, Ser.get_int(stats, "max_turns"))
		commands_total += Ser.get_int(stats, "commands")
		var key: String = str(Ser.get_int(stats, "winner"))
		wins_by_seat[key] = Ser.get_int(wins_by_seat, key) + 1
	check(finished == GAMES, "cả %d ván kết thúc đúng luật (xong %d)" % [GAMES, finished])
	print("fuzz: %d ván, vòng trung bình %.2f, vòng nhiều nhất %d, lượt nhiều nhất mỗi vòng %d, lệnh trung bình %.1f" % [
		finished, float(rounds_total) / maxf(float(finished), 1.0), rounds_max, turns_max,
		float(commands_total) / maxf(float(finished), 1.0)])
	print("fuzz: thắng theo ghế %s" % str(wins_by_seat))


## Sức chơi: bot basic (ghế 0) đấu bot random (ghế 1), đổi ghế xen kẽ để công bằng.
func _test_basic_beats_random() -> void:
	var basic_wins: int = 0
	var played: int = 0
	for g: int in DUEL_GAMES:
		var basic_first: bool = g % 2 == 0
		var kinds: Array[String] = [BotBrain.RANDOM, BotBrain.BASIC]
		if basic_first:
			kinds = [BotBrain.BASIC, BotBrain.RANDOM]
		var stats: Dictionary = _play_game(kinds, 50000 + g, false)
		if not Ser.get_bool(stats, "ok"):
			continue
		played += 1
		var basic_seat: int = 0 if basic_first else 1
		if Ser.get_int(stats, "winner", -1) == basic_seat:
			basic_wins += 1
	print("duel: basic thắng %d / %d" % [basic_wins, played])
	check(played == DUEL_GAMES, "mọi ván 1 đấu 1 kết thúc")
	check(basic_wins * 2 > played, "bot basic thắng bot random hơn một nửa (%d/%d)" % [basic_wins, played])
