class_name DraftScreen
extends Control
## Màn chọn thẻ: KEEP/REPLACE (nếu còn thẻ), rồi chọn `need` trong các thẻ gợi ý, bấm CONFIRM, rồi chờ người khác.

signal choice_made(choice: String)
signal picked(indices: Array)

var registry: CardRegistry

var _dim: ColorRect
var _title: Label
var _sub: Label
var _cards_row: HBoxContainer
var _confirm: Button
var _toggles: Array[Button] = []
## Chỉ số thẻ đang chọn, theo thứ tự bấm.
var _order: Array[int] = []
var _need: int = 0
var _mode: String = "hidden"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.add_theme_constant_override("separation", 16)
	add_child(column)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 36)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 18)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_sub)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 12)
	column.add_child(_cards_row)

	_confirm = Button.new()
	_confirm.custom_minimum_size = Vector2(220, 52)
	_confirm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_confirm.pressed.connect(_on_confirm)
	column.add_child(_confirm)
	visible = false


func mode() -> String:
	return _mode


func hide_all() -> void:
	_mode = "hidden"
	visible = false


## Bước KEEP/REPLACE: hiện các thẻ đang giữ và hai nút lựa chọn.
func show_choice(hand: Array[StringName]) -> void:
	_mode = "choice"
	_clear()
	visible = true
	_title.text = EventText.t("UI_KEEP_REPLACE_TITLE")
	_sub.text = ""
	_confirm.visible = false
	for id: StringName in hand:
		_cards_row.add_child(_card_view(id, false))
	_cards_row.add_child(VSeparator.new())
	_cards_row.add_child(_choice_button("UI_KEEP", "UI_KEEP_DESC", "KEEP"))
	_cards_row.add_child(_choice_button("UI_REPLACE", "UI_REPLACE_DESC", "REPLACE"))


## Bước chọn thẻ: `offered` là các thẻ gợi ý, chọn đúng `need` thẻ.
func show_pick(offered: Array[StringName], need: int) -> void:
	_mode = "pick"
	_clear()
	visible = true
	_need = need
	_sub.text = ""
	_confirm.visible = true
	_confirm.text = EventText.t("UI_CONFIRM")
	for id: StringName in offered:
		var toggle: Button = _card_view(id, true)
		toggle.toggled.connect(_on_card_toggled.bind(_toggles.size()))
		_toggles.append(toggle)
		_cards_row.add_child(toggle)
	_update_confirm()


func show_waiting() -> void:
	_mode = "waiting"
	_clear()
	visible = true
	_title.text = EventText.t("HUD_WAIT")
	_sub.text = ""
	_confirm.visible = false


## Giây còn lại trước khi máy tự chọn; <= 0 thì ẩn (không giới hạn).
func set_timer(seconds: float) -> void:
	_sub.text = EventText.t("UI_DRAFT_TIMER") % ceili(seconds) if seconds > 0.0 else ""


func selected_indices() -> Array[int]:
	var result: Array[int] = []
	for i: int in _toggles.size():
		if _toggles[i].button_pressed:
			result.append(i)
	return result


## Chọn thẻ thứ `index` (dùng cho test).
func toggle_card(index: int) -> void:
	if index >= 0 and index < _toggles.size():
		_toggles[index].button_pressed = not _toggles[index].button_pressed


func confirm() -> void:
	_on_confirm()


func confirm_enabled() -> bool:
	return _confirm.visible and not _confirm.disabled


func _clear() -> void:
	_toggles.clear()
	_order.clear()
	for child: Node in _cards_row.get_children():
		_cards_row.remove_child(child)
		child.queue_free()


func _on_card_toggled(on: bool, index: int) -> void:
	_order.erase(index)
	if on:
		_order.append(index)
	if _order.size() > _need:
		# Quá số lượng: thẻ vừa bấm thay cho thẻ chọn sớm nhất.
		var oldest: int = _order.pop_front()
		_toggles[oldest].set_pressed_no_signal(false)
	_update_confirm()


func _update_confirm() -> void:
	var chosen: Array[int] = selected_indices()
	_title.text = EventText.t("UI_DRAFT_TITLE") % [chosen.size(), _need]
	_confirm.disabled = chosen.size() != _need


func _on_confirm() -> void:
	if _mode != "pick" or _confirm.disabled:
		return
	var chosen: Array[int] = selected_indices()
	_confirm.disabled = true
	picked.emit(chosen)


func _choice_button(label_key: String, desc_key: String, choice: String) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(190, 130)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = "%s\n%s" % [EventText.t(label_key), EventText.t(desc_key)]
	b.pressed.connect(func() -> void: choice_made.emit(choice))
	return b


func _card_view(id: StringName, selectable: bool) -> Button:
	var def: CardDef = registry.get_def(id) if registry != null else null
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(190, 210)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.toggle_mode = selectable
	b.focus_mode = Control.FOCUS_ALL if selectable else Control.FOCUS_NONE
	if not selectable:
		b.disabled = true
	if def == null:
		b.text = String(id)
		return b
	b.text = "%s\n\n%s" % [EventText.t(def.name_key), EventText.t(def.desc_key)]
	var color: Color = Color.html(EventText.group_color(def.group))
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", color)
	b.add_theme_font_size_override("font_size", 15)
	return b
