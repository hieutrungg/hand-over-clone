class_name MenuStage
extends Node3D
## Nền 3D của trang chủ: đúng căn phòng của bàn chơi, nhân vật của người chơi ngồi bên phải, chỗ sáng nhất. Chỉ vẽ.

const CAMERA_POS: Vector3 = Vector3(1.0, 2.2, 3.3)
const CAMERA_LOOK: Vector3 = Vector3(-0.75, 1.05, 0)
## Biên độ trôi của máy quay (mét).
const DRIFT: Vector3 = Vector3(0.12, 0.04, 0.0)
const SEATS: int = 4

var _camera: Camera3D
var _lamp: RoomLamp
var _mine: Avatar = null
var _clock: float = 0.0


func _ready() -> void:
	_lamp = Atmosphere.build_stage(self)
	var jaw: JawView = JawView.new()
	jaw.position = Vector3(0, TableScene.TABLE_TOP, 0)
	jaw.scale = TableScene.MACHINE_SCALE
	add_child(jaw)
	jaw.build(3, 6)
	for seat: int in [1, 2]:
		_seat(seat, Wardrobe.sanitize({}, seat))
	refresh_look()

	_camera = Camera3D.new()
	_camera.fov = 42.0
	add_child(_camera)
	_process(0.0)


## Dựng lại nhân vật của người chơi theo ngoại hình đang lưu.
func refresh_look() -> void:
	if _mine != null:
		_mine.queue_free()
	_mine = _seat(3, Wardrobe.sanitize(GameSettings.look, 0))


func _seat(seat: int, look: Dictionary) -> Avatar:
	var angle: float = TAU * float(seat) / float(SEATS)
	var avatar: Avatar = Avatar.new()
	avatar.position = Vector3(-sin(angle), 0, cos(angle)) * TableScene.SEAT_RADIUS
	avatar.scale = Vector3.ONE * TableScene.SEAT_SCALE
	avatar.rotation.y = atan2(avatar.position.x, avatar.position.z)
	add_child(avatar)
	avatar.build("", TableScene.SEAT_COLORS[seat], true, look)
	return avatar


func _process(delta: float) -> void:
	_clock += delta
	var sway: Vector3 = Vector3(sin(_clock * 0.23), sin(_clock * 0.31), 0.0) * DRIFT
	_camera.look_at_from_position(CAMERA_POS + sway, CAMERA_LOOK)
	_lamp.flicker(_clock)
