class_name LocalSession
extends RefCounted
## Ván chơi một mình: người chơi ngồi ghế 0, các ghế còn lại là bot. Host và client là một.
## Lệnh của người chơi và bot đều đi qua RuleEngine.apply, giống như khi chơi mạng.

var engine: RuleEngine
var human_id: int = 0
var brains: Dictionary = {}


static func create(settings: Dictionary, human_name: String, bot_count: int, seed_value: int, registry: CardRegistry) -> LocalSession:
	var session: LocalSession = LocalSession.new()
	var names: Array[String] = [human_name]
	for i: int in bot_count:
		names.append("Bot %d" % (i + 1))
	session.engine = RuleEngine.create(settings, names, seed_value, registry)
	if session.engine == null:
		return null
	for i: int in bot_count:
		session.brains[i + 1] = BotBrain.new(BotBrain.BASIC, seed_value * 17 + i)
	return session


func start() -> Array[GameEvent]:
	return engine.start_match()


func names() -> Dictionary:
	var result: Dictionary = {}
	for p: PlayerState in engine.match_state.players:
		result[p.id] = p.player_name
	return result


func human_must_act() -> bool:
	return BotBrain.who_must_act(engine) == human_id


func is_over() -> bool:
	return engine.phase == RuleEngine.Phase.MATCH_OVER


## Cho một bot ra một lệnh. Rỗng nếu đang chờ người chơi hoặc đã hết trận.
func step_bot() -> Array[GameEvent]:
	var none: Array[GameEvent] = []
	var actor: int = BotBrain.who_must_act(engine)
	if actor < 0 or actor == human_id:
		return none
	var brain: BotBrain = _brain(actor)
	if brain == null:
		return none
	var command: Dictionary = brain.command_for(engine, actor)
	if command.is_empty():
		return none
	return engine.apply(command)


func submit(command: Dictionary) -> Array[GameEvent]:
	var full: Dictionary = command.duplicate()
	full["player"] = human_id
	return engine.apply(full)


## Giờ lượt chỉ chạy khi tới lượt người chơi (bot ra lệnh tức thì); thời gian chờ cử chỉ/cược luôn chạy.
func tick(dt: float) -> Array[GameEvent]:
	if not human_must_act():
		engine.advance_clock(dt)
		var none: Array[GameEvent] = []
		return none
	return engine.advance_time(dt)


func _brain(player_id: int) -> BotBrain:
	var v: Variant = brains.get(player_id)
	if v is BotBrain:
		var brain: BotBrain = v
		return brain
	return null


func view() -> GameView:
	return GameView.from_engine(engine, human_id)
