class_name WardrobeScreen
extends Control
## Chọn nhân vật kiểu cửa hàng: nhân vật đứng xoay bên trái, các món đồ bên phải. Mọi món đều miễn phí.

signal closed

const TURN_SPEED: float = 0.4
## Tay mô hình gốc dang ngang; hạ xuống cho tự nhiên.
const ARM_DROP: float = 1.25

var look: Dictionary = {}

var _stage: Node3D
var _model: Node3D = null
var _angle: float = 0.35
var _dragging: bool = false
## Khóa -> Array[Button], theo thứ tự lựa chọn.
var _buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look = Wardrobe.sanitize(GameSettings.look, 0)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.05, 0.035, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	_build_preview(row)
	_build_shop(row)
	_apply()


func _build_preview(parent: Control) -> void:
	var box: SubViewportContainer = SubViewportContainer.new()
	box.stretch = true
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 0.7
	box.gui_input.connect(_on_preview_input)
	parent.add_child(box)
	var viewport: SubViewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	box.add_child(viewport)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.075, 0.065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.85, 0.8)
	env.ambient_light_energy = 0.45
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	viewport.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0.0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	viewport.add_child(sun)
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0, 0.95, 3.6)
	camera.fov = 34.0
	viewport.add_child(camera)
	_stage = Node3D.new()
	viewport.add_child(_stage)
	MachineParts.cyl(_stage, 0.5, 0.06, Vector3(0, -0.04, 0), MachineParts.metal(MachineParts.BRASS, 0.4), -1.0, 40)


func _build_shop(parent: Control) -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	_label(column, "UI_WARDROBE", 34)
	for key: String in Wardrobe.OPTIONS:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		column.add_child(line)
		_label(line, "WARD_" + key.to_upper(), 18).custom_minimum_size = Vector2(110, 0)
		var list: Array[Button] = []
		var count: int = Wardrobe.OPTIONS[key]
		for i: int in count:
			list.append(_item(line, key, i))
		_buttons[key] = list
	_label(column, "UI_WARD_HINT", 15).modulate = Color(1, 1, 1, 0.6)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	_action(actions, "UI_WARD_SAVE", _on_save)
	_action(actions, "UI_WARD_CANCEL", func() -> void: closed.emit())


func _label(parent: Control, key: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = EventText.t(key)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _action(parent: Control, key: String, handler: Callable) -> void:
	var button: Button = Button.new()
	button.text = EventText.t(key)
	button.custom_minimum_size = Vector2(170, 48)
	button.pressed.connect(handler)
	parent.add_child(button)


## Một món: ô màu cho các hàng màu, còn lại là nút chữ. Món đang chọn có viền vàng.
func _item(parent: Control, key: String, index: int) -> Button:
	var button: Button = Button.new()
	button.pressed.connect(choose.bind(key, index))
	if key.ends_with("_color"):
		var colors: Array[Color] = Wardrobe.HAIR_COLORS if key == "hair_color" else Wardrobe.CLOTH_COLORS
		button.custom_minimum_size = Vector2(38, 38)
		button.set_meta("fill", colors[index])
	else:
		button.custom_minimum_size = Vector2(92, 46)
		button.text = EventText.t("WARD_%s_%d" % [key.to_upper(), index])
		button.set_meta("fill", Color(0.17, 0.13, 0.12))
	parent.add_child(button)
	return button


func choose(key: String, index: int) -> void:
	# Đổi giới tính thì đổi luôn kiểu tóc mặc định, nếu người chơi chưa tự chọn kiểu khác.
	if key == "body" and Ser.get_int(look, "hair") == Ser.get_int(Wardrobe.default_for(Ser.get_int(look, "body")), "hair"):
		look["hair"] = Wardrobe.default_for(index)["hair"]
	look[key] = index
	_apply()


func _apply() -> void:
	for key: String in _buttons:
		var list: Array[Button] = _buttons[key]
		for i: int in list.size():
			var fill: Color = list[i].get_meta("fill")
			var style: StyleBoxFlat = StyleBoxFlat.new()
			style.bg_color = fill
			style.set_corner_radius_all(6)
			style.set_border_width_all(3)
			style.border_color = Color(1.0, 0.8, 0.3) if i == Ser.get_int(look, key) else Color(1, 1, 1, 0.15)
			for state: String in ["normal", "hover", "pressed"]:
				list[i].add_theme_stylebox_override(state, style)
	if _model != null:
		_model.queue_free()
	_model = Wardrobe.model_for(look)
	if _model == null:
		return
	_stage.add_child(_model)
	var bones: Array[Node] = _model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty():
		return
	var skeleton: Skeleton3D = bones[0] as Skeleton3D
	Wardrobe.dress(_model, skeleton, look)
	for side: int in [-1, 1]:
		var bone: int = skeleton.find_bone("upperarm_r" if side < 0 else "upperarm_l")
		var pose: Transform3D = skeleton.get_bone_global_pose(bone)
		skeleton.set_bone_global_pose(bone, Transform3D(Basis(Vector3.BACK, -ARM_DROP * float(side)) * pose.basis, pose.origin))


func _process(delta: float) -> void:
	if not _dragging:
		_angle += delta * TURN_SPEED
	_stage.rotation.y = _angle


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.button_index == MOUSE_BUTTON_LEFT:
			_dragging = click.pressed
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event
		_angle += motion.relative.x * 0.01


func _on_save() -> void:
	GameSettings.look = look
	GameSettings.save()
	closed.emit()
