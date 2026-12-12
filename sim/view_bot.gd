class_name ViewBot
extends RefCounted
## Bot chỉ nhìn GameView của chính mình (như một người chơi qua mạng). Dùng cho máy khách tự chơi và test.


## Lệnh tiếp theo mà người chơi trong `view` làm được, hoặc {} nếu chưa tới lượt.
static func command_for(view: GameView) -> Dictionary:
	if view == null or view.is_over():
		return {}
	if view.infant_target == view.my_id:
		return {"type": "infant_response", "in_time": true}
	if view.phase == RuleEngine.Phase.DRAFT:
		if view.draft_stage == RuleEngine.STAGE_CHOICE:
			return {"type": "choose_keep_replace", "choice": "KEEP"}
		if view.draft_stage == RuleEngine.STAGE_PICK:
			var indices: Array[int] = []
			for i: int in view.draft_need:
				indices.append(i)
			return {"type": "pick_cards", "indices": indices}
		return {}
	if view.is_my_turn() and view.infant_target < 0:
		if view.played_this_turn == 0 and not view.playable.is_empty():
			return {"type": "use_card", "card_id": String(view.playable[0])}
		if view.machine_id() == "box":
			return {"type": "press", "input": {"action": "crank"}}
		if view.machine_id() == "wire":
			return ViewBot.wire_command(view.machine)
		if view.machine_id() == "simon":
			return ViewBot.simon_command(view.machine)
		if view.machine_id() == "doll":
			if Ser.get_string(view.machine, "phase") != DollMachine.GREEN:
				# Bot máy khách hơi hấp tấp (2% mỗi lần gọi) để ván tự chơi có người bị bắt và kết thúc được.
				if randf() < 0.02:
					return {"type": "press", "input": {"action": DollMachine.ACTION_ADVANCE}}
				return {}
			return {"type": "press", "input": {"action": DollMachine.ACTION_ADVANCE}}
		var open: Array[int] = view.open_buttons()
		if not open.is_empty():
			return {"type": "press", "index": open[0]}
	return {}


## Bot Simon: bấm màu kế tiếp của chuỗi; 3% mỗi lệnh bấm nhầm để ván tự chơi có người mất mạng.
static func simon_command(machine: Dictionary) -> Dictionary:
	var seq: Array = Ser.get_array(machine, "sequence")
	var index: int = Ser.get_int(machine, "index")
	if index < 0 or index >= seq.size():
		return {}
	var color: int = Ser.get_int({"c": seq[index]}, "c")
	if randf() < 0.03:
		color = (color + 1) % SimonMachine.COLOR_COUNT
	return {"type": "press", "input": {"action": SimonMachine.ACTION_PRESS, "color": color}}


## Bot nhìn vòng dây: mỗi lệnh đi một bước dọc dây (khớp luật host: bước tối đa `max_step`).
static func wire_command(machine: Dictionary) -> Dictionary:
	var pts: Array = Ser.get_array(machine, "points")
	var progress: float = Ser.get_float(machine, "progress")
	var length: float = Ser.get_float(machine, "length")
	var step: float = Ser.get_float(machine, "max_step", 0.05) * 0.8
	var goal: float = minf(progress + step, minf(Ser.get_float(machine, "target"), length))
	var at: Vector2 = polyline_point(pts, goal)
	return {"type": "press", "input": {"action": "move", "x": at.x, "y": at.y}}


## Điểm trên đường gấp khúc `pts` (mảng [x,y]) ở độ dài cung `s`.
static func polyline_point(pts: Array, s: float) -> Vector2:
	var walked: float = 0.0
	var prev: Vector2 = Vector2.ZERO
	for i: int in pts.size():
		var entry: Variant = pts[i]
		if not (entry is Array):
			continue
		var pair: Array = entry
		var cur: Vector2 = Vector2(Ser.get_float({"v": pair[0]}, "v"), Ser.get_float({"v": pair[1]}, "v"))
		if i > 0:
			var seg: float = cur.distance_to(prev)
			if walked + seg >= s and seg > 0.0:
				return prev.lerp(cur, (s - walked) / seg)
			walked += seg
		prev = cur
	return prev
