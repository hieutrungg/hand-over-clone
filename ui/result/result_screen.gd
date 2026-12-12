class_name ResultScreen
extends Control
## Màn kết thúc trận: người thắng, số vòng, chơi lại.

signal play_again

var _title: Label
var _winner: Label
var _rounds: Label
var _button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.add_theme_constant_override("separation", 18)
	add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 44)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_winner = Label.new()
	_winner.add_theme_font_size_override("font_size", 30)
	_winner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_winner)
	_rounds = Label.new()
	_rounds.add_theme_font_size_override("font_size", 18)
	_rounds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_rounds)
	_button = Button.new()
	_button.custom_minimum_size = Vector2(240, 56)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.pressed.connect(func() -> void: play_again.emit())
	column.add_child(_button)
	visible = false


func show_result(winner_name: String, human_won: bool, rounds: int) -> void:
	visible = true
	_title.text = EventText.t("UI_RESULT_TITLE")
	if human_won:
		_winner.text = EventText.t("UI_YOU_WIN")
	else:
		_winner.text = EventText.t("UI_YOU_LOSE") % winner_name
	_rounds.text = EventText.t("UI_ROUNDS_PLAYED") % rounds
	_button.text = EventText.t("UI_PLAY_AGAIN")


func hide_result() -> void:
	visible = false


func winner_text() -> String:
	return _winner.text


func press_play_again() -> void:
	_button.pressed.emit()


## Thông báo thay cho kết quả (ví dụ mất kết nối).
func show_message(text: String) -> void:
	visible = true
	_title.text = EventText.t("UI_RESULT_TITLE")
	_winner.text = text
	_rounds.text = ""
	_button.text = EventText.t("UI_BACK")


## Đổi chữ nút hành động (chơi lại / về phòng chờ / rời).
func set_action_text(text: String) -> void:
	_button.text = text
