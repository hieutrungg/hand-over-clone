class_name Hud
extends CanvasLayer
## Giao diện trong ván: banner lượt, đồng hồ, log màu, mạng/thẻ mọi người, tay bài, gợi ý phím.

signal card_pressed(card_id: StringName)

const MAX_LOG_LINES: int = 60

var registry: CardRegistry

var _banner: Label
var _timer_label: Label
var _log: RichTextLabel
var _info: Label
var _players: RichTextLabel
var _hand_box: HBoxContainer
var _hand_title: Label
var _prompt: Label
var _keys: Label
var _log_lines: Array[String] = []
var _hand_signature: String = ""


func _ready() -> void:
	_build()


func _build() -> void:
	_banner = _label(34, Color(1, 0.92, 0.55))
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 10
	_banner.custom_minimum_size = Vector2(640, 48)
	add_child(_banner)

	_timer_label = _label(20, Color(1, 1, 1))
	_timer_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_timer_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_timer_label.offset_top = 58
	_timer_label.custom_minimum_size = Vector2(640, 28)
	add_child(_timer_label)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.fit_content = false
	_log.custom_minimum_size = Vector2(380, 160)
	_log.add_theme_font_size_override("normal_font_size", 15)
	_log.add_theme_font_size_override("bold_font_size", 15)
	var log_panel: PanelContainer = _panel(_log)
	log_panel.position = Vector2(12, 12)
	add_child(log_panel)

	var side: VBoxContainer = VBoxContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.offset_top = 12
	side.offset_right = -12
	add_child(side)
	_info = _label(16, Color(1, 1, 1))
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	side.add_child(_panel(_info))
	_players = RichTextLabel.new()
	_players.bbcode_enabled = true
	_players.fit_content = true
	_players.custom_minimum_size = Vector2(360, 60)
	_players.add_theme_font_size_override("normal_font_size", 15)
	_players.add_theme_font_size_override("bold_font_size", 15)
	side.add_child(_panel(_players))

	_prompt = _label(24, Color(1, 0.6, 0.4))
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.offset_bottom = -176
	_prompt.custom_minimum_size = Vector2(900, 32)
	add_child(_prompt)

	var hand_area: VBoxContainer = VBoxContainer.new()
	hand_area.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hand_area.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hand_area.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hand_area.offset_bottom = -30
	add_child(hand_area)
	_hand_title = _label(15, Color(0.85, 0.85, 0.85))
	hand_area.add_child(_hand_title)
	_hand_box = HBoxContainer.new()
	_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.add_theme_constant_override("separation", 10)
	hand_area.add_child(_hand_box)

	_keys = _label(13, Color(0.75, 0.75, 0.75))
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_keys.position = Vector2(14, 0)
	_keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_left = 14
	_keys.offset_bottom = -6
	add_child(_keys)
	retranslate()


func _label(size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _panel(child: Control) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.55)
	style.set_content_margin_all(8)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(child)
	return panel


## Gọi lại khi đổi ngôn ngữ.
func retranslate() -> void:
	if _keys != null:
		_keys.text = EventText.t("HUD_KEYS")
		_hand_title.text = EventText.t("HUD_YOUR_HAND")


func add_log(bbcode: String) -> void:
	if bbcode.is_empty():
		return
	_log_lines.append(bbcode)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.remove_at(0)
	_log.text = "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.text = ""


func set_prompt(text: String) -> void:
	_prompt.text = text


func log_text() -> String:
	return "\n".join(_log_lines)


func banner_text() -> String:
	return _banner.text


## Giây còn lại của lượt người chơi; <= 0 thì ẩn.
func set_timer(seconds: float, presses_done: int, presses_required: int, cranking: bool = false) -> void:
	if seconds <= 0.0:
		_timer_label.text = ""
		return
	var line: String = EventText.t("HUD_TURN_ENDS_IN") % ceili(seconds)
	if cranking:
		line += "   " + EventText.t("HUD_CRANKS") % [presses_done, presses_required]
	elif presses_required > 1:
		line += "   " + EventText.t("HUD_PRESSES") % [presses_done, presses_required]
	_timer_label.text = line


## Vẽ lại mọi thứ từ GameView của người chơi này.
func refresh(view: GameView) -> void:
	var in_turn: bool = view.phase == RuleEngine.Phase.TURN and not view.player(view.active_player).is_empty()
	var draft_waiting: bool = view.phase == RuleEngine.Phase.DRAFT

	if draft_waiting and view.draft_stage != RuleEngine.STAGE_DONE:
		_banner.text = ""
	elif draft_waiting:
		_banner.text = EventText.t("HUD_WAIT")
	elif in_turn and view.active_player == view.my_id:
		_banner.text = EventText.t("HUD_YOUR_TURN")
	elif in_turn:
		_banner.text = EventText.t("HUD_TURN_OF") % view.player_name(view.active_player)
	else:
		_banner.text = ""

	var direction_key: String = "HUD_DIRECTION_CW" if view.direction >= 0 else "HUD_DIRECTION_CCW"
	var last: String = EventText.t("HUD_NONE")
	if view.last_played_card != &"":
		last = EventText.card_name(registry, String(view.last_played_card), false)
	_info.text = "%s  |  %s\n%s" % [
		EventText.t("HUD_ROUND") % view.round_index,
		EventText.t(direction_key),
		EventText.t("HUD_LAST_CARD") % last,
	]

	if view.machine_id() == "box":
		_info.text += "\n" + EventText.t("HUD_PRESSURE") % [
			Ser.get_float(view.machine, "tension"),
			Ser.get_float(view.machine, "threshold"),
			Ser.get_float(view.machine, "multiplier", 1.0),
		]

	if view.machine_id() == "doll":
		_info.text += "\n" + EventText.t("HUD_DOLL") % [
			Ser.get_int(view.machine, "progress"),
			Ser.get_int(view.machine, "steps_required"),
			EventText.t("HUD_DOLL_RED" if Ser.get_string(view.machine, "phase") == "red" else "HUD_DOLL_GREEN"),
		]

	if view.machine_id() == "simon":
		_info.text += "\n" + EventText.t("HUD_SIMON") % [
			Ser.get_int(view.machine, "index"),
			Ser.get_int(view.machine, "length"),
			Ser.get_int(view.machine, "max_len"),
		]

	if view.machine_id() == "wire":
		var length: float = maxf(Ser.get_float(view.machine, "length", 1.0), 0.001)
		_info.text += "\n" + EventText.t("HUD_WIRE") % [
			100.0 * Ser.get_float(view.machine, "checkpoint") / length,
			100.0 * Ser.get_float(view.machine, "target") / length,
		]

	_players.text = _players_text(view)
	_refresh_prompt(view)
	_refresh_hand(view)


func _players_text(view: GameView) -> String:
	var lines: Array[String] = []
	for p: Dictionary in view.players:
		var id: int = Ser.get_int(p, "id", -1)
		var label: String = Ser.get_string(p, "name")
		if id == view.my_id:
			label += " (%s)" % EventText.t("HUD_YOU")
		var row: String = EventText.t("HUD_PLAYER_ROW") % [label, Ser.get_int(p, "lives"), Ser.get_int(p, "card_count")]
		var tags: Array[String] = []
		for status: Variant in Ser.get_array(p, "effects"):
			tags.append(EventText.status_name(str(status)))
		if not Ser.get_bool(p, "alive"):
			row = "[color=#888888]%s (%s)[/color]" % [row, EventText.t("HUD_GHOST")]
		elif id == view.active_player and view.phase == RuleEngine.Phase.TURN:
			row = "[color=#ffe27a][b]> %s[/b][/color]" % row
		if not tags.is_empty():
			row += "  [color=#ff9a7a][%s][/color]" % ", ".join(tags)
		lines.append(row)
	return "\n".join(lines)


func _refresh_prompt(view: GameView) -> void:
	if view.is_ghost():
		var base: String = EventText.t("HUD_GHOST_PROMPT") % view.whispers_left if view.whispers_left > 0 else EventText.t("HUD_GHOST_WATCH")
		var pick: String = view.player_name(view.my_bet) if view.my_bet >= 0 else EventText.t("WORD_NONE")
		_prompt.text = "%s\n%s" % [base, EventText.t("HUD_GHOST_BET") % pick]
		return
	if view.infant_target == view.my_id:
		_prompt.text = EventText.t("HUD_INFANT_PROMPT")
		return
	if view.is_my_turn():
		var notes: Array[String] = []
		for key: Variant in view.known.keys():
			var index: int = str(key).to_int() + 1
			var hint_key: String = "HUD_KNOWN_MINE" if str(view.known[key]) == "mine" else "HUD_KNOWN_SAFE"
			notes.append(EventText.t(hint_key) % index)
		var press_key: String = "HUD_PRESS_HINT"
		if view.machine_id() == "box":
			press_key = "HUD_CRANK_HINT"
		elif view.machine_id() == "doll":
			press_key = "HUD_DOLL_HINT"
		elif view.machine_id() == "wire":
			press_key = "HUD_WIRE_HINT"
		elif view.machine_id() == "simon":
			press_key = "HUD_SIMON_HINT"
		var hint: String = EventText.t(press_key)
		if not view.playable.is_empty():
			hint = "%s\n%s" % [EventText.t("HUD_PLAY_CARDS_HINT"), hint]
		_prompt.text = hint if notes.is_empty() else "%s\n%s" % [hint, "  ".join(notes)]
		return
	_prompt.text = ""


func _refresh_hand(view: GameView) -> void:
	var rows: Array[String] = []
	var enabled: Array[bool] = []
	for id: StringName in view.my_cards:
		rows.append(String(id))
		enabled.append(view.playable.has(id))
	var signature: String = "%s|%s|%s" % [",".join(rows), str(enabled), TranslationServer.get_locale()]
	if signature == _hand_signature:
		return
	_hand_signature = signature
	for child: Node in _hand_box.get_children():
		_hand_box.remove_child(child)
		child.queue_free()
	if view.my_cards.is_empty():
		var none: Label = _label(16, Color(0.7, 0.7, 0.7))
		none.text = EventText.t("HUD_NO_CARDS")
		_hand_box.add_child(none)
		return
	for i: int in view.my_cards.size():
		_hand_box.add_child(_card_button(view.my_cards[i], enabled[i]))



func _card_button(id: StringName, enabled: bool) -> Button:
	var def: CardDef = registry.get_def(id) if registry != null else null
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(170, 92)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Thẻ chưa dùng được chỉ mờ đi; bấm vào vẫn báo lý do. Không giữ focus để phím mũi tên/Space luôn thuộc về máy.
	b.modulate.a = 1.0 if enabled else 0.5
	b.focus_mode = Control.FOCUS_NONE
	if def == null:
		b.text = String(id)
	else:
		b.text = "%s\n%s" % [EventText.t(def.name_key), EventText.t(def.desc_key)]
		b.tooltip_text = EventText.t(def.desc_key)
		var color: Color = Color.html(EventText.group_color(def.group))
		b.add_theme_color_override("font_color", color)
		b.add_theme_color_override("font_hover_color", color.lightened(0.3))
		b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func() -> void: card_pressed.emit(id))
	return b


func hand_button_count() -> int:
	var n: int = 0
	for child: Node in _hand_box.get_children():
		if child is Button:
			n += 1
	return n
