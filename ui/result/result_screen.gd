class_name ResultScreen
extends Control
## Màn kết thúc trận: người thắng, số vòng, chơi lại.

signal play_again
signal countdown_finished

var _title: Label
var _winner: Label
var _rounds: Label
var _stats: Label
var _countdown: Label
var _button: Button
var _remaining: float = 0.0
var _reveal: Tween = null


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
	_title.add_theme_font_size_override("font_size", 46)
	_title.add_theme_font_override("font", UiStyle.serif())
	_title.add_theme_color_override("font_color", UiStyle.GOLD)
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
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 16)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_stats)
	_countdown = Label.new()
	_countdown.add_theme_font_size_override("font_size", 16)
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_countdown)
	_button = Button.new()
	_button.custom_minimum_size = Vector2(240, 56)
	UiStyle.paint(_button, UiStyle.RED, UiStyle.BRASS)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.pressed.connect(func() -> void: play_again.emit())
	column.add_child(_button)
	visible = false


func show_result(winner_name: String, human_won: bool, rounds: int, stats_text: String = "") -> void:
	visible = true
	_stats.text = stats_text
	_title.text = EventText.t("UI_RESULT_TITLE")
	if human_won:
		_winner.text = EventText.t("UI_YOU_WIN")
	else:
		_winner.text = EventText.t("UI_YOU_LOSE") % winner_name
	_rounds.text = EventText.t("UI_ROUNDS_PLAYED") % rounds
	_button.text = EventText.t("UI_PLAY_AGAIN")


## Chờ `delay` giây cho người thua gục xuống rồi bảng mới hiện dần; trong lúc đó nút chưa bấm được.
func reveal(delay: float) -> void:
	_end_reveal()
	modulate.a = 0.0
	_button.disabled = true
	_reveal = create_tween()
	_reveal.tween_interval(delay)
	_reveal.tween_property(self, "modulate:a", 1.0, 0.4)
	_reveal.tween_callback(_end_reveal)


func _end_reveal() -> void:
	if _reveal != null:
		_reveal.kill()
	modulate.a = 1.0
	_button.disabled = false


func hide_result() -> void:
	visible = false
	if _button != null:
		_end_reveal()
	_remaining = 0.0
	if _countdown != null:
		_countdown.text = ""


## Đếm ngược rồi phát countdown_finished đúng một lần.
func start_countdown(seconds: float) -> void:
	_remaining = seconds
	_refresh_countdown()


func _process(delta: float) -> void:
	if _remaining <= 0.0:
		return
	_remaining -= delta
	if _remaining <= 0.0:
		_remaining = 0.0
		_countdown.text = ""
		countdown_finished.emit()
		return
	_refresh_countdown()


func _refresh_countdown() -> void:
	_countdown.text = EventText.t("UI_AUTO_LOBBY") % ceili(_remaining)


func winner_text() -> String:
	return _winner.text


func press_play_again() -> void:
	_button.pressed.emit()


## Thông báo thay cho kết quả (ví dụ mất kết nối).
func show_message(text: String) -> void:
	_end_reveal()
	visible = true
	_title.text = EventText.t("UI_RESULT_TITLE")
	_winner.text = text
	_rounds.text = ""
	_stats.text = ""
	_button.text = EventText.t("UI_BACK")


## Đổi chữ nút hành động (chơi lại / về phòng chờ / rời).
func set_action_text(text: String) -> void:
	_button.text = text
