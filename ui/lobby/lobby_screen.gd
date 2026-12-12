class_name LobbyScreen
extends Control
## Phòng chờ: danh sách người chơi, READY, bắt đầu (chỉ host), rời phòng.

signal ready_changed(ready: bool)
signal start_pressed
signal leave_pressed
signal machine_chosen(machine_id: String)
signal difficulty_chosen(level: String)

const MACHINES: Array[String] = ["jaw", "box", "wire", "doll", "rotate"]
const LEVELS: Array[String] = ["relaxed", "normal", "hard", "extreme"]

var client: NetClient = null

var _title: Label
var _code: Label
var _list: RichTextLabel
var _hint: Label
var _ready_btn: Button
var _start: Button
var _machine_btn: Button
var _difficulty_btn: Button
var _leave: Button
var _is_ready: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.05, 0.035, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 34)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_code = Label.new()
	_code.add_theme_font_size_override("font_size", 28)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_code)
	_list = RichTextLabel.new()
	_list.bbcode_enabled = true
	_list.fit_content = true
	_list.custom_minimum_size = Vector2(0, 160)
	column.add_child(_list)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_color", Color(1, 0.7, 0.5))
	column.add_child(_hint)
	_machine_btn = _button(column, _on_machine)
	_difficulty_btn = _button(column, _on_difficulty)
	_ready_btn = _button(column, _on_ready)
	_start = _button(column, func() -> void: start_pressed.emit())
	_leave = _button(column, func() -> void: leave_pressed.emit())


func _button(parent: Control, handler: Callable) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 48)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b


func bind(p_client: NetClient) -> void:
	client = p_client
	_is_ready = false
	client.lobby_changed.connect(refresh)
	client.error_received.connect(func(code: String) -> void: _hint.text = EventText.error_text(code))
	refresh()


func _on_difficulty() -> void:
	if client == null or not client.is_host:
		return
	difficulty_chosen.emit(LEVELS[(LEVELS.find(client.lobby_difficulty) + 1) % LEVELS.size()])


func _on_machine() -> void:
	if client == null or not client.is_host:
		return
	var next: String = MACHINES[(MACHINES.find(client.lobby_machine) + 1) % MACHINES.size()]
	machine_chosen.emit(next)


func _on_ready() -> void:
	_is_ready = not _is_ready
	ready_changed.emit(_is_ready)
	refresh()


func refresh() -> void:
	if client == null:
		return
	_title.text = EventText.t("UI_LOBBY_TITLE") % [client.lobby.size(), client.max_players]
	_code.text = EventText.t("UI_ROOM_CODE") % client.room_code if not client.room_code.is_empty() else EventText.t("MSG_CONNECTING")
	var lines: PackedStringArray = PackedStringArray()
	for m: Dictionary in client.lobby:
		var tags: String = ""
		if Ser.get_bool(m, "host"):
			tags += " [color=#e0b060](%s)[/color]" % EventText.t("UI_HOST_TAG")
		if Ser.get_bool(m, "ready"):
			tags += " [color=#70d070](%s)[/color]" % EventText.t("UI_READY_TAG")
		lines.append("%s%s" % [Ser.get_string(m, "name"), tags])
	_list.text = "\n".join(lines)
	_machine_btn.text = EventText.t("UI_MACHINE") % EventText.t("MACHINE_" + client.lobby_machine.to_upper())
	_machine_btn.disabled = not client.is_host
	_difficulty_btn.text = EventText.t("UI_DIFFICULTY") % EventText.t("LEVEL_" + client.lobby_difficulty.to_upper())
	_difficulty_btn.disabled = not client.is_host
	_ready_btn.visible = not client.is_host
	_ready_btn.text = EventText.t("UI_NOT_READY") if _is_ready else EventText.t("UI_READY")
	_start.visible = client.is_host
	_start.text = EventText.t("UI_START_MATCH")
	_leave.text = EventText.t("UI_LEAVE")
	if _hint.text.is_empty():
		_hint.text = EventText.t("MSG_LOBBY_WAITING")
