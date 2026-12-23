class_name MainMenu
extends Control
## Trang chủ: menu bên trái trên nền căn phòng 3D. Mỗi mục lớn mở một trang con ở đúng cột đó.

signal play_bots
signal host_requested(player_name: String, port: int)
signal join_requested(player_name: String, address: String, port: int, code: String)
signal quit_requested
signal wardrobe_requested
signal machine_changed(machine_id: String)
signal difficulty_changed(level: String)

const LEVELS: Array[String] = ["relaxed", "normal", "hard", "extreme"]
const MACHINES: Array[String] = ["jaw", "box", "wire", "doll", "simon", "rotate"]
const COLUMN_WIDTH: float = 400.0
const MARGIN: float = 64.0

var stage: MenuStage

var _pages: Dictionary = {}
var _page: String = ""
## Các chữ cần dịch lại khi đổi ngôn ngữ: [node, khóa].
var _texts: Array[Array] = []
var _machine: String = "jaw"
var _difficulty: String = "normal"
var _machine_btns: Dictionary = {}
var _level_btns: Dictionary = {}
var _machine_help: Label
var _name_edit: LineEdit
var _address_edit: LineEdit
var _code_edit: LineEdit
var _port_edit: LineEdit
var _volume_label: Label
var _slider: HSlider
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = MenuStage.new()
	add_child(stage)
	_add_shade()
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = MARGIN
	column.offset_right = MARGIN + COLUMN_WIDTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	_add_title(column)
	_build_main(_new_page(column, "main"))
	_build_bots(_new_page(column, "bots"))
	_build_friends(_new_page(column, "friends"))
	_build_settings(_new_page(column, "settings"))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
	column.add_child(_status)
	retranslate()
	open_page("main")


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != "main" and is_visible_in_tree():
		_go_back()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- dựng trang

## Nền tối dần về bên trái để chữ luôn đọc được trên cảnh 3D.
func _add_shade() -> void:
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(0.02, 0.012, 0.01, 0.95), Color(0.02, 0.012, 0.01, 0.85), Color(0.02, 0.012, 0.01, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	var shade: TextureRect = TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 820.0
	add_child(shade)


func _add_title(parent: Control) -> void:
	var serif: SystemFont = SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	serif.font_weight = 700
	var title: Label = Label.new()
	title.add_theme_font_override("font", serif)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.93, 0.86, 0.72))
	parent.add_child(title)
	_texts.append([title, "UI_MENU_TITLE"])


func _new_page(parent: Control, id: String) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.visible = false
	parent.add_child(page)
	_gap(page, 8.0)
	_pages[id] = page
	return page


func _build_main(page: Control) -> void:
	_button(page, "UI_PLAY_BOTS", open_page.bind("bots"), UiStyle.RED)
	_button(page, "UI_PLAY_FRIENDS", open_page.bind("friends"))
	_button(page, "UI_WARDROBE", func() -> void: wardrobe_requested.emit())
	_button(page, "UI_SETTINGS", open_page.bind("settings"))
	_button(page, "UI_QUIT", func() -> void: quit_requested.emit())


func _build_bots(page: Control) -> void:
	_heading(page, "UI_PICK_MACHINE")
	_machine_btns = _choices(page, 2, MACHINES, _on_machine)
	_machine_help = Label.new()
	_machine_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_machine_help.custom_minimum_size = Vector2(COLUMN_WIDTH, 72)
	_machine_help.modulate = Color(1, 1, 1, 0.75)
	page.add_child(_machine_help)
	_heading(page, "UI_PICK_LEVEL")
	_level_btns = _choices(page, 2, LEVELS, _on_level)
	_gap(page, 6.0)
	_button(page, "UI_START", func() -> void: play_bots.emit(), UiStyle.RED)
	_button(page, "UI_BACK", _go_back)


func _build_friends(page: Control) -> void:
	_name_edit = _field(page, "UI_NAME", "Player")
	_port_edit = _field(page, "UI_PORT", str(Net.DEFAULT_PORT))
	_heading(page, "UI_HOST_TITLE")
	_button(page, "UI_HOST_ROOM", _on_host, UiStyle.RED)
	_heading(page, "UI_JOIN_TITLE")
	_address_edit = _field(page, "UI_ADDRESS", "127.0.0.1")
	_code_edit = _field(page, "UI_ROOM_CODE_INPUT", "")
	_button(page, "UI_JOIN_ROOM", _on_join, UiStyle.RED)
	_button(page, "UI_BACK", _go_back)


func _build_settings(page: Control) -> void:
	_volume_label = Label.new()
	page.add_child(_volume_label)
	_slider = HSlider.new()
	_slider.max_value = 1.0
	_slider.step = 0.05
	_slider.value = GameSettings.volume()
	_slider.custom_minimum_size = Vector2(0, 32)
	_slider.value_changed.connect(_on_volume)
	page.add_child(_slider)
	_button(page, "PAUSE_LANGUAGE", _on_language)
	_button(page, "UI_BACK", _go_back)


func _gap(parent: Control, height: float) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	parent.add_child(gap)


func _heading(parent: Control, key: String) -> void:
	var label: Label = Label.new()
	label.add_theme_color_override("font_color", Color(0.8, 0.68, 0.5))
	parent.add_child(label)
	_texts.append([label, key])


func _field(parent: Control, key: String, text: String) -> LineEdit:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	var label: Label = Label.new()
	label.custom_minimum_size = Vector2(130, 0)
	row.add_child(label)
	_texts.append([label, key])
	var edit: LineEdit = LineEdit.new()
	edit.text = text
	edit.custom_minimum_size = Vector2(0, 40)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	return edit


func _button(parent: Control, key: String, handler: Callable, fill: Color = Color(0, 0, 0, 0)) -> Button:
	var button: Button = Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 48)
	button.add_theme_font_size_override("font_size", 21)
	UiStyle.paint(button, fill, Color(0, 0, 0, 0))
	button.pressed.connect(handler)
	parent.add_child(button)
	_texts.append([button, key])
	return button


## Lưới nút chọn một: id -> Button.
func _choices(parent: Control, columns: int, ids: Array[String], handler: Callable) -> Dictionary:
	var grid: GridContainer = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	var made: Dictionary = {}
	for id: String in ids:
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(0, 40)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(handler.bind(id))
		grid.add_child(button)
		made[id] = button
	return made


# ---------------------------------------------------------------- hiển thị

func open_page(id: String) -> void:
	_page = id
	for key: String in _pages:
		var page: Control = _pages[key]
		page.visible = key == id
	_status.text = ""
	var shown: Control = _pages[id]
	var first: Control = shown.find_next_valid_focus()
	if first != null:
		first.grab_focus()


func _go_back() -> void:
	if _page == "settings":
		GameSettings.save()
	open_page("main")


func retranslate() -> void:
	for entry: Array in _texts:
		var node: Node = entry[0]
		var key: String = entry[1]
		node.set("text", EventText.t(key))
	_volume_label.text = EventText.t("PAUSE_VOLUME") % roundi(_slider.value * 100.0)
	for id: String in _machine_btns:
		var button: Button = _machine_btns[id]
		button.text = EventText.t("UI_MACHINE_ROTATE" if id == "rotate" else "MACHINE_" + id.to_upper())
		UiStyle.paint(button, UiStyle.INK, UiStyle.GOLD if id == _machine else Color(1, 1, 1, 0.15))
	for id: String in _level_btns:
		var button: Button = _level_btns[id]
		button.text = EventText.t("LEVEL_" + id.to_upper())
		UiStyle.paint(button, UiStyle.INK, UiStyle.GOLD if id == _difficulty else Color(1, 1, 1, 0.15))
	_machine_help.text = EventText.t("HELP_" + _machine.to_upper())


## Lỗi luôn đến từ việc mở/vào phòng nên mở sẵn trang đó để thử lại.
func show_status(text: String) -> void:
	if not text.is_empty():
		open_page("friends")
	_status.text = text


func set_difficulty(level: String) -> void:
	_difficulty = level if LEVELS.has(level) else "normal"
	retranslate()


func set_machine(id: String) -> void:
	_machine = id if MACHINES.has(id) else "jaw"
	retranslate()


# ---------------------------------------------------------------- thao tác

func _on_machine(id: String) -> void:
	set_machine(id)
	machine_changed.emit(id)


func _on_level(level: String) -> void:
	set_difficulty(level)
	difficulty_changed.emit(level)


func _on_volume(value: float) -> void:
	GameSettings.set_volume(value)
	retranslate()


func _on_language() -> void:
	TranslationServer.set_locale("en" if TranslationServer.get_locale().begins_with("vi") else "vi")
	retranslate()


func _port() -> int:
	var p: int = _port_edit.text.to_int()
	return p if p > 0 and p < 65536 else Net.DEFAULT_PORT


func _on_host() -> void:
	host_requested.emit(_name_edit.text, _port())


func _on_join() -> void:
	join_requested.emit(_name_edit.text, _address_edit.text.strip_edges(), _port(), _code_edit.text)
