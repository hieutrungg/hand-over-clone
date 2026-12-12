class_name Sfx
extends Node
## Âm thanh tổng hợp bằng code (không dùng file âm thanh nào, không dính bản quyền).
## `play(name)` phát một tiếng; `play_for_events` đổi sự kiện luật chơi thành tiếng.

const RATE: int = 22050
const POOL_SIZE: int = 8

const CLICK: StringName = &"click"
const SAFE: StringName = &"safe"
const MINE: StringName = &"mine"
const CHOP: StringName = &"chop"
const TRAP: StringName = &"trap"
const WHISPER: StringName = &"whisper"
const GESTURE_BLIP: StringName = &"gesture"
const TURN: StringName = &"turn"
const WIN: StringName = &"win"
const LOSE: StringName = &"lose"
const NAMES: Array[StringName] = [CLICK, SAFE, MINE, CHOP, TRAP, WHISPER, GESTURE_BLIP, TURN, WIN, LOSE]
## Tiếng lấy từ file CC0 (Kenney Impact Sounds) nếu có; không thì dùng bản tổng hợp.
const FILE_SOUNDS: Array[StringName] = [CLICK, SAFE, MINE, CHOP, TRAP, TURN]

var enabled: bool = true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _drone: AudioStreamPlayer = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Đếm số tiếng đã yêu cầu phát (test dùng để kiểm ánh xạ sự kiện → âm thanh).
var played: Array[StringName] = []


func _init() -> void:
	_rng.seed = 1234
	_streams[CLICK] = _make_click()
	_streams[SAFE] = _make_safe()
	_streams[MINE] = _make_mine()
	_streams[CHOP] = _make_chop()
	_streams[TRAP] = _make_trap()
	_streams[WHISPER] = _make_whisper()
	_streams[GESTURE_BLIP] = _make_blip()
	_streams[TURN] = _make_turn()
	_streams[WIN] = _make_jingle([523.25, 659.25, 783.99, 1046.5], 0.16)
	_streams[LOSE] = _make_jingle([392.0, 349.23, 311.13, 261.63], 0.22)
	for sound: StringName in FILE_SOUNDS:
		var path: String = "res://assets/audio/%s.ogg" % sound
		if ResourceLoader.exists(path):
			var loaded: Variant = load(path)
			if loaded is AudioStream:
				_streams[sound] = loaded


func _ready() -> void:
	for i: int in POOL_SIZE:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)
	_drone = AudioStreamPlayer.new()
	_drone.stream = _make_drone()
	_drone.volume_db = -22.0
	add_child(_drone)


func has_sound(sound: StringName) -> bool:
	return _streams.has(sound)


func stream_of(sound: StringName) -> AudioStream:
	var v: Variant = _streams.get(sound)
	if v is AudioStream:
		var s: AudioStream = v
		return s
	return null


func start_ambience() -> void:
	if enabled and _drone != null and not _drone.playing:
		_drone.play()


func stop_ambience() -> void:
	if _drone != null:
		_drone.stop()


func play(sound: StringName, pitch: float = 1.0) -> void:
	played.append(sound)
	if played.size() > 64:
		played.pop_front()
	if not enabled or not _streams.has(sound) or _players.is_empty():
		return
	var chosen: AudioStreamPlayer = _players[0]
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			chosen = p
			break
	chosen.stream = stream_of(sound)
	chosen.pitch_scale = pitch
	chosen.play()


## Sự kiện luật chơi → tiếng. `my_id` để biết lượt/thắng là của mình.
func play_for_events(events: Array[GameEvent], my_id: int) -> void:
	for e: GameEvent in events:
		if not e.is_public():
			continue
		match e.type:
			GameEvent.BUTTON_PRESSED:
				play(MINE if Ser.get_string(e.data, "result") == "mine" else SAFE)
			GameEvent.LIFE_LOST:
				play(CHOP)
			GameEvent.CRANK:
				if Ser.get_bool(e.data, "punched"):
					play(MINE)
				else:
					play(CLICK, 0.6 + minf(Ser.get_float(e.data, "tension") / 100.0, 0.7))
			GameEvent.DOLL_CAUGHT:
				play(MINE)
			GameEvent.DOLL_SIGNAL:
				play(TURN if Ser.get_string(e.data, "phase") == "green" else TRAP, 0.9)
			GameEvent.DOLL_STEP:
				play(CLICK, 1.1)
			GameEvent.WIRE_TOUCH:
				play(MINE, 1.4)
			GameEvent.SIMON_PRESS:
				play(CLICK, 0.8 + 0.2 * float(Ser.get_int(e.data, "color")))
			GameEvent.SIMON_WRONG:
				play(MINE, 0.8)
			GameEvent.SIMON_DONE:
				play(SAFE)
			GameEvent.WIRE_CHECKPOINT, GameEvent.WIRE_DONE:
				play(SAFE)
			GameEvent.TRAP_TRIGGERED:
				play(TRAP)
			GameEvent.GHOST_WHISPER:
				play(WHISPER)
			GameEvent.GESTURE:
				play(GESTURE_BLIP, 0.8 + 0.1 * float(Ser.get_int(e.data, "gesture")))
			GameEvent.CARD_USED:
				play(CLICK)
			GameEvent.TURN_STARTED:
				if Ser.get_int(e.data, "player", -1) == my_id:
					play(TURN)
			GameEvent.MATCH_ENDED:
				play(WIN if Ser.get_int(e.data, "winner", -1) == my_id else LOSE)


# ---------------------------------------------------------------- tổng hợp

func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


func _blank(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * float(RATE)))
	return out


func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


func _make_click() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.06)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		out[i] = (_noise() * 0.4 + sin(TAU * 1400.0 * t) * 0.5) * exp(-t * 70.0)
	return _to_stream(out)


func _make_safe() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.45)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		var tone: float = sin(TAU * 880.0 * t) * 0.5 + sin(TAU * 1318.5 * t) * 0.3
		out[i] = tone * exp(-t * 9.0)
	return _to_stream(out)


func _make_mine() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.7)
	var phase: float = 0.0
	var low: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		var freq: float = 38.0 + 90.0 * exp(-t * 14.0)
		phase += TAU * freq / float(RATE)
		low += (_noise() - low) * 0.12
		out[i] = (sin(phase) * 0.9 + low * 0.7) * exp(-t * 6.5)
	return _to_stream(out)


## Tiếng hàm đóng/cắt tay: va đập trầm + tiếng rắc khô + rít ngắn.
func _make_chop() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.85)
	var phase: float = 0.0
	var low: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		phase += TAU * (45.0 + 60.0 * exp(-t * 18.0)) / float(RATE)
		low += (_noise() - low) * 0.3
		var crack: float = _noise() * exp(-t * 55.0) * 0.8
		var squeal: float = sin(TAU * (1800.0 - 900.0 * t) * t) * exp(-t * 14.0) * 0.18 if t < 0.25 else 0.0
		out[i] = sin(phase) * exp(-t * 5.0) * 0.9 + low * exp(-t * 9.0) * 0.5 + crack + squeal
	return _to_stream(out)


func _make_trap() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.6)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		var rise: float = 180.0 + 900.0 * t
		phase += TAU * rise / float(RATE)
		var saw: float = fmod(phase / TAU, 1.0) * 2.0 - 1.0
		var snap: float = _noise() * exp(-(t - 0.45) * (t - 0.45) * 4000.0) * 1.0
		out[i] = saw * 0.35 * minf(t * 8.0, 1.0) * (1.0 if t < 0.45 else exp(-(t - 0.45) * 30.0)) + snap
	return _to_stream(out)


func _make_whisper() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.9)
	var band: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		band += (_noise() - band) * 0.55
		var swell: float = sin(PI * t / 0.9)
		var flutter: float = 0.6 + 0.4 * sin(TAU * 9.0 * t)
		out[i] = (_noise() - band) * 0.35 * swell * flutter
	return _to_stream(out)


func _make_blip() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.14)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		out[i] = sin(TAU * 660.0 * t) * 0.5 * exp(-t * 22.0)
	return _to_stream(out)


func _make_turn() -> AudioStreamWAV:
	var out: PackedFloat32Array = _blank(0.35)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		out[i] = sin(TAU * 440.0 * t) * 0.35 * exp(-t * 8.0) * minf(t * 60.0, 1.0)
	return _to_stream(out)


func _make_jingle(notes: Array[float], step: float) -> AudioStreamWAV:
	var total: float = step * float(notes.size()) + 0.5
	var out: PackedFloat32Array = _blank(total)
	for n: int in notes.size():
		var start: int = int(step * float(n) * float(RATE))
		var freq: float = notes[n]
		var i: int = start
		while i < out.size():
			var t: float = float(i - start) / float(RATE)
			if t > 0.6:
				break
			out[i] += sin(TAU * freq * t) * 0.3 * exp(-t * 6.0)
			i += 1
	return _to_stream(out)


## Tiếng nền trầm, lặp khít: tần số chọn sao cho số chu kỳ là số nguyên trong 4 giây.
func _make_drone() -> AudioStreamWAV:
	var seconds: float = 4.0
	var out: PackedFloat32Array = _blank(seconds)
	for i: int in out.size():
		var t: float = float(i) / float(RATE)
		var wobble: float = 0.75 + 0.25 * sin(TAU * 0.5 * t)
		out[i] = (sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 82.5 * t) * 0.3 + sin(TAU * 110.25 * t) * 0.1) * wobble
	return _to_stream(out, true)
