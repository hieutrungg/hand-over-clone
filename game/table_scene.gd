class_name TableScene
extends Node3D
## Cảnh chính: bàn tròn, ghế, máy Jaw, HUD. Cảnh chỉ vẽ từ GameView và gửi lệnh; luật nằm hết trong sim/.
## Hai nguồn: chơi một mình (LocalSession, bot ở các ghế khác) hoặc chơi mạng (NetClient).
##
## Tham số dòng lệnh (sau `--`): `--auto` bot chơi thay người, `--shot=<file.png>` chụp màn hình,
## `--steps=<n>` số bước mô phỏng trước khi chụp, `--players=<2..5>`, `--seed=<n>`, `--lang=vi`.

signal exit_requested

const BOT_DELAY: float = 0.7
const BOT_DELAY_DRAFT: float = 0.15
const SEAT_COLORS: Array[Color] = [
	Color(0.8, 0.3, 0.3), Color(0.3, 0.55, 0.85), Color(0.35, 0.75, 0.4),
	Color(0.85, 0.7, 0.25), Color(0.7, 0.4, 0.8),
]
## Ghế sát mép bàn (bán kính bàn 2,45) để tay thật với tới mặt bàn.
## Bàn vừa tầm người: đứng dậy gập người thì với tới khoảng giữa máy.
const TABLE_TOP: float = 0.86
## Tay quay, vòng dây được lệch khỏi hướng người chơi tối đa chừng này (rad); quá thì máy mới xoay.
const HANDLE_SLACK: float = 0.6
const MACHINE_SCALE: Vector3 = Vector3(0.55, 0.55, 0.55)
## Máy trượt trên bàn về phía người đang chơi để họ với tới hàng nút xa.
const MACHINE_SLIDE: float = 0.22
const MY_TURN_AIM_SPEED: float = 30.0
## Đợi người cuối cùng gục xuống rồi mới hiện bảng kết quả.
const RESULT_DELAY: float = 1.8
## Mình bị loại: đầu gục xuống bàn, nằm một lúc rồi ngẩng lên làm ma.
const FAINT_DROP: Vector3 = Vector3(0, -0.5, -0.12)
const FAINT_ROLL: float = 0.75
const SEAT_RADIUS: float = 0.815
## Ghế của mình chỉ có hai tay: đưa sát máy cho mắt nhìn thấy.
const MY_SEAT_RADIUS: float = 0.79
const SEAT_SCALE: float = 0.95
const MY_SEAT_SCALE: float = 0.95
const LAMP_BASE: float = 2.2
const WIRE_SEND_INTERVAL: float = 0.04
## Mắt của người chơi (góc nhìn thứ nhất), nhổm lên một chút để thấy hết mặt máy.
const CAMERA_POS: Vector3 = Vector3(0, 1.63, 1.33)
const CAMERA_LOOK: Vector3 = Vector3(0, 1.02, 0)
const CAMERA_FOV: float = 70.0
## Chuột vượt quá phần này của nửa màn hình thì đầu quay sang bên, tối đa LOOK_YAW.
const LOOK_EDGE: float = 0.7
const LOOK_YAW: float = 0.45

var session: LocalSession
## Đặt trước khi add_child để chơi mạng (NetClient đã vào ván hoặc sắp nhận STARTED).
var remote_client: NetClient = null
var hud: Hud
var draft: DraftScreen
var result: ResultScreen
var jaw_view: JawView
var box_view: BoxView
var wire_view: WireView
var simon_view: SimonView
var pause_menu: PauseMenu
var _paused: bool = false
var doll_view: DollView
var _wire_dragging: bool = false
var _wire_goal: Vector2 = Vector2(-1.0, -1.0)
var _wire_timer: float = 0.0
## Máy chơi ("jaw" hoặc "box"); rỗng = theo balance.json.
var machine_id: String = ""
var camera: Camera3D
## Máy xoay mặt về phía người đang đến lượt để ai cũng với tới nút.
var _machine_yaw: float = 0.0
var _machine_at: Vector3 = Vector3(0, TABLE_TOP, 0)
var _machine_user: int = -1
## Hướng muốn quay đầu (-1 trái, 1 phải) và góc đang quay.
var _look: float = 0.0
var _yaw: float = 0.0
var lamp: OmniLight3D
var sfx: Sfx
## Máy khách tự chơi bằng ViewBot (chạy thử nhiều bản, không cần người).
var auto_remote: bool = false
var registry: CardRegistry
## Nếu có, bot này chơi thay người (chế độ xem bot chơi, và test).
var auto_human: BotBrain = null
var player_count: int = 4
var seed_value: int = 0

var _balance: Dictionary = {}
var _avatars: Dictionary = {}
var _avatar_ids: String = ""
var _bot_timer: float = 0.0
var _draft_key: String = ""
var _result_shown: bool = false
## Thống kê cuối trận suy ra từ sự kiện công khai nên mọi máy giống nhau: id -> {cards, lost}.
var _stats: Dictionary = {}
var _shot_path: String = ""
var _shot_steps: int = 0
var _auto_serial: int = -1
var _lamp_scale: float = 1.0
var _lamp_tween: Tween = null
var _shake: float = 0.0
var _faint: float = 0.0
var _clock: float = 0.0
var _flash: ColorRect
var _shot_fx: String = ""


func is_remote() -> bool:
	return remote_client != null


func _ready() -> void:
	_balance = _load_json("res://data/balance.json")
	registry = CardRegistry.load_file("res://data/cards.json")
	seed_value = int(Time.get_ticks_usec() % 1000000)
	_parse_args()
	_build_world()
	_build_ui()
	_build_fx()
	if is_remote():
		_attach_remote()
	else:
		start_game()
	if not _shot_path.is_empty():
		await _take_shot()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--auto":
			auto_human = BotBrain.new(BotBrain.BASIC, 7)
		elif arg.begins_with("--shot="):
			_shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--steps="):
			_shot_steps = arg.trim_prefix("--steps=").to_int()
		elif arg.begins_with("--players="):
			player_count = clampi(arg.trim_prefix("--players=").to_int(), 2, 5)
		elif arg.begins_with("--machine="):
			machine_id = arg.trim_prefix("--machine=")
		elif arg.begins_with("--fx="):
			_shot_fx = arg.trim_prefix("--fx=")
		elif arg.begins_with("--seed="):
			seed_value = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--lang="):
			TranslationServer.set_locale(arg.trim_prefix("--lang="))


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		return d
	return {}


# ---------------------------------------------------------------- dựng cảnh

func _build_world() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.03, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.3, 0.3)
	env.ambient_light_energy = 0.7
	Atmosphere.configure(env)
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	lamp = OmniLight3D.new()
	lamp.position = Vector3(0, 3.6, 0)
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = LAMP_BASE
	lamp.omni_range = 11.0
	add_child(lamp)

	Atmosphere.build_room(self)
	Atmosphere.build_dust(self)
	var table_model: Node3D = Props.load_model(Props.TABLE)
	if table_model != null:
		table_model.scale = Vector3(1.25, 0.85, 1.25)
		add_child(table_model)
	else:
		var top: MeshInstance3D = MeshInstance3D.new()
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = 0.875
		cylinder.bottom_radius = 0.875
		cylinder.height = 0.1
		top.mesh = cylinder
		top.material_override = _solid(Color(0.36, 0.24, 0.15))
		top.position = Vector3(0, 0.72, 0)
		add_child(top)
		_add_box(Vector3(0.5, 0.7, 0.5), Vector3(0, 0.35, 0), Color(0.25, 0.16, 0.1))
	_add_lanterns()
	_add_box(Vector3(0.5, 0.7, 0.5), Vector3(0, 0.35, 0), Color(0.25, 0.16, 0.1))

	jaw_view = JawView.new()
	jaw_view.position = Vector3(0, TABLE_TOP, 0)
	jaw_view.scale = MACHINE_SCALE
	add_child(jaw_view)
	jaw_view.button_clicked.connect(_on_jaw_clicked)

	box_view = BoxView.new()
	box_view.position = Vector3(0, TABLE_TOP, 0)
	box_view.scale = MACHINE_SCALE
	box_view.visible = false
	add_child(box_view)
	box_view.crank_clicked.connect(_on_crank_clicked)

	doll_view = DollView.new()
	doll_view.position = Vector3(0, TABLE_TOP, 0)
	doll_view.scale = MACHINE_SCALE
	doll_view.visible = false
	add_child(doll_view)
	doll_view.step_clicked.connect(_on_doll_step)

	simon_view = SimonView.new()
	simon_view.position = Vector3(0, TABLE_TOP, 0)
	simon_view.scale = MACHINE_SCALE
	simon_view.visible = false
	add_child(simon_view)
	simon_view.color_clicked.connect(_on_simon_color)

	wire_view = WireView.new()
	wire_view.position = Vector3(0, TABLE_TOP, 0)
	wire_view.scale = MACHINE_SCALE
	wire_view.visible = false
	add_child(wire_view)

	camera = Camera3D.new()
	camera.position = CAMERA_POS
	camera.fov = CAMERA_FOV
	add_child(camera)
	camera.look_at(CAMERA_LOOK)


## Hai đèn lồng đặt trên bàn (mô hình CC0); thiếu file thì bỏ qua.
func _add_lanterns() -> void:
	for x: float in [-1.0, 1.0]:
		var lantern: Node3D = Props.load_model(Props.LANTERN)
		if lantern == null:
			return
		lantern.position = Vector3(x, 0.0, -2.3)
		lantern.scale = Vector3(3.0, 3.0, 3.0)
		add_child(lantern)


func _add_box(size: Vector3, pos: Vector3, color: Color) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = _solid(color)
	m.position = pos
	add_child(m)


func _solid(color: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m


func _build_ui() -> void:
	hud = Hud.new()
	hud.registry = registry
	hud.card_pressed.connect(_on_card_pressed)
	add_child(hud)

	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	draft = DraftScreen.new()
	draft.registry = registry
	draft.choice_made.connect(_on_choice_made)
	draft.picked.connect(_on_picked)
	layer.add_child(draft)
	pause_menu = PauseMenu.new()
	pause_menu.resume_pressed.connect(_toggle_pause)
	pause_menu.leave_pressed.connect(func() -> void:
		_paused = false
		pause_menu.close()
		exit_requested.emit())
	pause_menu.language_pressed.connect(_toggle_language)
	layer.add_child(pause_menu)
	result = ResultScreen.new()
	result.play_again.connect(_on_play_again)
	result.countdown_finished.connect(_on_result_countdown)
	layer.add_child(result)


## Ghế của người xem ở phía camera; các ghế khác xếp vòng theo thứ tự ghế.
func _build_avatars(view: GameView) -> void:
	for child: Variant in _avatars.values():
		if child is Node:
			var node: Node = child
			node.queue_free()
	_avatars.clear()
	var count: int = view.players.size()
	var my_seat: int = Ser.get_int(view.player(view.my_id), "seat")
	for p: Dictionary in view.players:
		var seat: int = Ser.get_int(p, "seat")
		var angle: float = TAU * float(posmod(seat - my_seat, count)) / float(count)
		var id: int = Ser.get_int(p, "id", -1)
		var mine: bool = id == view.my_id
		var radius: float = MY_SEAT_RADIUS if mine else SEAT_RADIUS
		var size: float = MY_SEAT_SCALE if mine else SEAT_SCALE
		var pos: Vector3 = Vector3(-sin(angle) * radius, Avatar.HAND_REST_Y * (SEAT_SCALE - size), cos(angle) * radius)
		var avatar: Avatar = Avatar.new()
		avatar.position = pos
		avatar.scale = Vector3.ONE * size
		avatar.rotation.y = atan2(pos.x, pos.z)
		add_child(avatar)
		avatar.build(Ser.get_string(p, "name"), SEAT_COLORS[seat % SEAT_COLORS.size()], not mine, _look_for(id, seat, mine))
		_avatars[id] = avatar


## Chơi mạng: ngoại hình host gửi ở phòng chờ (thứ tự thành viên = mã người chơi). Chơi một mình: của mình, bot mặc định.
func _look_for(id: int, seat: int, mine: bool) -> Dictionary:
	if is_remote():
		var known: bool = id >= 0 and id < remote_client.lobby.size()
		return Wardrobe.sanitize(Ser.get_dict(remote_client.lobby[id], "look") if known else {}, seat)
	return Wardrobe.sanitize(GameSettings.look if mine else {}, seat)


# ---------------------------------------------------------------- nguồn dữ liệu

func _view() -> GameView:
	if is_remote():
		return remote_client.view
	if session != null:
		return session.view()
	return null


func _my_id() -> int:
	return remote_client.my_id if is_remote() else session.human_id


## Chơi một mình: tạo ván mới với (player_count - 1) bot.
func start_game() -> void:
	remote_client = null
	var settings: Dictionary = _balance.duplicate(true)
	if not machine_id.is_empty():
		settings["machine"] = machine_id
	session = LocalSession.create(settings, "You", player_count - 1, seed_value, registry)
	assert(session != null, "không tạo được ván")
	_reset_views()
	seed_value += 1
	_handle(session.start())


func _attach_remote() -> void:
	remote_client.events_received.connect(_on_remote_events)
	remote_client.view_changed.connect(_on_remote_view)
	remote_client.error_received.connect(_on_remote_error)
	remote_client.closed.connect(_on_remote_closed)
	_reset_views()
	if remote_client.view != null:
		_refresh()


func _reset_views() -> void:
	hud.clear_log()
	result.hide_result()
	draft.hide_all()
	_result_shown = false
	_stats.clear()
	_draft_key = ""
	_avatar_ids = ""
	_bot_timer = 0.0


func _on_remote_events(events: Array[GameEvent]) -> void:
	_play_effects(events)
	var view: GameView = _view()
	var ctx: Dictionary = {"names": view.names() if view != null else {}, "registry": registry, "human": _my_id()}
	for e: GameEvent in events:
		hud.add_log(EventText.format(e, ctx))


func _on_remote_view() -> void:
	_refresh()
	_auto_play_remote()


func _on_remote_error(code: String) -> void:
	_show_error(code)


func _show_error(code: String) -> void:
	hud.add_log("[color=#ff8080]%s[/color]" % EventText.error_text(code))
	hud.set_prompt(EventText.error_text(code))


func _on_remote_closed(_reason: String) -> void:
	hud.add_log("[color=#ff8080]%s[/color]" % EventText.t("MSG_CONNECTION_LOST"))
	hud.set_prompt(EventText.t("MSG_CONNECTION_LOST"))
	var view: GameView = _view()
	if view == null or not view.is_over():
		_result_shown = true
		result.show_message(EventText.t("MSG_CONNECTION_LOST"))


# ---------------------------------------------------------------- nhịp chơi một mình

## Một nhịp mô phỏng; `_process` gọi mỗi khung hình, test gọi thẳng với dt lớn. Chỉ dùng khi chơi một mình.
func advance(dt: float) -> void:
	if is_remote() or session == null or session.is_over():
		return
	_handle(session.tick(dt))
	_bot_timer += dt
	var delay: float = BOT_DELAY_DRAFT if session.engine.phase == RuleEngine.Phase.DRAFT else BOT_DELAY
	if _bot_timer >= delay and not session.is_over():
		_bot_timer = 0.0
		if session.human_must_act():
			if auto_human != null:
				var command: Dictionary = auto_human.command_for(session.engine, session.human_id)
				if not command.is_empty():
					_handle(session.submit(command))
		else:
			_handle(session.step_bot())
	_update_timer()


func _process(delta: float) -> void:
	_animate_atmosphere(delta)
	_drive_wire(delta)
	if not _shot_path.is_empty():
		return
	if is_remote():
		_update_timer()
		if auto_remote:
			_auto_play_remote()
	elif not _paused:
		advance(delta)


func _handle(events: Array[GameEvent]) -> void:
	_play_effects(events)
	var ctx: Dictionary = {"names": session.names(), "registry": registry, "human": session.human_id}
	for e: GameEvent in events:
		hud.add_log(EventText.format(e, ctx))
	_refresh()


# ---------------------------------------------------------------- vẽ lại

func _refresh() -> void:
	var view: GameView = _view()
	if view == null:
		return
	hud.refresh(view)
	_sync_machine(view)
	_sync_avatars(view)
	_refresh_draft(view)
	if view.is_over() and not _result_shown:
		_show_result(view)


func _sync_machine(view: GameView) -> void:
	var id: String = view.machine_id()
	box_view.visible = id == "box"
	wire_view.visible = id == "wire"
	doll_view.visible = id == "doll"
	simon_view.visible = id == "simon"
	if id == "box" or id == "wire" or id == "doll" or id == "simon":
		jaw_view.clear()
		if id == "box":
			box_view.apply_view(view.machine)
		elif id == "wire":
			wire_view.apply_view(view.machine)
		elif id == "simon":
			simon_view.apply_view(view.machine)
		else:
			doll_view.apply_view(view.machine)
		return
	jaw_view.visible = true
	var rows: int = Ser.get_int(view.machine, "rows")
	var cols: int = Ser.get_int(view.machine, "cols")
	if rows > 0 and cols > 0 and (jaw_view.rows != rows or jaw_view.cols != cols):
		jaw_view.build(rows, cols)
	if jaw_view.button_count() > 0:
		jaw_view.refresh(view.machine, view.known)


func _sync_avatars(view: GameView) -> void:
	var ids: PackedStringArray = PackedStringArray()
	for p: Dictionary in view.players:
		ids.append("%d:%d" % [Ser.get_int(p, "id", -1), Ser.get_int(p, "seat")])
	var key: String = ",".join(ids)
	if key != _avatar_ids:
		_avatar_ids = key
		_build_avatars(view)
	for p: Dictionary in view.players:
		var id: int = Ser.get_int(p, "id", -1)
		var v: Variant = _avatars.get(id)
		if v is Avatar:
			var avatar: Avatar = v
			var active: bool = id == view.active_player and view.phase == RuleEngine.Phase.TURN
			if active and id != _machine_user:
				_machine_user = id
				_aim_machine(avatar.rotation.y, id == view.my_id)
				if id == view.my_id:
					for other: Avatar in _avatars.values():
						if other != avatar:
							other.let_go()
			avatar.apply_state(Ser.get_string(p, "name"), Ser.get_int(p, "hands_lost"), Ser.get_bool(p, "alive"), active)


func _aim_machine(seat_yaw: float, mine: bool) -> void:
	_machine_yaw = 0.0 if mine else _yaw_for(seat_yaw)
	_machine_at = Vector3(0, TABLE_TOP, 0)
	if not mine:
		_machine_at += Vector3(sin(seat_yaw), 0, cos(seat_yaw)) * MACHINE_SLIDE


## Góc xoay máy cho người ngồi ở hướng `seat_yaw`. Máy mìn, con rối quay hẳn về họ; Box, Wire xoay từ góc `from`
## vừa đủ cho tay cầm vào tầm với để bạn còn thấy mặt trước; Simon đứng yên cho dễ nhớ màu.
func _yaw_for(seat_yaw: float, from: float = 0.0) -> float:
	if doll_view.visible or not (simon_view.visible or box_view.visible or wire_view.visible):
		return seat_yaw
	if simon_view.visible:
		return 0.0
	var view: Node3D = box_view if box_view.visible else wire_view
	var handle: Node3D = box_view.handle_node() if box_view.visible else wire_view.handle_node()
	if handle == null:
		return 0.0
	var grip: Vector3 = view.to_local(handle.global_position)
	var off: float = wrapf(seat_yaw - atan2(grip.x, grip.z) - from, -PI, PI)
	return from + off - clampf(off, -HANDLE_SLACK, HANDLE_SLACK)


func _refresh_draft(view: GameView) -> void:
	if view.phase != RuleEngine.Phase.DRAFT or auto_human != null or auto_remote:
		draft.hide_all()
		_draft_key = ""
		return
	var offered_names: PackedStringArray = PackedStringArray()
	for id: StringName in view.draft_offered:
		offered_names.append(String(id))
	var key: String = "%s|%s|%d|%s" % [view.draft_stage, ",".join(offered_names), view.my_cards.size(), TranslationServer.get_locale()]
	if key == _draft_key:
		return
	_draft_key = key
	match view.draft_stage:
		RuleEngine.STAGE_CHOICE:
			draft.show_choice(view.my_cards)
		RuleEngine.STAGE_PICK:
			draft.show_pick(view.draft_offered, view.draft_need)
		_:
			draft.show_waiting()


func _update_timer() -> void:
	var view: GameView = _view()
	if view == null:
		return
	var seconds: float = 0.0
	if view.phase == RuleEngine.Phase.DRAFT:
		draft.set_timer(remote_client.timer_left() if is_remote() else view.turn_timer)
	if view.is_my_turn() and view.infant_target < 0 and view.turn_seconds > 0.0:
		seconds = remote_client.timer_left() if is_remote() else view.turn_timer
	hud.set_timer(seconds, view.presses_done, view.presses_required, view.machine_id() == "box")


func _show_result(view: GameView) -> void:
	_result_shown = true
	var winner_name: String = view.player_name(view.winner_id) if view.winner_id >= 0 else "?"
	result.show_result(winner_name, view.winner_id == view.my_id, view.round_index, _stats_text(view))
	result.reveal(RESULT_DELAY)
	if is_remote():
		result.set_action_text(EventText.t("UI_REMATCH") if remote_client.is_host else EventText.t("UI_LEAVE"))
		result.start_countdown(_return_to_lobby_seconds())
	if auto_remote or auto_human != null:
		print("MATCH_OVER winner=%d rounds=%d me=%d" % [view.winner_id, view.round_index, view.my_id])
		if auto_remote:
			get_tree().create_timer(1.5).timeout.connect(get_tree().quit)
	hud.set_prompt("")


# ---------------------------------------------------------------- lệnh của người chơi

func _submit(command: Dictionary) -> void:
	if is_remote():
		remote_client.submit(command)
		return
	if session == null or session.is_over():
		return
	var events: Array[GameEvent] = session.submit(command)
	if events.is_empty() and not session.engine.last_error.is_empty():
		_show_error(session.engine.last_error)
		return
	_handle(events)


func _on_jaw_clicked(index: int) -> void:
	_submit({"type": "press", "index": index})


## Máy đang chơi là Box (theo GameView hiện có).
func _is_box() -> bool:
	var view: GameView = _view()
	return view != null and view.machine_id() == "box"


## Máy đang chơi là Buzz Wire.
func _is_wire() -> bool:
	var view: GameView = _view()
	return view != null and view.machine_id() == "wire"


## Nhấn giữ chuột trái gần vòng để nắm vòng; thả chuột thì buông.
func _wire_grab(pressed: bool, screen_pos: Vector2) -> void:
	if not pressed:
		_wire_dragging = false
		return
	var view: GameView = _view()
	if view == null or not view.is_my_turn():
		return
	var at: Vector2 = wire_view.screen_to_wire(camera, screen_pos)
	if at.distance_to(wire_view.ring_wire_position()) <= wire_view.grab_radius():
		_wire_dragging = true
		_wire_goal = at


## Khi đang kéo: gửi lệnh di chuyển về phía con trỏ (host kẹp bước tối đa và dò va chạm).
func _drive_wire(delta: float) -> void:
	_wire_timer += delta
	if not _wire_dragging or _wire_timer < WIRE_SEND_INTERVAL:
		return
	_wire_timer = 0.0
	var view: GameView = _view()
	if view == null or not view.is_my_turn() or view.machine_id() != "wire":
		_wire_dragging = false
		return
	if _wire_goal.distance_to(wire_view.ring_wire_position()) < 0.004:
		return
	_submit({"type": "press", "input": {"action": "move", "x": _wire_goal.x, "y": _wire_goal.y}})


func _is_doll() -> bool:
	var view: GameView = _view()
	return view != null and view.machine_id() == "doll"


func _is_simon() -> bool:
	var view: GameView = _view()
	return view != null and view.machine_id() == "simon"


func _on_simon_color(color: int) -> void:
	_submit({"type": "press", "input": {"action": "press", "color": color}})


func _on_doll_step() -> void:
	_submit({"type": "press", "input": {"action": "advance"}})


func _on_crank_clicked(fast: bool) -> void:
	_submit({"type": "press", "input": {"action": "crank", "fast": fast}})


func _on_card_pressed(card_id: StringName) -> void:
	_submit({"type": "use_card", "card_id": String(card_id)})


func _on_choice_made(choice: String) -> void:
	_submit({"type": "choose_keep_replace", "choice": choice})


func _on_picked(indices: Array) -> void:
	_submit({"type": "pick_cards", "indices": indices})


func _toggle_pause() -> void:
	_paused = not _paused
	if _paused:
		var view: GameView = _view()
		pause_menu.open(view.machine_id() if view != null and not view.machine_id().is_empty() else "jaw")
	else:
		pause_menu.close()


func _toggle_language() -> void:
	TranslationServer.set_locale("vi" if TranslationServer.get_locale().begins_with("en") else "en")
	hud.retranslate()
	pause_menu.retranslate()
	_draft_key = ""
	_refresh()


func _stats_text(view: GameView) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for p: Dictionary in view.players:
		var row: Dictionary = Ser.get_dict(_stats, str(Ser.get_int(p, "id", -1)))
		lines.append(EventText.t("UI_STAT_LINE") % [Ser.get_string(p, "name"), Ser.get_int(row, "cards"), Ser.get_int(row, "lost")])
	if view.my_bet >= 0:
		var won: bool = view.my_bet == view.winner_id
		lines.append(EventText.t("UI_BET_WON" if won else "UI_BET_LOST") % view.player_name(view.my_bet))
	return "\n".join(lines)


## Mỗi lần bấm B cược người còn sống kế tiếp (vòng tròn), bỏ qua chính mình; -1 nếu không còn ai.
func _next_bet_target(view: GameView) -> int:
	var options: Array[int] = []
	for p: Dictionary in view.players:
		if Ser.get_bool(p, "alive") and Ser.get_int(p, "id", -1) != view.my_id:
			options.append(Ser.get_int(p, "id", -1))
	if options.is_empty():
		return -1
	var at: int = options.find(view.my_bet)
	return options[(at + 1) % options.size()]


func _count_stat(player: int, key: String, amount: int = 1) -> void:
	var row: Dictionary = Ser.get_dict(_stats, str(player))
	row[key] = Ser.get_int(row, key) + amount
	_stats[str(player)] = row


func _return_to_lobby_seconds() -> float:
	return Ser.get_float(Ser.get_dict(_balance, "result"), "return_to_lobby_s", 9.0)


## Hết đếm ngược: chỉ host kéo cả bàn về phòng chờ; máy khách đợi tin back_to_lobby.
func _on_result_countdown() -> void:
	if is_remote() and remote_client.is_host and not remote_client.is_closed:
		_on_play_again()


func _on_play_again() -> void:
	if is_remote():
		if remote_client.is_host and not remote_client.is_closed:
			remote_client.request_rematch()
		else:
			exit_requested.emit()
	else:
		start_game()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _wire_dragging:
		var motion: InputEventMouseMotion = event
		_wire_goal = wire_view.screen_to_wire(camera, motion.position)
		return
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if _is_doll():
			if click.pressed and click.button_index == MOUSE_BUTTON_LEFT and doll_view.button_hit_at(camera, click.position):
				doll_view.click_step()
			return
		if _is_simon():
			if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				if simon_view.is_playing():
					hud.set_prompt(EventText.t("HUD_SIMON_WAIT"))
				simon_view.click_color(simon_view.color_hit_at(camera, click.position))
			return
		if _is_wire() and click.button_index == MOUSE_BUTTON_LEFT:
			_wire_grab(click.pressed, click.position)
			return
		if not click.pressed:
			return
		if _is_box():
			var fast: bool = click.button_index == MOUSE_BUTTON_RIGHT
			if (click.button_index == MOUSE_BUTTON_LEFT or fast) and box_view.crank_hit_at(camera, click.position):
				box_view.click_crank(fast)
		elif click.button_index == MOUSE_BUTTON_LEFT:
			var index: int = jaw_view.button_index_at(camera, click.position)
			if index >= 0:
				jaw_view.click_index(index)
	elif event is InputEventKey:
		var key: InputEventKey = event
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_ESCAPE:
			_toggle_pause()
			return
		if _paused:
			return
		var view: GameView = _view()
		if key.keycode == KEY_SPACE and _is_box():
			box_view.click_crank(true)
		elif _is_simon() and key.keycode in [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT]:
			simon_view.click_color([KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT].find(key.keycode))
		elif key.keycode == KEY_SPACE and _is_doll():
			doll_view.click_step()
		elif key.keycode == KEY_F and view != null and view.infant_target == view.my_id:
			_submit({"type": "infant_response", "in_time": true})
		elif key.keycode >= KEY_1 and key.keycode < KEY_1 + RuleEngine.GESTURE_COUNT:
			_submit({"type": "gesture", "gesture": key.keycode - KEY_1 + 1})
		elif key.keycode == KEY_W and view != null and view.is_ghost():
			_submit({"type": "ghost_whisper"})
		elif key.keycode == KEY_B and view != null and view.is_ghost():
			var target: int = _next_bet_target(view)
			if target >= 0:
				_submit({"type": "ghost_bet", "target": target})
		elif key.keycode == KEY_L:
			_toggle_language()
			GameSettings.save()


# ---------------------------------------------------------------- chụp màn hình (công cụ kiểm bằng mắt)

## `--fx=chop|mine|trap|whisper`: bắn một hiệu ứng rồi đợi chút để ảnh chụp bắt đúng khoảnh khắc.
func _shot_effect() -> void:
	if _shot_fx.is_empty():
		return
	var victim: int = -1
	for id: Variant in _avatars.keys():
		if id is int:
			var candidate: int = id
			if candidate != _my_id_or_neg() and (victim < 0 or candidate < victim):
				victim = candidate
	var events: Array[GameEvent] = []
	var wait: float = 0.12
	match _shot_fx:
		"chop":
			events.append(GameEvent.make(GameEvent.LIFE_LOST, {"player": victim, "lives": 2, "hands_left": 1, "reason": "mine"}))
			var v: Variant = _avatars.get(victim)
			if v is Avatar:
				var avatar: Avatar = v
				avatar.apply_state("Bot", 1, true, false)
		"mine":
			events.append(GameEvent.make(GameEvent.BUTTON_PRESSED, {"player": victim, "index": 3, "result": "mine"}))
			wait = 0.06
		"punch":
			events.append(GameEvent.make(GameEvent.CRANK, {"player": victim, "tension": 56.0, "punched": true, "fast": false}))
			events.append(GameEvent.make(GameEvent.LIFE_LOST, {"player": victim, "lives": 2, "hands_left": 1, "reason": "mine"}))
			wait = 0.25
		"trap":
			events.append(GameEvent.make(GameEvent.TRAP_TRIGGERED, {"player": victim}))
			wait = 0.3
		"whisper":
			events.append(GameEvent.make(GameEvent.GHOST_WHISPER, {"player": victim, "target": 0}))
			wait = 0.1
		"doll_red":
			var machine: Machine = session.engine.machine if session != null else null
			if machine is DollMachine:
				var doll: DollMachine = machine
				doll.force_phase(DollMachine.RED)
				_refresh()
			wait = 0.5
	_play_effects(events)
	await get_tree().create_timer(wait).timeout


func _take_shot() -> void:
	for i: int in _shot_steps:
		advance(1.0)
		if session != null and session.is_over():
			break
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot_effect()
	await get_tree().process_frame
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(_shot_path)
	get_tree().quit()


# ---------------------------------------------------------------- thì thầm, tự chơi

## Âm thanh, ánh sáng, rung camera, hoạt ảnh theo sự kiện. Chỉ là hiệu ứng thẩm mỹ, không ảnh hưởng luật.
func _play_effects(events: Array[GameEvent]) -> void:
	if sfx != null:
		sfx.play_for_events(events, _my_id_or_neg())
	for e: GameEvent in events:
		if not e.is_public():
			continue
		_touch_machine(e)
		match e.type:
			GameEvent.CARD_USED:
				_count_stat(Ser.get_int(e.data, "player", -1), "cards")
			GameEvent.GESTURE:
				_show_gesture(e)
			GameEvent.CRANK:
				_on_crank_event(e)
			GameEvent.GHOST_WHISPER:
				_flicker_lamp()
			GameEvent.DOLL_CAUGHT:
				doll_view.flash_caught()
				_shake = maxf(_shake, 0.3)
			GameEvent.WIRE_TOUCH:
				wire_view.flash_touch()
				_shake = maxf(_shake, 0.25)
			GameEvent.SIMON_PRESS:
				simon_view.flash(Ser.get_int(e.data, "color"))
			GameEvent.SIMON_WRONG:
				simon_view.flash_wrong()
				_shake = maxf(_shake, 0.25)
			GameEvent.BUTTON_PRESSED:
				if Ser.get_string(e.data, "result") == "mine":
					jaw_view.snap()
					_shake = maxf(_shake, 0.12)
			GameEvent.LIFE_LOST:
				_count_stat(Ser.get_int(e.data, "player", -1), "lost", Ser.get_int(e.data, "amount", 1))
				_on_life_lost(e)
			GameEvent.TRAP_TRIGGERED:
				_blackout()
			GameEvent.PLAYER_ELIMINATED:
				if Ser.get_int(e.data, "player", -1) == _my_id_or_neg():
					_faint_now()
				_count_stat(Ser.get_int(e.data, "player", -1), "lost", Ser.get_int(e.data, "lives_lost"))
				_flash_screen(Color(0.5, 0.0, 0.0, 0.5), 0.9)


## Người vừa thao tác thì tay với tới đúng chỗ trên máy.
func _touch_machine(e: GameEvent) -> void:
	var v: Variant = _avatars.get(Ser.get_int(e.data, "player", -1))
	if not v is Avatar:
		return
	var avatar: Avatar = v
	match e.type:
		GameEvent.BUTTON_PRESSED:
			avatar.touch(jaw_view.button_node(Ser.get_int(e.data, "index", -1)), Vector3(0, 0.1, 0), 0.25, false)
		GameEvent.CRANK:
			avatar.touch(box_view.handle_node(), Vector3.ZERO, 0.45, true)
		GameEvent.WIRE_MOVE, GameEvent.WIRE_TOUCH:
			if Ser.get_int(e.data, "player", -1) != _my_id_or_neg():
				_machine_yaw = _yaw_for(avatar.rotation.y, _machine_yaw)
			avatar.touch(wire_view.handle_node(), Vector3.ZERO, 0.6, true, Ser.get_int(e.data, "player", -1) == _my_id_or_neg())
		GameEvent.DOLL_STEP, GameEvent.DOLL_CAUGHT:
			avatar.touch(doll_view.button_node(), Vector3(0, 0.08, 0), 0.25, false)
		GameEvent.SIMON_PRESS:
			avatar.touch(simon_view.pad_node(Ser.get_int(e.data, "color", -1)), Vector3(0, 0.06, 0), 0.25, false)
		GameEvent.SIMON_WRONG:
			avatar.touch(simon_view.pad_node(Ser.get_int(e.data, "got", -1)), Vector3(0, 0.06, 0), 0.25, false)


func _my_id_or_neg() -> int:
	if is_remote():
		return remote_client.my_id
	return session.human_id if session != null else -1


func _build_fx() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	sfx.start_ambience()
	var vignette_layer: CanvasLayer = CanvasLayer.new()
	vignette_layer.layer = 0
	add_child(vignette_layer)
	Atmosphere.build_vignette(vignette_layer)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash)


func _flash_screen(color: Color, seconds: float) -> void:
	if _flash == null:
		return
	_flash.color = color
	var tween: Tween = create_tween()
	tween.tween_property(_flash, "color:a", 0.0, seconds)


## Một lần quay: bánh xe xoay; nếu nổ thì găng bật về phía người đang quay.
func _on_crank_event(e: GameEvent) -> void:
	box_view.animate_crank(Ser.get_bool(e.data, "fast"))
	if not Ser.get_bool(e.data, "punched"):
		return
	var v: Variant = _avatars.get(Ser.get_int(e.data, "player", -1))
	if v is Avatar:
		var avatar: Avatar = v
		box_view.punch(avatar.global_position - box_view.global_position)
	_shake = maxf(_shake, 0.3)


func _on_life_lost(e: GameEvent) -> void:
	var id: int = Ser.get_int(e.data, "player", -1)
	var v: Variant = _avatars.get(id)
	if v is Avatar:
		var avatar: Avatar = v
		avatar.play_hand_loss(Ser.get_int(e.data, "hands_left"))
	_shake = maxf(_shake, 0.35)
	_flash_screen(Color(0.75, 0.0, 0.0, 0.55 if id == _my_id_or_neg() else 0.25), 0.7)
	jaw_view.snap()
	var tween: Tween = _new_lamp_tween()
	tween.tween_property(self, "_lamp_scale", 0.15, 0.06)
	tween.tween_property(self, "_lamp_scale", 1.0, 0.5)


func _faint_now() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(self, "_faint", 1.0, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(1.6)
	tween.tween_property(self, "_faint", 0.0, 1.0).set_trans(Tween.TRANS_SINE)


## Mỗi lúc chỉ một hiệu ứng đèn chạy; hiệu ứng mới thay hiệu ứng cũ.
func _new_lamp_tween() -> Tween:
	if _lamp_tween != null:
		_lamp_tween.kill()
	_lamp_tween = create_tween()
	return _lamp_tween


## Bẫy: tối sầm một nhịp rồi sáng lại.
func _blackout() -> void:
	var tween: Tween = _new_lamp_tween()
	tween.tween_property(self, "_lamp_scale", 0.0, 0.1)
	tween.tween_interval(0.45)
	tween.tween_property(self, "_lamp_scale", 1.0, 0.15)
	_shake = maxf(_shake, 0.2)


func _flicker_lamp() -> void:
	var tween: Tween = _new_lamp_tween()
	tween.tween_property(self, "_lamp_scale", 0.15, 0.12)
	tween.tween_property(self, "_lamp_scale", 1.0, 0.12)
	tween.tween_property(self, "_lamp_scale", 0.35, 0.1)
	tween.tween_property(self, "_lamp_scale", 1.0, 0.25)


## Đèn chao nhẹ cho có không khí; camera rung khi có cú mạnh.
func _animate_atmosphere(delta: float) -> void:
	_clock += delta
	if lamp != null:
		var sway: float = 1.0 + 0.05 * sin(_clock * 7.3) + 0.03 * sin(_clock * 17.1 + 1.3)
		lamp.light_energy = LAMP_BASE * _lamp_scale * sway
		lamp.position.x = sin(_clock * 0.9) * 0.15
	# Người trước còn đặt tay trên máy thì máy chưa xoay. Tới lượt mình thì về chỗ ngay, kẻo bấm trượt nút đang chạy.
	var mine: bool = _machine_user == _my_id_or_neg()
	var speed: float = clampf(delta * (MY_TURN_AIM_SPEED if mine else 9.0), 0.0, 1.0)
	var held: bool = false
	for id: int in _avatars:
		var player: Avatar = _avatars[id]
		held = held or (not mine and id != _machine_user and player.is_touching())
	for machine: Node3D in [jaw_view, box_view, doll_view, simon_view, wire_view]:
		if machine != null and not held:
			machine.position = machine.position.lerp(_machine_at, speed)
			machine.rotation.y = lerp_angle(machine.rotation.y, _machine_yaw, speed)
	if camera != null:
		camera.position = CAMERA_POS + FAINT_DROP * _faint
		camera.rotation.z = FAINT_ROLL * _faint
		if _shake > 0.001:
			camera.position += Vector3(sin(_clock * 73.0), cos(_clock * 61.0), 0.0) * _shake * 0.25
			_shake = maxf(_shake - delta * 1.2, 0.0)
		_yaw = lerpf(_yaw, _look * LOOK_YAW, clampf(delta * 5.0, 0.0, 1.0))
		camera.rotation.y = -_yaw


## Chỉ ghi vị trí chuột để quay đầu; không nuốt sự kiện.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _wire_dragging:
		var motion: InputEventMouseMotion = event
		var side: float = motion.position.x / get_viewport().get_visible_rect().size.x * 2.0 - 1.0
		_look = clampf(signf(side) * (absf(side) - LOOK_EDGE) / (1.0 - LOOK_EDGE), minf(signf(side), 0.0), maxf(signf(side), 0.0))


func _auto_play_remote() -> void:
	if not auto_remote or remote_client == null:
		return
	# Doll là máy thời gian thực: bot phải được hỏi lại mỗi khung hình (đèn đổi mà không có lệnh nào).
	var realtime: bool = remote_client.view != null and remote_client.view.machine_id() == "doll"
	if remote_client.view_serial == _auto_serial and not realtime:
		return
	var command: Dictionary = ViewBot.command_for(remote_client.view)
	if command.is_empty():
		return
	_auto_serial = remote_client.view_serial
	remote_client.submit(command)


func _show_gesture(e: GameEvent) -> void:
	var v: Variant = _avatars.get(Ser.get_int(e.data, "player", -1))
	if v is Avatar:
		var avatar: Avatar = v
		var kind: int = Ser.get_int(e.data, "gesture")
		avatar.show_gesture(EventText.gesture_name(kind), kind == Avatar.SIX_SEVEN)
