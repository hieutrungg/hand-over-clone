class_name RuleEngine
extends RefCounted
## Luật chơi chạy trên host. Client gửi lệnh (Dictionary), host kiểm tra, áp dụng, trả sự kiện.
## Không import Node, không đụng cảnh. Mọi ngẫu nhiên đi qua `Rng` có seed.
##
## Lệnh (khóa "type" và "player" luôn có):
##   choose_keep_replace {choice: "KEEP"|"REPLACE"}
##   pick_cards          {indices: [int]}           chỉ số trong danh sách gợi ý riêng của người đó
##   use_card            {card_id: String}
##   press               {input: Dictionary} hoặc {index: int} (Jaw)
##   infant_response     {in_time: bool}            người bị đứa trẻ tấn công bấm F
## Lệnh bị từ chối: trả mảng rỗng, `last_error` có mã lỗi, trạng thái không đổi.

enum Phase { IDLE, DRAFT, TURN, MATCH_OVER }

const GESTURE_COUNT: int = 5
const KEEP: String = "KEEP"
const REPLACE: String = "REPLACE"

const STAGE_CHOICE: String = "choice"
const STAGE_PICK: String = "pick"
const STAGE_DONE: String = "done"

## Trạng thái chọn thẻ của một người trong một vòng.
class DraftSlot:
	extends RefCounted
	var stage: String = "done"
	var offered: Array[StringName] = []
	var need: int = 0


var match_state: MatchState
var registry: CardRegistry
var machine: Machine
var rng: Rng
var cc: CardContext
var phase: Phase = Phase.IDLE
var winner_id: int = -1
var last_error: String = ""
## Ép người đi đầu vòng (test hoặc tùy chọn phòng); -1 = ngẫu nhiên.
var forced_first_player: int = -1

var _drafts: Dictionary = {}
var _played_this_turn: int = 0
var _presses_done: int = 0
## Đã có thao tác hợp lệ trong lượt này (kể cả thao tác dở dang chưa tính là một lần bấm).
var _acted: bool = false
var _presses_required: int = 1
var _turn_serial: int = 0
var _infant_timer: float = 0.0
## Số lời thì thầm ghost đã dùng trong vòng này: {player_id: số lần}.
var _whispers_used: Dictionary = {}
## Cược của ghost vào người sẽ thắng trận: {ghost_id: target_id}. Chỉ để thống kê, không đổi luật.
var _bets: Dictionary = {}
## Đồng hồ mô phỏng (cộng dồn từ advance_time, mọi pha) và lần cử chỉ gần nhất của từng người.
var _clock: float = 0.0
var _last_gesture: Dictionary = {}
var _last_bet: Dictionary = {}


## Thứ tự máy khi `settings.machine` = "rotate": vòng 1 máy đầu, vòng 2 máy kế...
const ROTATION: Array[String] = ["jaw", "box", "wire", "doll", "simon"]
const ROTATE: String = "rotate"


static func make_machine(machine_id: String) -> Machine:
	match machine_id:
		"jaw":
			return JawMachine.new()
		"box":
			return BoxMachine.new()
		"wire":
			return WireMachine.new()
		"doll":
			return DollMachine.new()
		"simon":
			return SimonMachine.new()
	return null


## `p_machine` để trống thì tạo máy theo `settings.machine` (mặc định "jaw"). Trả null nếu máy không biết.
static func create(p_settings: Dictionary, names: Array[String], p_seed: int, p_registry: CardRegistry, p_machine: Machine = null) -> RuleEngine:
	var engine: RuleEngine = RuleEngine.new()
	var chosen: Machine = p_machine
	if chosen == null:
		var wanted: String = Ser.get_string(p_settings, "machine", "jaw")
		chosen = make_machine(ROTATION[0] if wanted == ROTATE else wanted)
	if chosen == null:
		return null
	engine.match_state = MatchState.create(p_settings, names, p_seed)
	var banned: Array[StringName] = []
	if not Ser.get_bool(p_settings, "traps_enabled", true):
		banned.append(&"trap")
	if not Ser.get_bool(p_settings, "events_enabled", true):
		banned.append(&"event")
	engine.registry = p_registry.without_ids(banned) if not banned.is_empty() else p_registry
	engine.machine = chosen
	engine.rng = Rng.new(p_seed)
	engine.cc = CardContext.make(engine.match_state, chosen, engine.rng, engine.registry)
	engine.match_state.round_state.machine_id = chosen.get_id()
	return engine


# ---------------------------------------------------------------- truy vấn (host)

func active_player() -> int:
	return match_state.round_state.active_player


func presses_done() -> int:
	return _presses_done


## Hết pha thẻ của lượt: đã động vào máy.
func has_acted() -> bool:
	return _acted


func presses_required() -> int:
	return _presses_required


func played_this_turn() -> int:
	return _played_this_turn


func draft_stage(player_id: int) -> String:
	var slot: DraftSlot = _slot(player_id)
	return STAGE_DONE if slot == null else slot.stage


func draft_need(player_id: int) -> int:
	var slot: DraftSlot = _slot(player_id)
	return 0 if slot == null else slot.need


func draft_offered(player_id: int) -> Array[StringName]:
	var slot: DraftSlot = _slot(player_id)
	if slot == null:
		var none: Array[StringName] = []
		return none
	return slot.offered.duplicate()


## Id người đang bị đứa trẻ tấn công và chưa trả lời; -1 nếu không có.
func infant_target() -> int:
	for p: PlayerState in match_state.players:
		if p.alive and CardEffects.has_status(p, CardEffects.INFANT_ATTACK):
			return p.id
	return -1


# ---------------------------------------------------------------- vào/ra chính

func start_match() -> Array[GameEvent]:
	last_error = ""
	if phase != Phase.IDLE:
		return _fail("already_started")
	var min_players: int = Ser.get_int(Ser.get_dict(match_state.settings, "players"), "min", 2)
	if match_state.players.size() < maxi(min_players, 2):
		return _fail("not_enough_players")
	var events: Array[GameEvent] = []
	var ids: Array[int] = []
	for p: PlayerState in match_state.players:
		ids.append(p.id)
	events.append(GameEvent.make(GameEvent.MATCH_STARTED, {
		"players": ids,
		"machine": String(machine.get_id()),
	}))
	_start_round(events)
	return events


func apply(command: Dictionary) -> Array[GameEvent]:
	last_error = ""
	if phase == Phase.IDLE:
		return _fail("not_started")
	if phase == Phase.MATCH_OVER:
		return _fail("match_over")
	var player: PlayerState = match_state.player_by_id(Ser.get_int(command, "player", -1))
	if player == null:
		return _fail("no_such_player")
	if Ser.get_string(command, "type") == "gesture":
		return _gesture(player, command)
	if Ser.get_string(command, "type") == "ghost_whisper":
		return _ghost_whisper(player)
	if Ser.get_string(command, "type") == "ghost_bet":
		return _ghost_bet(player, Ser.get_int(command, "target", -1))
	if not player.alive:
		return _fail("dead")
	match Ser.get_string(command, "type"):
		"choose_keep_replace":
			return _choose_keep_replace(player, command)
		"pick_cards":
			return _pick_cards(player, command)
		"use_card":
			return _use_card(player, command)
		"press":
			return _press(player, command)
		"infant_response":
			return _infant_response(player, command)
	return _fail("unknown_command")


## Cử chỉ 1–5: ai cũng làm được (cả ghost), chỉ là biểu cảm; có thời gian chờ để chống spam.
func _gesture(player: PlayerState, command: Dictionary) -> Array[GameEvent]:
	var kind: int = Ser.get_int(command, "gesture", 0)
	if kind < 1 or kind > GESTURE_COUNT:
		return _fail("bad_gesture")
	var cooldown: float = Ser.get_float(Ser.get_dict(match_state.settings, "gesture"), "cooldown_seconds", 1.0)
	var key: String = str(player.id)
	if _last_gesture.has(key) and _clock - Ser.get_float(_last_gesture, key) < cooldown:
		return _fail("gesture_cooldown")
	_last_gesture[key] = _clock
	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.GESTURE, {"player": player.id, "gesture": kind}))
	return events


## Ghost còn mấy lời thì thầm trong vòng này (0 nếu không phải ghost).
func whispers_left(player_id: int) -> int:
	var p: PlayerState = match_state.player_by_id(player_id)
	if p == null or not p.ghost:
		return 0
	var cap: int = Ser.get_int(Ser.get_dict(match_state.settings, "ghost"), "whispers_per_round", 1)
	return maxi(cap - Ser.get_int(_whispers_used, str(player_id)), 0)


## Thì thầm chỉ là hiệu ứng thẩm mỹ lên người đang giữ lượt: không đổi mìn, thẻ hay kết quả.
func _ghost_whisper(player: PlayerState) -> Array[GameEvent]:
	if not player.ghost:
		return _fail("not_ghost")
	if phase != Phase.TURN or match_state.round_state.active_player < 0:
		return _fail("wrong_phase")
	if whispers_left(player.id) <= 0:
		return _fail("no_whispers_left")
	_whispers_used[str(player.id)] = Ser.get_int(_whispers_used, str(player.id)) + 1
	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.GHOST_WHISPER, {"player": player.id, "target": match_state.round_state.active_player}))
	return events


## Người chơi mà ghost này đang cược (-1 nếu chưa cược).
func bet_of(player_id: int) -> int:
	return Ser.get_int(_bets, str(player_id), -1)


## Ghost đặt hoặc đổi cược vào một người còn sống. Chỉ là thống kê: không đổi mìn, thẻ, mạng hay lượt.
func _ghost_bet(player: PlayerState, target_id: int) -> Array[GameEvent]:
	if not player.ghost:
		return _fail("not_ghost")
	var target: PlayerState = match_state.player_by_id(target_id)
	if target == null or not target.alive or target.id == player.id:
		return _fail("bad_bet_target")
	var key: String = str(player.id)
	var cooldown: float = Ser.get_float(Ser.get_dict(match_state.settings, "ghost"), "bet_cooldown_seconds", 1.0)
	if _last_bet.has(key) and _clock - Ser.get_float(_last_bet, key) < cooldown:
		return _fail("bet_cooldown")
	_last_bet[key] = _clock
	_bets[key] = target.id
	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.GHOST_BET, {"player": player.id, "target": target.id}))
	return events


## Chỉ chạy đồng hồ thời gian chờ (cử chỉ, cược), không đụng giờ lượt.
func advance_clock(dt: float) -> void:
	_clock += dt


## Host gọi mỗi khung hình (hoặc test gọi thẳng). Xử lý hết giờ chọn thẻ, hết giờ lượt và hết giờ bấm F.
func advance_time(dt: float) -> Array[GameEvent]:
	last_error = ""
	advance_clock(dt)
	var events: Array[GameEvent] = []
	if phase == Phase.DRAFT and _draft_seconds() > 0.0:
		match_state.round_state.turn_timer -= dt
		if match_state.round_state.turn_timer <= 0.0:
			_handle_draft_timeout(events)
		return events
	if phase != Phase.TURN:
		return events
	var infant_id: int = infant_target()
	if infant_id >= 0:
		_infant_timer -= dt
		if _infant_timer <= 0.0:
			events.append_array(CardEffects.resolve_infant(cc, infant_id, false))
			_finish_action(events, false)
		return events
	events.append_array(machine.tick(dt))
	if phase != Phase.TURN:
		return events
	if _int("turn_seconds", 30) <= 0:
		return events
	var round_state: RoundState = match_state.round_state
	round_state.turn_timer -= dt
	if round_state.turn_timer <= 0.0:
		_handle_timeout(events)
	return events


## Cấu hình của máy hiện tại sau khi áp độ khó (`settings.difficulty_level` tra trong `settings.difficulty`).
## Hệ số m > 1 là khó hơn: Box tăng áp nhanh hơn, Doll đổi đèn nhanh và ít nhân nhượng hơn, Wire vòng dây hẹp hơn.
## Jaw không có hệ số: `jaw.extra_mines` ghi số mìn thêm theo từng mức.
func machine_config() -> Dictionary:
	var cfg: Dictionary = Ser.get_dict(match_state.settings, String(machine.get_id())).duplicate(true)
	var level: String = Ser.get_string(match_state.settings, "difficulty_level", "normal")
	if machine.get_id() == &"jaw":
		cfg["mines"] = Ser.get_int(cfg, "mines", 1) + Ser.get_int(Ser.get_dict(cfg, "extra_mines"), level)
		return cfg
	var table: Dictionary = Ser.get_dict(match_state.settings, "difficulty")
	var m: float = maxf(Ser.get_float(table, level, 1.0), 0.1)
	if is_equal_approx(m, 1.0):
		return cfg
	match String(machine.get_id()):
		"box":
			cfg["gain"] = Ser.get_float(cfg, "gain", 4.0) * m
		"doll":
			cfg["cycle_min_s"] = Ser.get_float(cfg, "cycle_min_s", 1.5) / m
			cfg["cycle_max_s"] = Ser.get_float(cfg, "cycle_max_s", 4.0) / m
			cfg["grace_ms_start"] = Ser.get_float(cfg, "grace_ms_start", 400.0) / m
		"wire":
			cfg["tolerance"] = Ser.get_float(cfg, "tolerance", 0.046875) / m
		"simon":
			cfg["bot_recall"] = pow(Ser.get_float(cfg, "bot_recall", 0.93), m)
	return cfg

# ---------------------------------------------------------------- draft

func _start_round(events: Array[GameEvent]) -> void:
	var round_state: RoundState = match_state.round_state
	round_state.round_index += 1
	_whispers_used.clear()
	if Ser.get_string(match_state.settings, "machine") == ROTATE:
		var wanted: String = ROTATION[(round_state.round_index - 1) % ROTATION.size()]
		if String(machine.get_id()) != wanted:
			machine = make_machine(wanted)
			cc.machine = machine
	round_state.machine_id = machine.get_id()
	round_state.direction = RoundState.CLOCKWISE
	round_state.active_player = -1
	round_state.last_played_card = &""
	round_state.forced_next = -1
	round_state.extra_mines = 0
	var alive: Array[PlayerState] = match_state.alive_players()
	machine.reset_round(rng, round_state.round_index, alive.size(), machine_config())
	var ids: Array[int] = []
	for p: PlayerState in alive:
		ids.append(p.id)
	events.append(GameEvent.make(GameEvent.ROUND_STARTED, {
		"round_index": round_state.round_index,
		"machine": String(machine.get_id()),
		"players": ids,
	}))
	phase = Phase.DRAFT
	round_state.turn_timer = _draft_seconds()
	_drafts.clear()
	for p: PlayerState in alive:
		var slot: DraftSlot = DraftSlot.new()
		_drafts[p.id] = slot
		if p.cards.is_empty():
			_begin_pick(p, slot, _int("hand_target", 3), events)
		else:
			slot.stage = STAGE_CHOICE
			events.append(GameEvent.make(GameEvent.DRAFT_STARTED, {
				"player": p.id,
				"stage": STAGE_CHOICE,
				"kept": p.cards.size(),
			}))
	_try_start_play(events)


func _begin_pick(player: PlayerState, slot: DraftSlot, need: int, events: Array[GameEvent]) -> void:
	slot.offered = []
	slot.need = 0
	if need > 0:
		slot.offered = registry.offer_cards(rng, machine.get_id(), _int("offered_cards", 5), player.lives >= _int("lives", 2))
		slot.need = mini(need, slot.offered.size())
	if slot.need <= 0:
		slot.stage = STAGE_DONE
		events.append(GameEvent.make(GameEvent.DRAFT_PICKED, {"player": player.id}))
		return
	slot.stage = STAGE_PICK
	events.append(GameEvent.make(GameEvent.DRAFT_STARTED, {
		"player": player.id,
		"stage": STAGE_PICK,
		"offered_count": slot.offered.size(),
		"pick": slot.need,
	}))
	var names: Array[String] = []
	for id: StringName in slot.offered:
		names.append(String(id))
	events.append(GameEvent.make(GameEvent.HAND_DEALT, {"offered": names, "pick": slot.need}, player.id))


func _choose_keep_replace(player: PlayerState, command: Dictionary) -> Array[GameEvent]:
	if phase != Phase.DRAFT:
		return _fail("wrong_phase")
	var slot: DraftSlot = _slot(player.id)
	if slot == null or slot.stage != STAGE_CHOICE:
		return _fail("wrong_stage")
	var choice: String = Ser.get_string(command, "choice")
	var events: Array[GameEvent] = []
	if choice == KEEP:
		_begin_pick(player, slot, _int("hand_target", 3) - player.cards.size(), events)
	elif choice == REPLACE:
		player.cards = []
		_begin_pick(player, slot, _int("hand_target", 3), events)
	else:
		return _fail("bad_choice")
	_try_start_play(events)
	return events


func _pick_cards(player: PlayerState, command: Dictionary) -> Array[GameEvent]:
	if phase != Phase.DRAFT:
		return _fail("wrong_phase")
	var slot: DraftSlot = _slot(player.id)
	if slot == null or slot.stage != STAGE_PICK:
		return _fail("wrong_stage")
	var raw: Array = Ser.get_array(command, "indices")
	if raw.size() != slot.need:
		return _fail("bad_pick_count")
	var chosen: Array[int] = []
	for v: Variant in raw:
		var index: int = _to_int(v, -1)
		if index < 0 or index >= slot.offered.size():
			return _fail("bad_index")
		if chosen.has(index):
			return _fail("duplicate_index")
		chosen.append(index)
	for index: int in chosen:
		player.cards.append(slot.offered[index])
	slot.stage = STAGE_DONE
	slot.offered = []
	slot.need = 0
	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.DRAFT_PICKED, {"player": player.id}))
	_try_start_play(events)
	return events


## Giờ chọn thẻ; phòng đặt giờ lượt "không giới hạn" thì chọn thẻ cũng không giới hạn (0).
func _draft_seconds() -> float:
	if _int("turn_seconds", 30) <= 0:
		return 0.0
	return Ser.get_float(match_state.settings, "draft_seconds", 45.0)


## Hết giờ chọn thẻ: ai chưa xong thì giữ thẻ cũ (KEEP) và được bốc ngẫu nhiên phần còn thiếu.
func _handle_draft_timeout(events: Array[GameEvent]) -> void:
	for p: PlayerState in match_state.alive_players():
		if draft_stage(p.id) == STAGE_DONE:
			continue
		events.append(GameEvent.make(GameEvent.TURN_TIMEOUT, {"player": p.id}))
		if draft_stage(p.id) == STAGE_CHOICE:
			events.append_array(_choose_keep_replace(p, {"choice": KEEP}))
		if draft_stage(p.id) == STAGE_PICK:
			var order: Array[int] = []
			for i: int in draft_offered(p.id).size():
				order.append(i)
			rng.shuffle(order)
			events.append_array(_pick_cards(p, {"indices": order.slice(0, draft_need(p.id))}))


## Khi mọi người còn sống đã xong draft thì chọn người đi đầu và bắt đầu lượt.
func _try_start_play(events: Array[GameEvent]) -> void:
	if phase != Phase.DRAFT:
		return
	var alive: Array[PlayerState] = match_state.alive_players()
	for p: PlayerState in alive:
		if draft_stage(p.id) != STAGE_DONE:
			return
	if alive.is_empty():
		return
	var first_id: int = alive[rng.pick_index(alive.size())].id
	var forced: PlayerState = match_state.player_by_id(forced_first_player)
	if forced != null and forced.alive:
		first_id = forced.id
	phase = Phase.TURN
	_begin_turn(first_id, events)


# ---------------------------------------------------------------- lượt

func _begin_turn(player_id: int, events: Array[GameEvent]) -> void:
	var round_state: RoundState = match_state.round_state
	var player: PlayerState = match_state.player_by_id(player_id)
	round_state.active_player = player_id
	_turn_serial += 1
	_played_this_turn = 0
	_presses_done = 0
	_acted = false
	machine.begin_turn(player_id)
	_presses_required = _required_presses(player)
	var seconds: float = Ser.get_float(match_state.settings, "turn_seconds", 30.0)
	# Máy có giới hạn riêng (Wire) thì lấy số nhỏ hơn; phòng "không giới hạn" (0) giữ nguyên.
	var limit: float = Ser.get_float(Ser.get_dict(match_state.settings, String(machine.get_id())), "time_limit_s", 0.0)
	if seconds > 0.0 and limit > 0.0:
		seconds = minf(seconds, limit)
	round_state.turn_timer = seconds
	events.append(GameEvent.make(GameEvent.TURN_STARTED, {
		"player": player_id,
		"seconds": seconds,
		"presses": _presses_required,
	}))


func _use_card(player: PlayerState, command: Dictionary) -> Array[GameEvent]:
	var error: String = _turn_error(player)
	if not error.is_empty():
		return _fail(error)
	if _acted:
		return _fail("card_phase_over")
	var card_id: StringName = StringName(Ser.get_string(command, "card_id"))
	error = CardEffects.check_play(cc, player.id, card_id, _played_this_turn, _int("max_cards_per_turn", 2))
	if not error.is_empty():
		return _fail(error)
	var events: Array[GameEvent] = CardEffects.play(cc, player.id, card_id)
	_played_this_turn += 1
	_presses_required = _required_presses(player)
	for e: GameEvent in events:
		if e.type == GameEvent.EVENT_CARD_RESULT and Ser.get_string(e.data, "kind") == "infant":
			_infant_timer = Ser.get_float(Ser.get_dict(match_state.settings, "event"), "infant_seconds", 3.0)
	_finish_action(events, false)
	return events


func _press(player: PlayerState, command: Dictionary) -> Array[GameEvent]:
	var error: String = _turn_error(player)
	if not error.is_empty():
		return _fail(error)
	var input: Dictionary = Ser.get_dict(command, "input")
	if input.is_empty():
		input = {"action": "press", "index": Ser.get_int(command, "index", -1)}
	var result: TurnResult = machine.handle_input(player.id, input)
	if not result.valid:
		return _fail(result.error)
	_acted = true
	var events: Array[GameEvent] = []
	_resolve_press(player, result, events)
	return events


## Số thao tác cần làm trong lượt: 1 (2 nếu Double Turn), máy có thể nhân/cộng thêm.
func _required_presses(player: PlayerState) -> int:
	var base: int = 2 if CardEffects.has_status(player, CardEffects.DOUBLE_TURN) else 1
	return machine.presses_for_turn(player.id, base)


func _infant_response(player: PlayerState, command: Dictionary) -> Array[GameEvent]:
	if phase != Phase.TURN:
		return _fail("wrong_phase")
	if not CardEffects.has_status(player, CardEffects.INFANT_ATTACK):
		return _fail("no_infant")
	var events: Array[GameEvent] = CardEffects.resolve_infant(cc, player.id, Ser.get_bool(command, "in_time"))
	_finish_action(events, false)
	return events


## Lỗi chung của lệnh trong lượt; rỗng nếu ổn.
func _turn_error(player: PlayerState) -> String:
	if phase != Phase.TURN:
		return "wrong_phase"
	if player.id != match_state.round_state.active_player:
		return "not_your_turn"
	if infant_target() >= 0:
		return "infant_pending"
	return ""


## Thứ tự: Rescue, rồi Trap, rồi hậu quả của mìn.
func _resolve_press(player: PlayerState, result: TurnResult, events: Array[GameEvent]) -> void:
	if result.continues:
		# Thao tác dở dang (ví dụ một bước dẫn vòng dây): chưa tính là một lần bấm.
		events.append_array(result.events)
		return
	_presses_done += 1
	events.append_array(result.events)
	if result.damage > 0:
		if CardEffects.has_status(player, CardEffects.RESCUE):
			CardEffects.remove_statuses(player, [CardEffects.RESCUE])
			events.append(GameEvent.make(GameEvent.RESCUE_USED, {"player": player.id}))
		else:
			_lose_life(player, result.damage, "mine" if machine is JawMachine else "lives", events)
	elif result.safe and CardEffects.has_status(player, CardEffects.TRAP):
		var chance: float = Ser.get_float(_status_entry(player, CardEffects.TRAP), "lose_hand_chance", 0.2)
		if rng.chance(chance):
			CardEffects.remove_statuses(player, [CardEffects.TRAP])
			events.append(GameEvent.make(GameEvent.TRAP_TRIGGERED, {"player": player.id}))
			_lose_life(player, 1, "trap", events)
	_finish_action(events, result.ended_round)


## Sau mỗi hành động: kết thúc vòng, kết thúc trận, hoặc chuyển lượt nếu lượt đã xong.
func _finish_action(events: Array[GameEvent], round_ended: bool) -> void:
	if round_ended:
		_end_round(events)
		return
	if _check_match_end(events):
		return
	var active: PlayerState = match_state.player_by_id(match_state.round_state.active_player)
	if active == null:
		return
	if not active.alive or CardEffects.has_status(active, CardEffects.PASS) or _presses_done >= _presses_required:
		_end_turn(events)


func _end_turn(events: Array[GameEvent]) -> void:
	var round_state: RoundState = match_state.round_state
	var player_id: int = round_state.active_player
	events.append_array(CardEffects.on_turn_end(cc, player_id))
	events.append(GameEvent.make(GameEvent.TURN_ENDED, {"player": player_id}))
	var next_id: int = -1
	if round_state.forced_next >= 0:
		var forced: PlayerState = match_state.player_by_id(round_state.forced_next)
		if forced != null and forced.alive:
			next_id = forced.id
		round_state.forced_next = -1
	if next_id < 0:
		next_id = match_state.next_alive_id(player_id, round_state.direction)
	events.append_array(machine.turn_ended(player_id, _presses_done, next_id))
	if next_id < 0:
		_check_match_end(events)
		return
	_begin_turn(next_id, events)


func _end_round(events: Array[GameEvent]) -> void:
	var round_state: RoundState = match_state.round_state
	events.append(GameEvent.make(GameEvent.ROUND_ENDED, {"round_index": round_state.round_index}))
	CardEffects.on_round_end(cc)
	round_state.active_player = -1
	if _check_match_end(events):
		return
	_start_round(events)


func _check_match_end(events: Array[GameEvent]) -> bool:
	var alive: Array[PlayerState] = match_state.alive_players()
	if alive.size() > 1:
		return false
	winner_id = alive[0].id if alive.size() == 1 else -1
	phase = Phase.MATCH_OVER
	events.append(GameEvent.make(GameEvent.MATCH_ENDED, {"winner": winner_id}))
	for key: String in _bets:
		var target: int = Ser.get_int(_bets, key, -1)
		events.append(GameEvent.make(GameEvent.BET_RESULT, {"player": key.to_int(), "target": target, "won": target == winner_id}))
	return true


func _lose_life(player: PlayerState, amount: int, reason: String, events: Array[GameEvent]) -> void:
	var lost: int = mini(amount, player.lives)
	player.lives -= lost
	player.hands_lost += amount
	events.append(GameEvent.make(GameEvent.LIFE_LOST, {
		"player": player.id,
		"lives": player.lives,
		"amount": lost,
		"hands_left": maxi(_int("hands", 2) - player.hands_lost, 0),
		"reason": reason,
	}))
	if player.lives <= 0:
		events.append_array(CardEffects.eliminate(player, reason))


## Hết giờ lượt: `random_press` bấm ngẫu nhiên cho đủ số lần; `lose_life` mất 1 mạng rồi qua lượt.
func _handle_timeout(events: Array[GameEvent]) -> void:
	var player: PlayerState = match_state.player_by_id(match_state.round_state.active_player)
	if player == null:
		return
	events.append(GameEvent.make(GameEvent.TURN_TIMEOUT, {"player": player.id}))
	if Ser.get_string(match_state.settings, "timeout_policy", "random_press") == "lose_life":
		_lose_life(player, 1, "timeout", events)
		if not _check_match_end(events):
			_end_turn(events)
		return
	var serial: int = _turn_serial
	while phase == Phase.TURN and serial == _turn_serial:
		var input: Dictionary = machine.random_input(rng)
		if input.is_empty():
			_end_turn(events)
			return
		var result: TurnResult = machine.handle_input(player.id, input)
		if not result.valid:
			_end_turn(events)
			return
		_resolve_press(player, result, events)


# ---------------------------------------------------------------- tiện ích

func _fail(message: String) -> Array[GameEvent]:
	last_error = message
	var none: Array[GameEvent] = []
	return none


func _slot(player_id: int) -> DraftSlot:
	var v: Variant = _drafts.get(player_id)
	if v is DraftSlot:
		var slot: DraftSlot = v
		return slot
	return null


func _int(key: String, fallback: int) -> int:
	return Ser.get_int(match_state.settings, key, fallback)


func _status_entry(player: PlayerState, id: StringName) -> Dictionary:
	for e: Dictionary in player.effects:
		if Ser.get_string(e, "id") == String(id):
			return e
	return {}


static func _to_int(v: Variant, fallback: int) -> int:
	if v is int:
		var i: int = v
		return i
	if v is float:
		var f: float = v
		return int(f)
	return fallback
