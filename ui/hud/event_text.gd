class_name EventText
extends RefCounted
## Biến GameEvent thành dòng log BBCode (qua khóa dịch). Sự kiện riêng chỉ hiện cho đúng người.

const GROUP_COLORS: Dictionary = {
	"info": "#5fd0e8",
	"defense": "#6fdc7a",
	"control": "#e8d44f",
	"attack": "#ff6b5f",
	"glove": "#f0a050",
}

const STATUS_KEYS: Dictionary = {
	"silence": "STATUS_SILENCE",
	"bound": "STATUS_BOUND",
	"trap": "STATUS_TRAP",
	"double_turn": "STATUS_DOUBLE_TURN",
	"rescue": "STATUS_RESCUE",
	"return": "STATUS_RETURN",
	"pass": "STATUS_PASS",
	"sabotage": "STATUS_SABOTAGE",
	"infant_attack": "STATUS_INFANT_ATTACK",
}

const REASON_KEYS: Dictionary = {
	"mine": "REASON_MINE",
	"trap": "REASON_TRAP",
	"timeout": "REASON_TIMEOUT",
	"gunman": "REASON_GUNMAN",
	"infant": "REASON_INFANT",
	"lives": "REASON_LIVES",
}

const ERROR_KEYS: Dictionary = {
	"silenced": "ERR_SILENCED",
	"card_limit": "ERR_CARD_LIMIT",
	"card_phase_over": "ERR_CARD_PHASE_OVER",
	"not_your_turn": "ERR_NOT_YOUR_TURN",
	"infant_pending": "ERR_INFANT_PENDING",
	"unsupported_machine": "ERR_UNSUPPORTED_MACHINE",
	"not_all_ready": "ERR_NOT_ALL_READY",
	"not_ghost": "ERR_NOT_GHOST",
	"gesture_cooldown": "ERR_GESTURE_COOLDOWN",
	"bad_gesture": "ERR_BAD_GESTURE",
	"bet_cooldown": "ERR_GESTURE_COOLDOWN",
	"no_whispers_left": "ERR_NO_WHISPERS_LEFT",
	"bad_bet_target": "ERR_BAD_BET_TARGET",
	"not_enough_players": "ERR_NOT_ENOUGH_PLAYERS",
	"bad_code": "ERR_BAD_CODE",
	"full": "ERR_FULL",
	"in_progress": "ERR_IN_PROGRESS",
	"bad_command": "ERR_BAD_COMMAND",
}


static func t(key: String) -> String:
	return String(TranslationServer.translate(StringName(key)))


static func status_name(status_id: String) -> String:
	return t(Ser.get_string(STATUS_KEYS, status_id, "ERR_GENERIC"))


static func reason_name(reason: String) -> String:
	return t(Ser.get_string(REASON_KEYS, reason, "ERR_GENERIC"))


static func error_text(code: String) -> String:
	return t(Ser.get_string(ERROR_KEYS, code, "ERR_GENERIC"))


## Màu BBCode của nhóm thẻ.
static func group_color(group: String) -> String:
	return Ser.get_string(GROUP_COLORS, group, "#ffffff")


## Tên thẻ đã dịch, tô màu theo nhóm.
static func card_name(registry: CardRegistry, card_id: String, colored: bool = true) -> String:
	var def: CardDef = registry.get_def(StringName(card_id)) if registry != null else null
	if def == null:
		return card_id
	var label: String = t(def.name_key)
	if not colored:
		return label
	return "[color=%s]%s[/color]" % [group_color(def.group), label]


## Nhắc tác dụng của thẻ ngay dưới dòng "dùng thẻ".
static func _card_note(registry: CardRegistry, card_id: String) -> String:
	var def: CardDef = registry.get_def(StringName(card_id)) if registry != null else null
	return "" if def == null else "\n   [color=#a8a8a8]%s[/color]" % t(def.desc_key)


static func _name(ctx: Dictionary, player_id: int) -> String:
	var names: Dictionary = Ser.get_dict(ctx, "names")
	return "[b]%s[/b]" % str(names.get(player_id, "?"))


static func _registry(ctx: Dictionary) -> CardRegistry:
	var v: Variant = ctx.get("registry")
	if v is CardRegistry:
		var registry: CardRegistry = v
		return registry
	return null


## ctx: {"names": {id: name}, "registry": CardRegistry, "human": int}. Trả "" nếu sự kiện không có dòng log.
static func format(e: GameEvent, ctx: Dictionary) -> String:
	if not e.is_public() and e.private_to != Ser.get_int(ctx, "human", -1):
		return ""
	var d: Dictionary = e.data
	var registry: CardRegistry = _registry(ctx)
	var who: String = _name(ctx, Ser.get_int(d, "player", -1))
	match e.type:
		GameEvent.MATCH_STARTED:
			return t("MSG_MATCH_STARTED")
		GameEvent.ROUND_STARTED:
			return t("MSG_ROUND_STARTED") % Ser.get_int(d, "round_index")
		GameEvent.TURN_STARTED:
			return t("HUD_TURN_OF") % _name(ctx, Ser.get_int(d, "player", -1))
		GameEvent.CARD_USED:
			var used: String = card_name(registry, Ser.get_string(d, "card_id"))
			if d.has("copied"):
				var copied: String = Ser.get_string(d, "copied")
				return t("MSG_CARD_USED_COPY") % [who, used, card_name(registry, copied)] + _card_note(registry, copied)
			return t("MSG_CARD_USED") % [who, used] + _card_note(registry, Ser.get_string(d, "card_id"))
		GameEvent.BUTTON_PRESSED:
			var key: String = "MSG_BUTTON_MINE" if Ser.get_string(d, "result") == "mine" else "MSG_BUTTON_SAFE"
			return t(key) % [who, Ser.get_int(d, "index") + 1]
		GameEvent.LIFE_LOST:
			return t("MSG_LIFE_LOST") % [who, Ser.get_int(d, "lives")]
		GameEvent.GESTURE:
			return t("MSG_GESTURE") % [who, gesture_name(Ser.get_int(d, "gesture"))]
		GameEvent.CRANK:
			if Ser.get_bool(d, "punched"):
				return t("MSG_CRANK_PUNCH") % who
			return ""
		GameEvent.DOLL_CAUGHT:
			return t("MSG_DOLL_CAUGHT") % who
		GameEvent.SIMON_WRONG:
			return t("MSG_SIMON_WRONG") % who
		GameEvent.SIMON_DONE:
			return t("MSG_SIMON_DONE") % [who, Ser.get_int(d, "length")]
		GameEvent.WIRE_TOUCH:
			return t("MSG_WIRE_TOUCH") % who
		GameEvent.WIRE_CHECKPOINT:
			return t("MSG_WIRE_CHECKPOINT") % who
		GameEvent.WIRE_DONE:
			return t("MSG_WIRE_DONE") % who
		GameEvent.GHOST_WHISPER:
			return t("MSG_GHOST_WHISPER") % [who, _name(ctx, Ser.get_int(d, "target", -1))]
		GameEvent.GHOST_BET:
			return t("MSG_GHOST_BET") % [who, _name(ctx, Ser.get_int(d, "target", -1))]
		GameEvent.BET_RESULT:
			return t("MSG_BET_WON" if Ser.get_bool(d, "won") else "MSG_BET_LOST") % [who, _name(ctx, Ser.get_int(d, "target", -1))]
		GameEvent.PLAYER_ELIMINATED:
			return t("MSG_ELIMINATED") % [who, reason_name(Ser.get_string(d, "reason"))]
		GameEvent.ROUND_ENDED:
			return t("MSG_ROUND_ENDED") % Ser.get_int(d, "round_index")
		GameEvent.MATCH_ENDED:
			var winner: int = Ser.get_int(d, "winner", -1)
			if winner < 0:
				return t("MSG_MATCH_DRAW")
			return t("MSG_MATCH_ENDED") % _name(ctx, winner)
		GameEvent.DIRECTION_CHANGED:
			return t("MSG_DIRECTION_CHANGED")
		GameEvent.RESCUE_USED:
			return t("MSG_RESCUE_USED") % who
		GameEvent.TRAP_TRIGGERED:
			return t("MSG_TRAP_TRIGGERED") % who
		GameEvent.TURN_TIMEOUT:
			return t("MSG_TURN_TIMEOUT") % who
		GameEvent.EVENT_CARD_RESULT:
			return _event_card(d, ctx)
		GameEvent.SCAN_RESULT:
			var word: String = t("WORD_MINE") if Ser.get_string(d, "state") == "mine" else t("WORD_SAFE")
			return t("MSG_SCAN") % [Ser.get_int(d, "index") + 1, word]
		GameEvent.HINT_RESULT:
			return t("MSG_HINT") % (Ser.get_int(d, "index") + 1)
		GameEvent.STEAL_RESULT:
			return t("MSG_STEAL") % card_name(registry, Ser.get_string(d, "card_id"))
		GameEvent.STOLEN_NOTICE:
			return t("MSG_STOLEN") % card_name(registry, Ser.get_string(d, "card_id"))
		GameEvent.DRAFT_PICKED:
			return t("MSG_DRAFT_PICKED") % who
	return ""


static func _event_card(d: Dictionary, ctx: Dictionary) -> String:
	var targets: Array = Ser.get_array(d, "targets")
	var first: int = -1
	if not targets.is_empty():
		first = Ser.get_int({"v": targets[0]}, "v", -1)
	match Ser.get_string(d, "kind"):
		"gunman":
			return t("MSG_EVENT_GUNMAN") % _name(ctx, first)
		"spiders":
			return t("MSG_EVENT_SPIDERS")
		"infant":
			return t("MSG_EVENT_INFANT") % _name(ctx, first)
	return ""


## Tên cử chỉ 1–4 đã dịch.
static func gesture_name(kind: int) -> String:
	return t("GESTURE_%d" % clampi(kind, 1, RuleEngine.GESTURE_COUNT))
