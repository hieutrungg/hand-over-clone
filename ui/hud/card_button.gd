class_name CardButton
extends Button
## Một lá bài giấy ngà: biểu tượng trên nền màu nhóm, tên và tác dụng. Dùng cho tay bài và màn chọn thẻ.

const PAPER: Color = Color(0.87, 0.8, 0.66)
const TEXT: Color = Color(0.13, 0.08, 0.05)


static func create(registry: CardRegistry, id: StringName, card_size: Vector2, selectable: bool = false) -> CardButton:
	var card: CardButton = CardButton.new()
	card._build(registry, id, card_size, selectable)
	return card


func _build(registry: CardRegistry, id: StringName, card_size: Vector2, selectable: bool) -> void:
	var def: CardDef = registry.get_def(id) if registry != null else null
	var accent: Color = Color.html(EventText.group_color(def.group if def != null else "")).darkened(0.45)
	var title: String = EventText.t(def.name_key) if def != null else String(id)
	var details: String = EventText.t(def.desc_key) if def != null else ""
	custom_minimum_size = card_size
	toggle_mode = selectable
	tooltip_text = "%s: %s" % [title, details]
	pivot_offset = Vector2(card_size.x * 0.5, card_size.y)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		var chosen: bool = selectable and state.contains("pressed")
		style.bg_color = PAPER.lightened(0.25) if state == "hover" or chosen else PAPER
		style.border_color = UiStyle.GOLD if chosen or state == "focus" else accent.darkened(0.35)
		style.set_border_width_all(6 if chosen else 3)
		style.set_corner_radius_all(8)
		style.draw_center = state != "focus"
		style.shadow_color = Color(0, 0, 0, 0.45) if state != "focus" else Color(0, 0, 0, 0)
		style.shadow_size = 5
		add_theme_stylebox_override(state, style)
	mouse_entered.connect(_grow.bind(1.06))
	mouse_exited.connect(_grow.bind(1.0))

	var scale_up: float = card_size.x / 140.0
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", roundi(4.0 * scale_up))
	add_child(column)
	var badge: PanelContainer = UiStyle.panel(CardIcon.create(String(id), 38.0 * scale_up, UiStyle.CREAM), accent)
	column.add_child(badge)
	var name_label: Label = _text(title, roundi(16.0 * scale_up), accent.darkened(0.45))
	name_label.add_theme_font_override("font", UiStyle.serif())
	column.add_child(name_label)
	var body: Label = _text(details, roundi(12.0 * scale_up), TEXT)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(body)


func _text(content: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = content
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", -1)
	return label


func _grow(target: float) -> void:
	if disabled:
		return
	z_index = 1 if target > 1.0 else 0
	create_tween().tween_property(self, "scale", Vector2.ONE * target, 0.08)
