extends SceneTree
## Mô phỏng hàng loạt bằng bot để cân bằng: số vòng, số lượt, tỉ lệ thắng theo ghế.
## Chạy: godot --headless --path . -s res://tools/balance_sim.gd -- --games=200
## Chỉ đọc luật trong sim/, không đụng cảnh.

func _init() -> void:
	var games: int = 100
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--games="):
			games = arg.trim_prefix("--games=").to_int()
	var balance: Dictionary = _load("res://data/balance.json")
	var registry: CardRegistry = CardRegistry.load_file("res://data/cards.json")
	print("máy | người | ván | vòng TB | lượt TB | thắng ghế 0..n-1 (%)")
	for machine: String in OS.get_environment("BAL_MACHINES").split(",", false) if OS.has_environment("BAL_MACHINES") else ["jaw", "box", "wire", "doll", "simon", "rotate"]:
		for players: int in [2, 3, 4, 5]:
			_run(balance, registry, machine, players, games)
	quit()


func _load(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var d: Dictionary = {}
	if parsed is Dictionary:
		d = parsed
	return d


func _run(balance: Dictionary, registry: CardRegistry, machine: String, players: int, games: int) -> void:
	var wins: Array[int] = []
	for i: int in players:
		wins.append(0)
	var rounds_total: int = 0
	var turns_total: int = 0
	var finished: int = 0
	for g: int in games:
		var settings: Dictionary = balance.duplicate(true)
		settings["machine"] = machine
		var names: Array[String] = []
		for i: int in players:
			names.append("P%d" % i)
		var e: RuleEngine = RuleEngine.create(settings, names, 1000 + g, registry)
		e.start_match()
		var brains: Dictionary = {}
		var steps: int = 0
		var turns: int = 0
		while e.phase != RuleEngine.Phase.MATCH_OVER and steps < 20000:
			steps += 1
			var actor: int = BotBrain.who_must_act(e)
			if actor < 0:
				break
			if not brains.has(actor):
				brains[actor] = BotBrain.new(BotBrain.BASIC, g * 17 + actor)
			var brain: BotBrain = brains[actor]
			var events: Array[GameEvent] = e.apply(brain.command_for(e, actor))
			for ev: GameEvent in events:
				if ev.type == GameEvent.TURN_STARTED:
					turns += 1
		if e.phase == RuleEngine.Phase.MATCH_OVER:
			finished += 1
			rounds_total += e.match_state.round_state.round_index
			turns_total += turns
			var winner: int = e.winner_id
			if winner >= 0 and winner < players:
				wins[winner] += 1
	var shares: PackedStringArray = PackedStringArray()
	for w: int in wins:
		shares.append("%d" % roundi(100.0 * float(w) / float(maxi(finished, 1))))
	print("%-6s | %d | %d/%d | %.1f | %.1f | %s" % [machine, players, finished, games, float(rounds_total) / float(maxi(finished, 1)), float(turns_total) / float(maxi(finished, 1)), " ".join(shares)])
