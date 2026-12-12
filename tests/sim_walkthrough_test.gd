extends TestRunner
## Ví dụ một vòng Jaw, GS 12A: An, Bình, Chi; lưới 8 răng, 1 mìn. Mìn do host đặt ngẫu nhiên,
## test đọc vị trí mìn qua `mine_indices()` rồi chọn răng an toàn tương ứng.

const AN: int = 0
const BINH: int = 1
const CHI: int = 2

var _balance: Dictionary = {}
var _registry: CardRegistry
var _jaw: JawMachine
var _engine: RuleEngine
var _pressed: Array[int] = []


func _ready() -> void:
	_balance = load_json("res://data/balance.json")
	_registry = CardRegistry.load_file("res://data/cards.json")
	_test_walkthrough()
	_test_trap_miss()
	finish()


# ---------------------------------------------------------------- tiện ích

func _settings() -> Dictionary:
	var s: Dictionary = _balance.duplicate(true)
	s["jaw"] = {"rows": 2, "cols": 4, "mines": 1, "endgame_extra_mine_at": 2}
	return s


func _new_engine(seed_value: int) -> void:
	_jaw = JawMachine.new()
	var names: Array[String] = ["An", "Binh", "Chi"]
	_engine = RuleEngine.create(_settings(), names, seed_value, _registry, _jaw)
	_engine.forced_first_player = AN
	_pressed = []


func _do(command: Dictionary) -> Array[GameEvent]:
	return _engine.apply(command)


func _play(player: int, card: String) -> Array[GameEvent]:
	return _do({"type": "use_card", "player": player, "card_id": card})


func _press_at(player: int, index: int) -> Array[GameEvent]:
	_pressed.append(index)
	return _do({"type": "press", "player": player, "index": index})


## Răng an toàn đầu tiên chưa bấm.
func _safe_index() -> int:
	var mines: Array[int] = _jaw.mine_indices()
	for i: int in _jaw.button_count():
		if not mines.has(i) and not _pressed.has(i):
			return i
	return -1


func _press_safe(player: int) -> Array[GameEvent]:
	return _press_at(player, _safe_index())


func _find(events: Array[GameEvent], type: StringName) -> GameEvent:
	for e: GameEvent in events:
		if e.type == type:
			return e
	return null


func _count(events: Array[GameEvent], type: StringName) -> int:
	var n: int = 0
	for e: GameEvent in events:
		if e.type == type:
			n += 1
	return n


func _hand(player: int) -> Array[StringName]:
	return _engine.match_state.player_by_id(player).cards


func _has_card(player: int, card: StringName) -> bool:
	return _hand(player).has(card)


func _status(player: int, id: StringName) -> bool:
	return CardEffects.has_status(_engine.match_state.player_by_id(player), id)


func _lives(player: int) -> int:
	return _engine.match_state.player_by_id(player).lives


func _set_hands(an: Array[StringName], binh: Array[StringName], chi: Array[StringName]) -> void:
	_engine.match_state.player_by_id(AN).cards = an
	_engine.match_state.player_by_id(BINH).cards = binh
	_engine.match_state.player_by_id(CHI).cards = chi


## Mọi người KEEP (nếu có thẻ) rồi chọn các thẻ đầu tiên trong gợi ý. Trả mọi sự kiện.
func _complete_draft() -> Array[GameEvent]:
	var all: Array[GameEvent] = []
	for p: PlayerState in _engine.match_state.alive_players():
		if _engine.draft_stage(p.id) == RuleEngine.STAGE_CHOICE:
			all.append_array(_do({"type": "choose_keep_replace", "player": p.id, "choice": "KEEP"}))
		if _engine.draft_stage(p.id) == RuleEngine.STAGE_PICK:
			var indices: Array[int] = []
			for i: int in _engine.draft_need(p.id):
				indices.append(i)
			all.append_array(_do({"type": "pick_cards", "player": p.id, "indices": indices}))
	return all


# ---------------------------------------------------------------- GS 12A

func _test_walkthrough() -> void:
	_new_engine(12)
	var start: Array[GameEvent] = _engine.start_match()
	check(_engine.last_error == "", "start_match không lỗi")
	check(_engine.phase == RuleEngine.Phase.DRAFT, "sau start_match vào DRAFT")
	check(_count(start, GameEvent.HAND_DEALT) == 3, "mỗi người nhận một HandDealt riêng")
	for e: GameEvent in start:
		if e.type == GameEvent.HAND_DEALT:
			check(e.private_to >= 0, "HandDealt chỉ gửi cho đúng người")
			check(Ser.get_array(e.data, "offered").size() == 5, "gợi ý 5 thẻ")
			check(Ser.get_int(e.data, "pick") == 3, "tay trống thì chọn 3")
	check(_count(start, GameEvent.DRAFT_STARTED) == 3, "DraftStarted công khai cho từng người")
	for e: GameEvent in start:
		if e.type == GameEvent.DRAFT_STARTED:
			check(e.is_public() and not e.data.has("offered"), "DraftStarted không lộ thẻ gợi ý")

	var draft: Array[GameEvent] = _complete_draft()
	check(_engine.phase == RuleEngine.Phase.TURN, "mọi người chọn xong thì bắt đầu lượt")
	check(_count(draft, GameEvent.TURN_STARTED) == 1, "đúng một TurnStarted")
	check(_engine.active_player() == AN, "An đi đầu")
	check(_jaw.button_count() == 8 and _jaw.mine_indices().size() == 1, "8 răng, 1 mìn")

	# Bước 1: bài như ví dụ.
	_set_hands(
		[&"hint", &"pass", &"trap"],
		[&"scan", &"double_turn", &"mimic"],
		[&"silence", &"rescue", &"steal"])

	# Bước 2: lượt An.
	var mine: int = _jaw.mine_indices()[0]
	var hint: Array[GameEvent] = _play(AN, "hint")
	var hint_event: GameEvent = _find(hint, GameEvent.HINT_RESULT)
	check(hint_event != null and hint_event.private_to == AN, "Hint chỉ gửi cho An")
	check(hint_event != null and Ser.get_int(hint_event.data, "index", -1) == mine, "Hint chỉ đúng răng mìn")
	_play(AN, "trap")
	check(_status(BINH, CardEffects.TRAP), "Trap ghi lên Bình (người kế)")
	check(not _status(CHI, CardEffects.TRAP) and not _status(AN, CardEffects.TRAP), "Trap không lên người khác")
	check(_engine.active_player() == AN, "chưa bấm thì còn lượt An")
	var an_press: Array[GameEvent] = _press_safe(AN)
	check(_engine.last_error == "", "An bấm răng an toàn")
	check(_engine.active_player() == BINH, "qua lượt Bình")
	check(_find(an_press, GameEvent.ROUND_ENDED) == null, "bấm an toàn không kết thúc vòng")

	# Bước 3: Bình bị Trap. Ép xác suất 100% để test không phụ thuộc may rủi.
	for effect: Dictionary in _engine.match_state.player_by_id(BINH).effects:
		effect["lose_hand_chance"] = 1.0
	var scan: Array[GameEvent] = _play(BINH, "scan")
	var scan_event: GameEvent = _find(scan, GameEvent.SCAN_RESULT)
	check(scan_event != null and scan_event.private_to == BINH, "Scan chỉ gửi cho Bình")
	var binh_press: Array[GameEvent] = _press_safe(BINH)
	check(_find(binh_press, GameEvent.TRAP_TRIGGERED) != null, "Trap kích hoạt khi bấm an toàn")
	check(_lives(BINH) == 2, "Bình mất một tay (còn 2 mạng)")
	check(_find(binh_press, GameEvent.ROUND_ENDED) == null, "Trap không kết thúc vòng")
	check(not _status(BINH, CardEffects.TRAP), "Trap hết sau lượt Bình")
	check(_engine.active_player() == CHI, "qua lượt Chi")

	# Bước 4: Chi dùng Silence lên An.
	_play(CHI, "silence")
	check(_status(AN, CardEffects.SILENCE), "Silence ghi lên An")
	_press_safe(CHI)
	check(_engine.active_player() == AN, "lượt về An")

	# Bước 5: An bị Silence, không chơi được Pass.
	var denied: Array[GameEvent] = _play(AN, "pass")
	check(denied.is_empty() and _engine.last_error == "silenced", "An bị Silence không chơi được Pass")
	check(_has_card(AN, &"pass"), "thẻ Pass vẫn còn trong tay An")
	check(_engine.active_player() == AN, "lệnh bị từ chối không đổi lượt")
	_press_safe(AN)
	check(not _status(AN, CardEffects.SILENCE), "Silence hết sau lượt của An")
	check(_engine.active_player() == BINH, "qua lượt Bình")

	# Bước 6: Bình dùng Double Turn lên Chi.
	_play(BINH, "double_turn")
	check(_status(CHI, CardEffects.DOUBLE_TURN), "Double Turn ghi lên Chi")
	_press_safe(BINH)
	check(_engine.active_player() == CHI and _engine.presses_required() == 2, "Chi phải bấm hai răng")

	# Bước 7: Chi bấm hai răng, răng thứ hai là mìn; Rescue chưa dùng nên không bảo vệ.
	check(_has_card(CHI, &"rescue") and not _status(CHI, CardEffects.RESCUE), "Chi giữ Rescue nhưng chưa dùng")
	var first: Array[GameEvent] = _press_safe(CHI)
	check(_engine.active_player() == CHI and _engine.presses_done() == 1, "bấm lần một, Chi còn lượt")
	check(_find(first, GameEvent.TURN_ENDED) == null, "chưa đủ hai lần thì chưa hết lượt")
	var second: Array[GameEvent] = _press_at(CHI, mine)
	check(_find(second, GameEvent.RESCUE_USED) == null, "Rescue chưa dùng nên không tiêu hao")
	var life: GameEvent = _find(second, GameEvent.LIFE_LOST)
	check(life != null and Ser.get_int(life.data, "player", -1) == CHI, "Chi mất mạng")
	check(_lives(CHI) == 2, "Chi còn 2 mạng")
	check(_find(second, GameEvent.ROUND_ENDED) != null, "mìn kết thúc vòng")

	# Bước 8: ROUND_END, không ai bị loại, vòng mới.
	check(_engine.match_state.alive_players().size() == 3, "không ai bị loại")
	check(_engine.match_state.round_state.round_index == 2, "vào vòng 2")
	check(_engine.phase == RuleEngine.Phase.DRAFT, "vòng mới bắt đầu bằng chọn thẻ")
	check(not _status(CHI, CardEffects.DOUBLE_TURN), "hiệu ứng hết vòng được gỡ")
	check(_hand(CHI).has(&"rescue") and _hand(CHI).has(&"steal"), "Chi giữ thẻ chưa dùng sang vòng sau")
	check(_engine.draft_stage(AN) == RuleEngine.STAGE_CHOICE, "người còn thẻ được hỏi KEEP/REPLACE")

	# KEEP/REPLACE: An KEEP (còn 1 thẻ, chọn 2), Bình REPLACE (chọn 3), Chi KEEP (còn 2 thẻ, chọn 1).
	check(_hand(AN).size() == 1 and _hand(BINH).size() == 1 and _hand(CHI).size() == 2, "tay trước khi chọn: 1, 1, 2")
	_do({"type": "choose_keep_replace", "player": AN, "choice": "KEEP"})
	_do({"type": "choose_keep_replace", "player": BINH, "choice": "REPLACE"})
	_do({"type": "choose_keep_replace", "player": CHI, "choice": "KEEP"})
	check(_engine.draft_need(AN) == 2 and _engine.draft_need(BINH) == 3 and _engine.draft_need(CHI) == 1, "cần chọn 2, 3, 1")
	check(_hand(BINH).is_empty(), "REPLACE bỏ hết thẻ cũ")
	_complete_draft()
	check(_engine.phase == RuleEngine.Phase.TURN, "chọn xong thì vào lượt")
	check(_hand(AN).size() == 3 and _hand(BINH).size() == 3 and _hand(CHI).size() == 3, "mỗi người đủ 3 thẻ")
	check(_hand(AN).has(&"pass"), "KEEP giữ đúng thẻ cũ")
	check(_jaw.mine_indices().size() == 1 and _jaw.button_count() == 8, "hàm được reset: 1 mìn mới")


## Trap có thể trượt: xác suất 0 thì bấm an toàn không mất mạng, và Trap vẫn hết sau lượt.
func _test_trap_miss() -> void:
	_new_engine(5)
	_engine.start_match()
	_complete_draft()
	_set_hands(
		[&"trap"],
		[],
		[])
	_play(AN, "trap")
	for effect: Dictionary in _engine.match_state.player_by_id(BINH).effects:
		effect["lose_hand_chance"] = 0.0
	_press_safe(AN)
	var events: Array[GameEvent] = _press_safe(BINH)
	check(_find(events, GameEvent.TRAP_TRIGGERED) == null, "Trap xác suất 0 không kích hoạt")
	check(_lives(BINH) == 3, "Bình không mất mạng")
	check(not _status(BINH, CardEffects.TRAP), "Trap hết sau lượt dù không trúng")
