class_name Hud
extends CanvasLayer
## Giao diện trong ván: banner lượt, đồng hồ, log màu, mạng/thẻ mọi người, tay bài, gợi ý phím.

signal card_pressed(card_id: StringName)

const MAX_LOG_LINES: int = 60
const HAND_CARD: Vector2 = Vector2(140, 178)
## Dưới chừng này giây thì thanh giờ chuyển đỏ.
const HURRY_SECONDS: float = 8.0

var registry: CardRegistry

var _banner: Label
var _timer_label: Label
var _log: RichTextLabel
var _info: Label
var _players: VBoxContainer
var _timer_bar: ProgressBar
var _turn_seconds: float = 0.0
var _players_signature: String = ""
var _hand_box: HBoxContainer
var _hand_title: Label
var _prompt: Label
var _keys: Label
var _log_lines: Array[String] = []
var _hand_signature: String = ""


func _ready() -> void:
	_build()


func _build() -> void:
	# Giữa trên: lượt của ai, giờ còn lại, việc cần làm.
	var top: VBoxContainer = VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 6
	top.custom_minimum_size = Vector2(500, 0)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 0)
	add_child(top)
	_banner = _label(32, UiStyle.GOLD)
	_banner.add_theme_font_override("font", UiStyle.serif())
	top.add_child(_banner)
	_timer_label = _label(15, UiStyle.CREAM)
	top.add_child(_timer_label)
	_timer_bar = ProgressBar.new()
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(260, 6)
	_timer_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: String in ["background", "fill"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = UiStyle.INK if part == "background" else Color.WHITE
		style.set_corner_radius_all(3)
		_timer_bar.add_theme_stylebox_override(part, style)
	top.add_child(_timer_bar)
	_prompt = _label(17, Color(1, 0.72, 0.52))
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_prompt)

	# Góc trái trên: người chơi. Góc phải trên: vòng và máy.
	_players = VBoxContainer.new()
	_players.add_theme_constant_override("separation", 1)
	_players.custom_minimum_size = Vector2(230, 0)
	var players_panel: PanelContainer = UiStyle.panel(_players)
	players_panel.position = Vector2(12, 12)
	add_child(players_panel)
	_info = _label(15, UiStyle.CREAM)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Bọc trong container để khung co lại được mà vẫn bám mép phải.
	var corner: VBoxContainer = VBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_top = 12
	corner.offset_right = -12
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	var info_panel: PanelContainer = UiStyle.panel(_info)
	info_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	corner.add_child(info_panel)

	# Góc trái dưới: nhật ký.
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(330, 120)
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_font_size_override("bold_font_size", 14)
	var log_panel: PanelContainer = UiStyle.panel(_log, Color(UiStyle.INK, 0.6))
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_panel.offset_left = 12
	log_panel.offset_bottom = -34
	add_child(log_panel)

	# Góc phải dưới: tay bài, để lộ hai bàn tay ở giữa.
	var hand_area: VBoxContainer = VBoxContainer.new()
	hand_area.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hand_area.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hand_area.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hand_area.offset_right = -14
	hand_area.offset_bottom = -34
	hand_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_area)
	_hand_title = _label(15, UiStyle.CREAM)
	hand_area.add_child(_hand_title)
	_hand_box = HBoxContainer.new()
	_hand_box.alignment = BoxContainer.ALIGNMENT_END
	_hand_box.add_theme_constant_override("separation", 8)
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


## Gọi lại khi đổi ngôn ngữ.
func retranslate() -> void:
	if _keys != null:
		_keys.text = EventText.t("HUD_KEYS")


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
	_timer_bar.visible = seconds > 0.0
	if seconds <= 0.0:
		_timer_label.text = ""
		return
	var line: String = EventText.t("HUD_TURN_ENDS_IN") % ceili(seconds)
	if cranking:
		line += "   " + EventText.t("HUD_CRANKS") % [presses_done, presses_required]
	elif presses_required > 1:
		line += "   " + EventText.t("HUD_PRESSES") % [presses_done, presses_required]
	_timer_label.text = line
	_timer_bar.max_value = maxf(_turn_seconds, seconds)
	_timer_bar.value = seconds
	_timer_bar.modulate = Color(1.0, 0.25, 0.18) if seconds <= HURRY_SECONDS else UiStyle.GOLD


## Vẽ lại mọi thứ từ GameView của người chơi này.
func refresh(view: GameView) -> void:
	_turn_seconds = view.turn_seconds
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

	_refresh_players(view)
	_refresh_prompt(view)
	_refresh_hand(view)


## Mỗi người một dòng: tên, tim (mạng), số thẻ, hiệu ứng.
func _refresh_players(view: GameView) -> void:
	var active: int = view.active_player if view.phase == RuleEngine.Phase.TURN else -1
	var signature: String = "%s|%d|%s" % [view.players, active, TranslationServer.get_locale()]
	if signature == _players_signature:
		return
	_players_signature = signature
	for child: Node in _players.get_children():
		_players.remove_child(child)
		child.queue_free()
	for p: Dictionary in view.players:
		_players.add_child(_player_row(p, view.my_id, active))
	# Khung nằm ngoài container không tự co khi nội dung ngắn lại.
	var holder: PanelContainer = _players.get_parent() as PanelContainer
	holder.reset_size()


func _player_row(p: Dictionary, my_id: int, active: int) -> HBoxContainer:
	var id: int = Ser.get_int(p, "id", -1)
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = _label(15, UiStyle.GOLD if id == active else UiStyle.CREAM)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.custom_minimum_size = Vector2(120, 0)
	label.text = Ser.get_string(p, "name")
	if id == my_id:
		label.text += " (%s)" % EventText.t("HUD_YOU")
	row.add_child(label)
	if not Ser.get_bool(p, "alive"):
		label.text += " (%s)" % EventText.t("HUD_GHOST")
		row.modulate.a = 0.5
		return row
	var lives: int = Ser.get_int(p, "lives")
	for k: int in lives + Ser.get_int(p, "hands_lost"):
		row.add_child(CardIcon.create("heal", 14.0, Color(0.9, 0.16, 0.12) if k < lives else Color(0.3, 0.24, 0.22)))
	var cards: CardIcon = CardIcon.create("cards", 17.0, Color(0.75, 0.66, 0.5))
	row.add_child(cards)
	var count: Label = _label(15, UiStyle.CREAM)
	count.text = str(Ser.get_int(p, "card_count"))
	row.add_child(count)
	var tags: Array[String] = []
	for status: Variant in Ser.get_array(p, "effects"):
		tags.append(EventText.status_name(str(status)))
	if not tags.is_empty():
		var effects: Label = _label(13, Color(1, 0.6, 0.48))
		effects.text = ", ".join(tags.slice(0, 2)) + (" +%d" % (tags.size() - 2) if tags.size() > 2 else "")
		row.add_child(effects)
	return row


func _refresh_prompt(view: GameView) -> void:
	var urgent: bool = not view.is_ghost() and view.infant_target == view.my_id
	_prompt.add_theme_font_size_override("font_size", 30 if urgent else 17)
	_prompt.add_theme_color_override("font_color", Color(1, 0.25, 0.18) if urgent else Color(1, 0.72, 0.52))
	if view.is_ghost():
		var base: String = EventText.t("HUD_GHOST_PROMPT") % view.whispers_left if view.whispers_left > 0 else EventText.t("HUD_GHOST_WATCH")
		var pick: String = view.player_name(view.my_bet) if view.my_bet >= 0 else EventText.t("WORD_NONE")
		_prompt.text = "%s\n%s" % [base, EventText.t("HUD_GHOST_BET") % pick]
		return
	if urgent:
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
		_prompt.text = hint if notes.is_empty() else "%s\n%s" % [hint, "  ".join(notes)]
		return
	_prompt.text = ""


func _refresh_hand(view: GameView) -> void:
	_hand_title.text = EventText.t("HUD_YOUR_HAND" if view.playable.is_empty() else "HUD_PLAY_CARDS_HINT")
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
	var card: CardButton = CardButton.create(registry, id, HAND_CARD)
	# Thẻ chưa dùng được chỉ mờ đi; bấm vào vẫn báo lý do. Không giữ focus để phím mũi tên/Space luôn thuộc về máy.
	card.modulate = Color.WHITE if enabled else Color(0.6, 0.6, 0.6, 0.8)
	card.focus_mode = Control.FOCUS_NONE
	card.pressed.connect(func() -> void: card_pressed.emit(id))
	return card


func hand_button_count() -> int:
	var n: int = 0
	for child: Node in _hand_box.get_children():
		if child is Button:
			n += 1
	return n
