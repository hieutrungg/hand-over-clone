class_name MainMenu
extends Control
## Menu chính: chơi với bot, mở phòng, vào phòng.

signal play_bots
signal host_requested(player_name: String, port: int)
signal join_requested(player_name: String, address: String, port: int, code: String)
signal quit_requested
signal wardrobe_requested
signal machine_changed(machine_id: String)
signal difficulty_changed(level: String)

var _title: Label
var _name_edit: LineEdit
var _address_edit: LineEdit
var _code_edit: LineEdit
var _port_edit: LineEdit
var _status: Label
var _bots: Button
var _machine_btn: Button
var _difficulty_btn: Button
var _difficulty: String = "normal"
const LEVELS: Array[String] = ["relaxed", "normal", "hard", "extreme"]
const MACHINES: Array[String] = ["jaw", "box", "wire", "doll", "simon", "rotate"]
var _machine: String = "jaw"
var _wardrobe: Button
var _host: Button
var _join: Button
var _quit: Button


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
	column.custom_minimum_size = Vector2(380, 0)
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 44)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_name_edit = _field(column, "Player")
	_machine_btn = _button(column, _on_machine)
	_difficulty_btn = _button(column, _on_difficulty)
	_wardrobe = _button(column, func() -> void: wardrobe_requested.emit())
	_bots = _button(column, func() -> void: play_bots.emit())
	_host = _button(column, _on_host)
	_port_edit = _field(column, str(Net.DEFAULT_PORT))
	_address_edit = _field(column, "127.0.0.1")
	_code_edit = _field(column, "")
	_join = _button(column, _on_join)
	_quit = _button(column, func() -> void: quit_requested.emit())
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", Color(1, 0.5, 0.5))
	column.add_child(_status)
	retranslate()


func _field(parent: Control, text: String) -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.text = text
	e.custom_minimum_size = Vector2(0, 40)
	parent.add_child(e)
	return e


func _button(parent: Control, handler: Callable) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b


func retranslate() -> void:
	_title.text = EventText.t("UI_MENU_TITLE")
	_name_edit.placeholder_text = EventText.t("UI_NAME")
	_port_edit.placeholder_text = EventText.t("UI_PORT")
	_address_edit.placeholder_text = EventText.t("UI_ADDRESS")
	_code_edit.placeholder_text = EventText.t("UI_ROOM_CODE_INPUT")
	_wardrobe.text = EventText.t("UI_WARDROBE")
	_bots.text = EventText.t("UI_PLAY_BOTS")
	_machine_btn.text = EventText.t("UI_MACHINE") % EventText.t("MACHINE_" + _machine.to_upper())
	_difficulty_btn.text = EventText.t("UI_DIFFICULTY") % EventText.t("LEVEL_" + _difficulty.to_upper())
	_host.text = EventText.t("UI_HOST_ROOM")
	_join.text = EventText.t("UI_JOIN_ROOM")
	_quit.text = EventText.t("UI_QUIT")


func show_status(text: String) -> void:
	_status.text = text


func _port() -> int:
	var p: int = _port_edit.text.to_int()
	return p if p > 0 and p < 65536 else Net.DEFAULT_PORT


func _on_machine() -> void:
	_machine = MACHINES[(MACHINES.find(_machine) + 1) % MACHINES.size()]
	retranslate()
	machine_changed.emit(_machine)


func _on_difficulty() -> void:
	_difficulty = LEVELS[(LEVELS.find(_difficulty) + 1) % LEVELS.size()]
	retranslate()
	difficulty_changed.emit(_difficulty)


func set_difficulty(level: String) -> void:
	_difficulty = level if LEVELS.has(level) else "normal"
	retranslate()


func set_machine(id: String) -> void:
	_machine = id if MACHINES.has(id) else "jaw"
	retranslate()


func selected_machine() -> String:
	return _machine


func _on_host() -> void:
	host_requested.emit(_name_edit.text, _port())


func _on_join() -> void:
	join_requested.emit(_name_edit.text, _address_edit.text.strip_edges(), _port(), _code_edit.text)
