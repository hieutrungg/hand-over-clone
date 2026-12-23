extends TestRunner
## Tương tác của RuleEngine: kiểm lệnh, draft, Bound/Pass/Double/Rescue/Trap, loại người, hết giờ, Event,
## cùng một ván chạy ngẫu nhiên (cùng seed phải ra cùng chuỗi sự kiện).

var _balance: Dictionary = {}
var _registry: CardRegistry
var _jaw: JawMachine
var _engine: RuleEngine
var _pressed: Array[int] = []


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_draft_rules()
	_test_command_validation()
	_test_pass_and_bound()
	_test_double_turn()
	_test_rescue_and_trap()
	_test_elimination_and_match_end()
	_test_direction_reset_sabotage()
	_test_event_cards()
	_test_timeouts()
	_test_random_playouts()
	finish()


# ---------------------------------------------------------------- tiện ích

## `players` người; `overrides` ghi đè khóa cấp cao của balance (ví dụ timeout_policy).
func _new_engine(players: int, seed_value: int = 1, overrides: Dictionary = {}) -> void:
	var s: Dictionary = _balance.duplicate(true)
	for key: Variant in overrides.keys():
		s[key] = overrides[key]
	_jaw = JawMachine.new()
	var names: Array[String] = []
	for i: int in players:
		names.append("P%d" % i)
	_engine = RuleEngine.create(s, names, seed_value, _registry, _jaw)
	_engine.forced_first_player = 0
	_pressed = []


## Tạo ván, chọn thẻ cho xong, rồi gán tay theo yêu cầu (người nào không nêu thì tay rỗng).
func _start(players: int, hands: Dictionary = {}, seed_value: int = 1, overrides: Dictionary = {}) -> void:
	_new_engine(players, seed_value, overrides)
	_engine.start_match()
	_finish_draft()
	for p: PlayerState in _engine.match_state.players:
		var hand: Array[StringName] = []
		var v: Variant = hands.get(p.id)
		if v is Array:
			var list: Array = v
			for id: Variant in list:
				var card_name: String = id
				hand.append(StringName(card_name))
		p.cards = hand


func _finish_draft() -> void:
	for p: PlayerState in _engine.match_state.alive_players():
		if _engine.draft_stage(p.id) == RuleEngine.STAGE_CHOICE:
			_engine.apply({"type": "choose_keep_replace", "player": p.id, "choice": "KEEP"})
		if _engine.draft_stage(p.id) == RuleEngine.STAGE_PICK:
			var indices: Array[int] = []
			for i: int in _engine.draft_need(p.id):
				indices.append(i)
			_engine.apply({"type": "pick_cards", "player": p.id, "indices": indices})


func _do(command: Dictionary) -> Array[GameEvent]:
	return _engine.apply(command)


func _play(player: int, card: String) -> Array[GameEvent]:
	return _engine.apply({"type": "use_card", "player": player, "card_id": card})


func _press_at(player: int, index: int) -> Array[GameEvent]:
	_pressed.append(index)
	return _engine.apply({"type": "press", "player": player, "index": index})


func _safe_index() -> int:
	var mines: Array[int] = _jaw.mine_indices()
	for i: int in _jaw.button_count():
		if not mines.has(i) and not _pressed.has(i):
			return i
	return -1


func _press_safe(player: int) -> Array[GameEvent]:
	return _press_at(player, _safe_index())


func _press_mine(player: int) -> Array[GameEvent]:
	return _press_at(player, _jaw.mine_indices()[0])


func _unpressed_count() -> int:
	var n: int = 0
	for i: int in _jaw.button_count():
		if not _pressed.has(i):
			n += 1
	return n


func _find(events: Array[GameEvent], type: StringName) -> GameEvent:
	for e: GameEvent in events:
		if e.type == type:
			return e
	return null


func _player(id: int) -> PlayerState:
	return _engine.match_state.player_by_id(id)


func _status(player: int, id: StringName) -> bool:
	return CardEffects.has_status(_player(player), id)


func _add(player: int, id: StringName, extra: Dictionary = {}) -> void:
	CardEffects.add_status(_player(player), id, "turn_end", extra, false)


func _active() -> int:
	return _engine.active_player()


func _rejected(events: Array[GameEvent], error: String, label: String) -> void:
	check(events.is_empty() and _engine.last_error == error, "%s (lỗi '%s', nhận '%s')" % [label, error, _engine.last_error])


# ---------------------------------------------------------------- draft

func _test_draft_rules() -> void:
	_new_engine(3, 3)
	check(_do({"type": "pick_cards", "player": 0, "indices": [0]}).is_empty() and _engine.last_error == "not_started", "chưa start thì từ chối lệnh")
	_engine.start_match()
	check(_engine.start_match().is_empty() and _engine.last_error == "already_started", "start hai lần bị từ chối")

	# Sai số lượng, trùng, ngoài phạm vi, sai pha.
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 1]}), "bad_pick_count", "chọn thiếu thẻ")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 1, 2, 3]}), "bad_pick_count", "chọn thừa thẻ")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 0, 1]}), "duplicate_index", "chọn trùng chỉ số")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 1, 5]}), "bad_index", "chỉ số ngoài phạm vi")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 1, -1]}), "bad_index", "chỉ số âm")
	_rejected(_do({"type": "choose_keep_replace", "player": 0, "choice": "KEEP"}), "wrong_stage", "tay trống không có bước KEEP/REPLACE")
	_rejected(_play(0, "pass"), "wrong_phase", "chưa vào lượt thì không dùng thẻ")
	_rejected(_press_at(0, 0), "wrong_phase", "chưa vào lượt thì không bấm")
	check(_player(0).cards.is_empty(), "lệnh sai không đổi tay")

	# Chọn đúng; gợi ý 5 thẻ có thể trùng, chọn đúng thẻ theo chỉ số.
	var offered: Array[StringName] = _engine.draft_offered(0)
	check(offered.size() == 5, "gợi ý 5 thẻ")
	var ok: Array[GameEvent] = _do({"type": "pick_cards", "player": 0, "indices": [4, 0, 2]})
	check(_engine.last_error == "" and not ok.is_empty(), "chọn hợp lệ được nhận")
	var expected: Array[StringName] = [offered[4], offered[0], offered[2]]
	check(_player(0).cards == expected, "tay đúng theo chỉ số đã chọn")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 1, 2]}), "wrong_stage", "chọn lần hai bị từ chối")
	check(_engine.phase == RuleEngine.Phase.DRAFT, "còn người chưa chọn thì chưa bắt đầu")
	_do({"type": "pick_cards", "player": 1, "indices": [0, 1, 2]})
	check(_engine.phase == RuleEngine.Phase.DRAFT, "còn một người chưa chọn")
	_do({"type": "pick_cards", "player": 2, "indices": [0, 1, 2]})
	check(_engine.phase == RuleEngine.Phase.TURN and _active() == 0, "đủ người thì vào lượt")

	# Vòng sau: KEEP/REPLACE, và lệnh sai pha.
	_engine.match_state.player_by_id(0).cards = [&"pass"]
	_engine.match_state.player_by_id(1).cards = [&"pass", &"cleanse"]
	_engine.match_state.player_by_id(2).cards = [&"pass", &"cleanse", &"hint"]
	_press_mine(0)
	check(_engine.phase == RuleEngine.Phase.DRAFT and _engine.match_state.round_state.round_index == 2, "mìn thì sang vòng 2")
	check(_engine.draft_stage(0) == RuleEngine.STAGE_CHOICE, "có thẻ thì được hỏi KEEP/REPLACE")
	_rejected(_do({"type": "choose_keep_replace", "player": 0, "choice": "MAYBE"}), "bad_choice", "lựa chọn lạ")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0, 1]}), "wrong_stage", "phải chọn KEEP/REPLACE trước")
	_do({"type": "choose_keep_replace", "player": 0, "choice": "KEEP"})
	check(_engine.draft_need(0) == 2 and _player(0).cards.size() == 1, "KEEP với 1 thẻ thì chọn thêm 2")
	_do({"type": "choose_keep_replace", "player": 1, "choice": "REPLACE"})
	check(_engine.draft_need(1) == 3 and _player(1).cards.is_empty(), "REPLACE bỏ hết rồi chọn 3")
	_do({"type": "choose_keep_replace", "player": 2, "choice": "KEEP"})
	check(_engine.draft_stage(2) == RuleEngine.STAGE_DONE and _player(2).cards.size() == 3, "đã đủ 3 thẻ thì KEEP xong ngay")
	check(_engine.phase == RuleEngine.Phase.DRAFT, "còn người chưa chọn thì chưa vào lượt")


# ---------------------------------------------------------------- kiểm lệnh

func _test_command_validation() -> void:
	_start(3, {0: ["pass", "cleanse", "hint"], 1: ["scan"], 2: ["silence"]})
	_rejected(_press_safe(1), "not_your_turn", "không phải lượt thì không bấm")
	_rejected(_play(1, "scan"), "not_your_turn", "không phải lượt thì không dùng thẻ")
	_rejected(_play(0, "silence"), "not_in_hand", "thẻ không có trong tay")
	_rejected(_play(0, "nonsense"), "unknown_card", "thẻ không tồn tại")
	_rejected(_do({"type": "dance", "player": 0}), "unknown_command", "lệnh lạ")
	_rejected(_do({"type": "press", "player": 9, "index": 0}), "no_such_player", "người không tồn tại")
	_rejected(_do({"type": "press", "player": 0, "index": 99}), "bad_index", "răng ngoài lưới")
	_rejected(_do({"type": "pick_cards", "player": 0, "indices": [0]}), "wrong_phase", "đang lượt thì không chọn thẻ")

	# Giới hạn thẻ mỗi lượt (max_cards_per_turn = 2).
	_play(0, "hint")
	_play(0, "cleanse")
	_rejected(_play(0, "pass"), "card_limit", "quá giới hạn 2 thẻ/lượt")
	check(_player(0).cards == [&"pass"], "thẻ bị từ chối vẫn còn trong tay")

	# Hết pha thẻ khi đã bấm.
	_start(3, {0: ["hint", "pass"]})
	_press_safe(0)
	check(_active() == 1, "bấm xong qua lượt")
	_rejected(_play(0, "pass"), "not_your_turn", "hết lượt thì không dùng thẻ được nữa")

	# Một người đã bấm một nút (Double Turn) thì hết pha thẻ.
	_start(3, {0: ["pass"], 1: ["double_turn"], 2: ["pass"]})
	_press_safe(0)
	_play(1, "double_turn")
	_press_safe(1)
	check(_active() == 2 and _engine.presses_required() == 2, "Chi phải bấm 2 lần")
	_press_safe(2)
	_rejected(_play(2, "pass"), "card_phase_over", "đã bấm thì hết pha thẻ")
	_rejected(_press_at(2, _pressed[_pressed.size() - 1]), "already_pressed", "răng đã bấm")

	# Người chết không ra lệnh được.
	_start(3, {})
	_player(2).alive = false
	_rejected(_press_safe(2), "dead", "người chết không bấm được")
	_rejected(_play(2, "pass"), "dead", "người chết không dùng thẻ")


# ---------------------------------------------------------------- Pass, Bound, Silence

func _test_pass_and_bound() -> void:
	# Pass kết thúc lượt ngay, không cần bấm.
	_start(3, {0: ["pass"]})
	var events: Array[GameEvent] = _play(0, "pass")
	check(_engine.last_error == "" and _active() == 1, "Pass chuyển ngay sang người kế")
	check(_find(events, GameEvent.TURN_ENDED) != null and _find(events, GameEvent.TURN_STARTED) != null, "Pass phát TurnEnded và TurnStarted")
	check(not _status(0, CardEffects.PASS), "dấu Pass hết cùng lượt")
	check(_jaw.mine_indices().size() == 1 and _unpressed_count() == 18, "Pass không bấm răng nào")

	# Bound vô hiệu hóa Pass: thẻ dùng mất nhưng lượt không kết thúc.
	_start(3, {0: ["pass"]})
	_add(0, CardEffects.BOUND)
	_play(0, "pass")
	check(_active() == 0, "Bound: Pass không kết thúc lượt")
	check(not _player(0).cards.has(&"pass"), "Bound: thẻ Pass vẫn bị tiêu hao")
	check(not _status(0, CardEffects.PASS), "Bound: không có dấu Pass")
	_press_safe(0)
	check(_active() == 1 and not _status(0, CardEffects.BOUND), "Bound hết sau lượt, qua người kế")

	# Bound do thẻ gây ra lên người kế.
	_start(3, {0: ["bound"], 1: ["pass"]})
	_play(0, "bound")
	_press_safe(0)
	check(_status(1, CardEffects.BOUND), "Bound ghi lên người kế")
	_play(1, "pass")
	check(_active() == 1, "người bị Bound không bỏ lượt được")

	# Silence: không dùng thẻ, vẫn dùng Cleanse; Cleanse gỡ Silence.
	_start(3, {0: ["cleanse", "pass", "hint"]})
	_add(0, CardEffects.SILENCE)
	_rejected(_play(0, "hint"), "silenced", "Silence chặn thẻ thường")
	_play(0, "cleanse")
	check(_engine.last_error == "" and not _status(0, CardEffects.SILENCE), "Cleanse dùng được khi bị Silence và gỡ Silence")
	_play(0, "pass")
	check(_active() == 1, "sau Cleanse dùng được thẻ khác")


# ---------------------------------------------------------------- Double Turn

func _test_double_turn() -> void:
	# Cờ Double Turn được đọc lúc bắt đầu lượt, nên dựng bằng thẻ từ người ngồi trước.
	_start(3, {2: ["double_turn"]})
	_press_safe(0)
	_press_safe(1)
	_play(2, "double_turn")
	_press_safe(2)
	check(_active() == 0 and _engine.presses_required() == 2, "Double Turn: người kế phải bấm 2")
	var first: Array[GameEvent] = _press_safe(0)
	check(_active() == 0 and _find(first, GameEvent.TURN_ENDED) == null, "bấm lần một vẫn còn lượt")
	var second: Array[GameEvent] = _press_safe(0)
	check(_active() == 1 and _find(second, GameEvent.TURN_ENDED) != null, "bấm lần hai thì hết lượt")
	check(not _status(0, CardEffects.DOUBLE_TURN), "Double Turn hết sau lượt")

	# Mìn ở lần bấm đầu: vòng kết thúc ngay, không phải bấm lần hai.
	_start(3, {2: ["double_turn"]})
	_press_safe(0)
	_press_safe(1)
	_play(2, "double_turn")
	_press_safe(2)
	var events: Array[GameEvent] = _press_mine(0)
	check(_find(events, GameEvent.ROUND_ENDED) != null, "mìn ở lần bấm đầu kết thúc vòng")
	check(_player(0).lives == 1, "mất đúng 1 mạng, không mất thêm")
	check(_engine.match_state.round_state.round_index == 2, "sang vòng mới")


# ---------------------------------------------------------------- Rescue, Trap

func _test_rescue_and_trap() -> void:
	# Rescue: bấm mìn thì không mất mạng, vòng vẫn kết thúc.
	_start(3, {0: ["rescue"]})
	_play(0, "rescue")
	check(_status(0, CardEffects.RESCUE), "Rescue đặt dấu bảo vệ")
	var events: Array[GameEvent] = _press_mine(0)
	check(_find(events, GameEvent.RESCUE_USED) != null, "Rescue bị tiêu hao khi dính mìn")
	check(_player(0).lives == 2 and _find(events, GameEvent.LIFE_LOST) == null, "Rescue: không mất mạng")
	check(_find(events, GameEvent.ROUND_ENDED) != null, "Rescue: vòng vẫn kết thúc")

	# Rescue không tiêu hao khi bấm an toàn: lượt hai lần bấm, lần một an toàn, lần hai dính mìn thì Rescue cứu.
	_start(3, {1: ["rescue"], 0: ["double_turn"]})
	_play(0, "double_turn")
	_press_safe(0)
	check(_active() == 1 and _engine.presses_required() == 2, "người kế bấm 2 lần")
	_play(1, "rescue")
	var first: Array[GameEvent] = _press_safe(1)
	check(_status(1, CardEffects.RESCUE) and _find(first, GameEvent.RESCUE_USED) == null, "Rescue còn sau lần bấm an toàn")
	var second: Array[GameEvent] = _press_mine(1)
	check(_find(second, GameEvent.RESCUE_USED) != null and _player(1).lives == 2, "lần hai dính mìn: Rescue cứu")

	# Rescue chỉ có hiệu lực trong lượt: sang lượt sau là hết.
	_start(3, {0: ["rescue"]})
	_play(0, "rescue")
	_press_safe(0)
	check(not _status(0, CardEffects.RESCUE), "Rescue hết sau lượt")

	# Trap: chắc chắn trúng thì mất 1 mạng, vòng không kết thúc, Trap mất.
	_start(3, {0: ["trap"]})
	_play(0, "trap")
	_press_safe(0)
	for e: Dictionary in _player(1).effects:
		e["lose_hand_chance"] = 1.0
	var trap: Array[GameEvent] = _press_safe(1)
	check(_find(trap, GameEvent.TRAP_TRIGGERED) != null and _player(1).lives == 1, "Trap trúng: mất 1 mạng")
	check(_find(trap, GameEvent.ROUND_ENDED) == null and _active() == 2, "Trap không kết thúc vòng")

	# Thứ tự: Rescue trước, Trap sau, mìn cuối. Dính mìn khi có cả Rescue và Trap: Rescue cứu, Trap không kích.
	_start(3, {0: ["trap"], 1: ["rescue"]})
	_play(0, "trap")
	_press_safe(0)
	for e: Dictionary in _player(1).effects:
		e["lose_hand_chance"] = 1.0
	_play(1, "rescue")
	var combo: Array[GameEvent] = _press_mine(1)
	check(_find(combo, GameEvent.RESCUE_USED) != null, "Rescue được xét trước")
	check(_find(combo, GameEvent.TRAP_TRIGGERED) == null and _player(1).lives == 2, "Trap chỉ xét khi bấm an toàn")

	# Trap trúng khi còn 1 mạng thì bị loại.
	_start(3, {0: ["trap"]})
	_play(0, "trap")
	_press_safe(0)
	_player(1).lives = 1
	for e: Dictionary in _player(1).effects:
		e["lose_hand_chance"] = 1.0
	_press_safe(1)
	check(not _player(1).alive and _player(1).ghost, "Trap giết người còn 1 mạng, thành ghost")
	check(_active() == 2, "người bị loại xong thì qua lượt kế")


# ---------------------------------------------------------------- loại người và hết trận

func _test_elimination_and_match_end() -> void:
	# Mìn giết người còn 1 mạng; còn 2 người thì thêm mìn thứ hai.
	_start(3)
	_player(0).lives = 1
	var events: Array[GameEvent] = _press_mine(0)
	check(not _player(0).alive and _player(0).ghost and _player(0).cards.is_empty(), "hết mạng thì thành ghost, mất thẻ")
	check(_find(events, GameEvent.PLAYER_ELIMINATED) != null and _find(events, GameEvent.ROUND_ENDED) != null, "PlayerEliminated và RoundEnded")
	check(_engine.phase == RuleEngine.Phase.DRAFT and _engine.match_state.alive_players().size() == 2, "còn 2 người, vòng mới")
	_finish_draft()
	check(_jaw.mine_indices().size() == 2, "còn 2 người thì có 2 mìn")
	check(_engine.draft_stage(0) == RuleEngine.STAGE_DONE, "ghost không phải chọn thẻ")

	# Người chết bị bỏ qua khi chọn người kế (theo cả hai chiều).
	check(_active() != 0, "ghost không được đi đầu")
	var order: Array[int] = []
	for i: int in 4:
		order.append(_active())
		_press_safe(_active())
	check(not order.has(0), "ghost không có lượt")

	# Hai người: một người chết thì trận kết thúc, người kia thắng.
	_start(2)
	_player(0).lives = 1
	var final: Array[GameEvent] = _press_mine(0)
	var ended: GameEvent = _find(final, GameEvent.MATCH_ENDED)
	check(ended != null and Ser.get_int(ended.data, "winner", -1) == 1, "còn 1 người thì MatchEnded với người thắng")
	check(_engine.phase == RuleEngine.Phase.MATCH_OVER and _engine.winner_id == 1, "phase MATCH_OVER, winner = người sống")
	_rejected(_press_safe(1), "match_over", "hết trận thì từ chối lệnh")

	# Chỉ cần 2 người: ván bắt đầu với 2 mìn.
	_start(2)
	check(_jaw.mine_indices().size() == 2, "2 người: 2 mìn ngay từ đầu")


# ---------------------------------------------------------------- Reverse, Reset, Sabotage

func _test_direction_reset_sabotage() -> void:
	# Reverse: người kế là người ngồi trước (theo chiều ngược).
	_start(4, {0: ["reverse"]})
	_play(0, "reverse")
	check(_engine.match_state.round_state.direction == RoundState.COUNTER_CLOCKWISE, "Reverse đảo chiều")
	_press_safe(0)
	check(_active() == 3, "sau Reverse, người ngồi trước đi tiếp")
	_press_safe(3)
	check(_active() == 2, "tiếp tục theo chiều mới")
	# Vòng mới đặt lại chiều.
	_press_mine(2)
	check(_engine.match_state.round_state.direction == RoundState.CLOCKWISE, "vòng mới trở lại chiều kim đồng hồ")

	# Reset: người kế do thẻ chọn, dùng một lần.
	for s: int in [1, 2, 3]:
		_start(4, {0: ["reset"]}, s)
		_play(0, "reset")
		var forced: int = _engine.match_state.round_state.forced_next
		check(forced >= 0, "Reset chọn một người")
		_press_safe(0)
		check(_active() == forced, "người kế đúng như Reset chọn (seed %d)" % s)
		check(_engine.match_state.round_state.forced_next == -1, "forced_next dùng xong thì xóa")
		_press_safe(forced)

	# Reset chọn người đã chết thì bỏ qua, theo thứ tự thường.
	_start(4, {0: ["reset"]})
	_play(0, "reset")
	_engine.match_state.round_state.forced_next = 2
	_player(2).alive = false
	_press_safe(0)
	check(_active() == 1, "forced_next là người chết thì đi theo thứ tự thường")

	# Sabotage: thêm mìn sau lượt người chơi thẻ, không phải ngay.
	_start(3, {0: ["sabotage"]})
	_play(0, "sabotage")
	check(_jaw.mine_indices().size() == 1, "Sabotage chưa có mìn trong lượt")
	_press_safe(0)
	check(_jaw.mine_indices().size() == 2, "Sabotage thêm mìn sau lượt")

	# Mìn Sabotage hết khi hết vòng; Sabotage chưa kịp chạy vì vòng kết thúc thì bỏ.
	_start(3, {0: ["sabotage"]})
	_play(0, "sabotage")
	_press_mine(0)
	check(_engine.match_state.round_state.round_index == 2, "dính mìn thì sang vòng 2")
	_finish_draft()
	check(_jaw.mine_indices().size() == 1, "vòng mới chỉ có 1 mìn (Sabotage không sang vòng sau)")


# ---------------------------------------------------------------- Event

func _test_event_cards() -> void:
	# Gunman: loại đúng một người sống; nếu là người đang có lượt thì lượt qua người kế.
	for s: int in [1, 2, 3, 4, 5, 6]:
		_start(3, {0: ["event"]}, s)
		_engine.cc.force_event_kind = &"gunman"
		var events: Array[GameEvent] = _play(0, "event")
		var result: GameEvent = _find(events, GameEvent.EVENT_CARD_RESULT)
		check(result != null, "Event phát EventCardResult (seed %d)" % s)
		check(_engine.match_state.alive_players().size() == 2, "Gunman loại đúng một người (seed %d)" % s)
		if not _player(0).alive:
			check(_active() != 0 and _player(_active()).alive, "người đang có lượt bị bắn thì qua người kế (seed %d)" % s)
		else:
			check(_active() == 0, "người khác bị bắn thì lượt không đổi (seed %d)" % s)

	# Hai người: gunman loại một người thì trận kết thúc ngay.
	_start(2, {0: ["event"]})
	_engine.cc.force_event_kind = &"gunman"
	var duel: Array[GameEvent] = _play(0, "event")
	check(_find(duel, GameEvent.MATCH_ENDED) != null and _engine.phase == RuleEngine.Phase.MATCH_OVER, "Gunman ở ván 2 người kết thúc trận")
	check(_engine.winner_id >= 0 and _player(_engine.winner_id).alive, "người thắng là người còn sống")

	# Spiders: vô hại.
	_start(3, {0: ["event"]})
	_engine.cc.force_event_kind = &"spiders"
	_play(0, "event")
	check(_engine.match_state.alive_players().size() == 3 and _active() == 0, "Spiders vô hại")

	# Infant: người bị tấn công trả lời F kịp thì sống; trong lúc chờ mọi lệnh khác bị chặn.
	_start(3, {0: ["event", "pass"]})
	_engine.cc.force_event_kind = &"infant"
	_play(0, "event")
	var target: int = _engine.infant_target()
	check(target >= 0, "Infant chọn một người")
	_rejected(_press_safe(0), "infant_pending", "đang chờ phản ứng thì không bấm")
	_rejected(_play(0, "pass"), "infant_pending", "đang chờ phản ứng thì không dùng thẻ")
	_rejected(_do({"type": "infant_response", "player": (target + 1) % 3, "in_time": true}), "no_infant", "người không bị tấn công không trả lời được")
	_do({"type": "infant_response", "player": target, "in_time": true})
	check(_player(target).alive and _engine.infant_target() == -1, "bấm F kịp thì sống")
	_press_safe(0)
	check(_active() == 1, "xong Infant thì chơi tiếp")

	# Infant: không bấm kịp thì bị loại.
	_start(3, {0: ["event"]})
	_engine.cc.force_event_kind = &"infant"
	_play(0, "event")
	var victim: int = _engine.infant_target()
	_do({"type": "infant_response", "player": victim, "in_time": false})
	check(not _player(victim).alive and _player(victim).ghost, "không bấm F thì bị loại")

	# Infant: quá giờ chờ thì bị loại.
	_start(3, {0: ["event"]})
	_engine.cc.force_event_kind = &"infant"
	_play(0, "event")
	var late: int = _engine.infant_target()
	_engine.advance_time(1.0)
	check(_player(late).alive, "chưa hết giờ F thì còn sống")
	_engine.advance_time(5.0)
	check(not _player(late).alive, "hết giờ F thì bị loại")


# ---------------------------------------------------------------- hết giờ

func _test_timeouts() -> void:
	# random_press: tự bấm một răng ngẫu nhiên rồi qua lượt.
	_start(3, {}, 4)
	var events: Array[GameEvent] = _engine.advance_time(10.0)
	check(_find(events, GameEvent.TURN_TIMEOUT) == null, "chưa hết giờ thì chưa phạt")
	events = _engine.advance_time(25.0)
	check(_find(events, GameEvent.TURN_TIMEOUT) != null, "hết giờ phát TurnTimeout")
	var pressed_events: int = 0
	for e: GameEvent in events:
		if e.type == GameEvent.BUTTON_PRESSED:
			pressed_events += 1
	check(pressed_events == 1, "hết giờ tự bấm 1 răng")
	check(_active() != 0 or _engine.match_state.round_state.round_index > 1, "hết giờ thì chuyển lượt hoặc hết vòng")

	# Double Turn: hết giờ phải bấm đủ 2 lần (hoặc dính mìn).
	_start(3, {0: ["double_turn"]}, 4)
	_play(0, "double_turn")
	_press_safe(0)
	check(_engine.presses_required() == 2, "người kế bấm 2 lần")
	var late: Array[GameEvent] = _engine.advance_time(100.0)
	var count: int = 0
	var round_over: bool = _find(late, GameEvent.ROUND_ENDED) != null
	for e: GameEvent in late:
		if e.type == GameEvent.BUTTON_PRESSED:
			count += 1
	check(count == 2 or round_over, "hết giờ tự bấm đủ 2 răng (hoặc dính mìn)")

	# lose_life: mất 1 mạng rồi qua lượt, không bấm răng.
	_start(3, {}, 4, {"timeout_policy": "lose_life"})
	var penalty: Array[GameEvent] = _engine.advance_time(100.0)
	check(_player(0).lives == 1 and _active() == 1, "lose_life: mất 1 mạng và qua lượt")
	check(_find(penalty, GameEvent.BUTTON_PRESSED) == null, "lose_life: không tự bấm")

	# lose_life làm hết mạng thì bị loại.
	_start(3, {}, 4, {"timeout_policy": "lose_life"})
	_player(0).lives = 1
	_engine.advance_time(100.0)
	check(not _player(0).alive and _active() == 1, "lose_life giết người còn 1 mạng")

	# turn_seconds = 0 là không giới hạn.
	_start(3, {}, 4, {"turn_seconds": 0})
	var none: Array[GameEvent] = _engine.advance_time(9999.0)
	check(none.is_empty() and _active() == 0, "turn_seconds = 0 thì không bao giờ hết giờ")


# ---------------------------------------------------------------- ván ngẫu nhiên

## Chạy một ván với bot ngẫu nhiên chỉ dùng lệnh hợp lệ. Trả chuỗi tóm tắt mọi sự kiện, hoặc "" nếu kẹt.
func _random_game(players: int, seed_value: int) -> String:
	_new_engine(players, seed_value)
	_engine.forced_first_player = -1
	var chooser: Rng = Rng.new(seed_value + 1000)
	var log: PackedStringArray = PackedStringArray()
	for e: GameEvent in _engine.start_match():
		log.append(str(e.to_dict()))
	var steps: int = 0
	while _engine.phase != RuleEngine.Phase.MATCH_OVER and steps < 3000:
		steps += 1
		var events: Array[GameEvent] = _random_step(chooser)
		if events.is_empty() and not _engine.last_error.is_empty():
			check(false, "lệnh hợp lệ bị từ chối: %s (seed %d)" % [_engine.last_error, seed_value])
			return ""
		for e: GameEvent in events:
			log.append(str(e.to_dict()))
	if _engine.phase != RuleEngine.Phase.MATCH_OVER:
		check(false, "ván không kết thúc sau %d bước (seed %d)" % [steps, seed_value])
		return ""
	return "\n".join(log)


func _random_step(chooser: Rng) -> Array[GameEvent]:
	var infant: int = _engine.infant_target()
	if infant >= 0:
		return _engine.apply({"type": "infant_response", "player": infant, "in_time": chooser.chance(0.5)})
	if _engine.phase == RuleEngine.Phase.DRAFT:
		for p: PlayerState in _engine.match_state.alive_players():
			var stage: String = _engine.draft_stage(p.id)
			if stage == RuleEngine.STAGE_CHOICE:
				var choice: String = "KEEP" if chooser.chance(0.5) else "REPLACE"
				return _engine.apply({"type": "choose_keep_replace", "player": p.id, "choice": choice})
			if stage == RuleEngine.STAGE_PICK:
				var pool: Array[int] = []
				for i: int in _engine.draft_offered(p.id).size():
					pool.append(i)
				chooser.shuffle(pool)
				var picked: Array[int] = []
				for i: int in _engine.draft_need(p.id):
					picked.append(pool[i])
				return _engine.apply({"type": "pick_cards", "player": p.id, "indices": picked})
		return []
	var active: PlayerState = _player(_engine.active_player())
	if chooser.chance(0.4):
		var playable: Array[StringName] = []
		for id: StringName in active.cards:
			var cc: CardContext = _engine.cc
			if CardEffects.check_play(cc, active.id, id, _engine.played_this_turn(), 2).is_empty() and _engine.presses_done() == 0:
				playable.append(id)
		if not playable.is_empty():
			var card: StringName = playable[chooser.pick_index(playable.size())]
			return _engine.apply({"type": "use_card", "player": active.id, "card_id": String(card)})
	var input: Dictionary = _jaw.random_input(chooser)
	return _engine.apply({"type": "press", "player": active.id, "input": input})


func _test_random_playouts() -> void:
	var finished: int = 0
	for players: int in [2, 3, 4, 5]:
		for s: int in 6:
			var seed_value: int = players * 100 + s
			var first: String = _random_game(players, seed_value)
			if first.is_empty():
				continue
			finished += 1
			check(_engine.phase == RuleEngine.Phase.MATCH_OVER, "ván %d người seed %d kết thúc" % [players, seed_value])
			var winners: int = _engine.match_state.alive_players().size()
			check(winners == 1 and _engine.winner_id >= 0, "đúng một người thắng (%d người, seed %d)" % [players, seed_value])
			for p: PlayerState in _engine.match_state.players:
				check(p.lives >= 0 and p.lives <= 2, "mạng trong khoảng hợp lệ")
				check(p.alive == (p.lives > 0), "alive khớp với số mạng")
				check(p.alive != p.ghost, "ghost là người đã loại")
	check(finished == 24, "cả 24 ván ngẫu nhiên chạy xong")

	# Cùng seed, cùng lựa chọn: cùng chuỗi sự kiện. Khác seed: khác chuỗi.
	var a: String = _random_game(4, 77)
	var b: String = _random_game(4, 77)
	var c: String = _random_game(4, 78)
	check(not a.is_empty() and a == b, "cùng seed cho cùng chuỗi sự kiện")
	check(a != c, "khác seed cho chuỗi khác")

	# Thông tin riêng không lộ trong sự kiện công khai.
	_new_engine(3, 9)
	_engine.forced_first_player = -1
	var public_text: String = ""
	for e: GameEvent in _engine.start_match():
		if e.is_public():
			public_text += str(e.data)
	check(not public_text.contains("offered\""), "sự kiện công khai không chứa danh sách thẻ gợi ý")
