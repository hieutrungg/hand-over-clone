class_name UiStyle
extends RefCounted
## Màu, khung và kiểu nút dùng chung cho mọi màn hình.

const RED: Color = Color(0.55, 0.09, 0.06, 0.95)
const INK: Color = Color(0.07, 0.045, 0.04, 0.85)
const CREAM: Color = Color(1.0, 0.94, 0.84)
const GOLD: Color = Color(1.0, 0.8, 0.3)
const BRASS: Color = Color(0.55, 0.4, 0.2, 0.7)


## Chữ có chân cho tiêu đề và tên thẻ (đủ dấu tiếng Việt).
static func serif() -> SystemFont:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Cambria", "Times New Roman", "Noto Serif", "serif"])
	font.font_weight = 700
	return font


static func paint(button: Button, fill: Color, border: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.set_corner_radius_all(3)
		style.content_margin_left = 16.0
		style.content_margin_right = 16.0
		style.set_border_width_all(2)
		style.border_color = CREAM if state == "focus" else border
		style.draw_center = state != "focus"
		style.bg_color = fill
		if state == "disabled":
			style.bg_color.a *= 0.35
		elif state != "normal":
			style.bg_color = fill.lightened(0.15) if fill.a > 0.0 else Color(1, 0.9, 0.75, 0.12)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", CREAM)


static func panel(child: Control, fill: Color = INK) -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = BRASS
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	holder.add_theme_stylebox_override("panel", style)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(child)
	return holder
