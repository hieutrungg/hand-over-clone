class_name PauseMenu
extends Control
## Menu tạm dừng (Esc): tiếp tục, âm lượng, ngôn ngữ, hướng dẫn luật, rời ván.

signal resume_pressed
signal leave_pressed
signal language_pressed

var _title: Label
var _volume_label: Label
var _slider: HSlider
var _help: RichTextLabel
var _resume: Button
var _language: Button
var _leave: Button
var _machine_id: String = "jaw"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.custom_minimum_size = Vector2(560, 0)
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 38)
	_title.add_theme_font_override("font", UiStyle.serif())
	_title.add_theme_color_override("font_color", UiStyle.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_help = RichTextLabel.new()
	_help.bbcode_enabled = true
	_help.fit_content = true
	_help.scroll_active = false
	column.add_child(_help)
	_volume_label = Label.new()
	column.add_child(_volume_label)
	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 1.0
	_slider.step = 0.05
	_slider.value = GameSettings.volume()
	_slider.value_changed.connect(_on_volume)
	column.add_child(_slider)
	_resume = _button(column, func() -> void: resume_pressed.emit())
	_language = _button(column, func() -> void: language_pressed.emit())
	_leave = _button(column, func() -> void: leave_pressed.emit())
	visible = false
	retranslate()


func _button(parent: Control, handler: Callable) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 46)
	UiStyle.paint(b, UiStyle.INK, UiStyle.BRASS)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b


func _on_volume(value: float) -> void:
	GameSettings.set_volume(value)
	_volume_label.text = EventText.t("PAUSE_VOLUME") % roundi(value * 100.0)


func open(machine_id: String) -> void:
	_machine_id = machine_id
	_slider.value = GameSettings.volume()
	visible = true
	retranslate()


func close() -> void:
	visible = false
	GameSettings.save()


func retranslate() -> void:
	_title.text = EventText.t("PAUSE_TITLE")
	_resume.text = EventText.t("PAUSE_RESUME")
	_language.text = EventText.t("PAUSE_LANGUAGE")
	_leave.text = EventText.t("PAUSE_LEAVE")
	_volume_label.text = EventText.t("PAUSE_VOLUME") % roundi(_slider.value * 100.0)
	var machine_key: String = "HELP_" + _machine_id.to_upper()
	_help.text = "%s\n\n[b]%s[/b]\n%s" % [EventText.t("HELP_GENERAL"), EventText.t("MACHINE_" + _machine_id.to_upper()), EventText.t(machine_key)]
