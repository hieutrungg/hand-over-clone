class_name NetProtocol
extends RefCounted
## Gói tin giữa host và client: JSON, mỗi gói là một Dictionary có khóa "t" (loại).
## Không gửi đối tượng hay Variant tùy ý, nên dữ liệu lạ từ mạng không chạy được mã.

const MAX_PACKET_BYTES: int = 65536

# Client -> host
const JOIN: String = "join"          # {name, code, look}
const READY: String = "ready"        # {ready: bool}
const START: String = "start"        # chỉ host
const COMMAND: String = "cmd"        # {cmd: Dictionary}
const LEAVE: String = "leave"
const REMATCH: String = "rematch"    # chỉ host, khi ván đã kết thúc
const SET_MACHINE: String = "set_machine" # {machine}, chỉ host, chỉ ở phòng chờ
const SET_DIFFICULTY: String = "set_difficulty" # {level}, chỉ host, chỉ ở phòng chờ
const SET_OPTION: String = "set_option" # {key, value}, chỉ host, chỉ ở phòng chờ

# Host -> client
const WELCOME: String = "welcome"    # {code, player_slot}
const REJECT: String = "reject"      # {reason}
const LOBBY: String = "lobby"        # {members: [{name, ready, host, look}], max, code, machine}
const STARTED: String = "started"    # {my_id}
const EVENTS: String = "events"      # {events: [GameEvent.to_dict]}
const VIEW: String = "view"          # {view: GameView.to_dict}
const ERROR: String = "error"        # {code}
const CLOSED: String = "closed"      # {reason}
const BACK_TO_LOBBY: String = "lobby_again" # host đã mở lại phòng chờ sau ván

## Lệnh game người chơi được phép gửi, cùng các khóa được giữ lại.
const COMMAND_TYPES: Array[String] = ["choose_keep_replace", "pick_cards", "use_card", "press", "infant_response", "ghost_whisper", "ghost_bet", "gesture"]


static func make(type: String, fields: Dictionary = {}) -> Dictionary:
	var msg: Dictionary = fields.duplicate(true)
	msg["t"] = type
	return msg


static func encode(msg: Dictionary) -> PackedByteArray:
	return JSON.stringify(msg).to_utf8_buffer()


## Gói hỏng, quá lớn hoặc không phải object thì trả {}.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() == 0 or bytes.size() > MAX_PACKET_BYTES:
		return {}
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("t") and d["t"] is String:
			return d
	return {}


static func type_of(msg: Dictionary) -> String:
	return Ser.get_string(msg, "t")


## Lọc lệnh game từ client: chỉ giữ khóa hợp lệ, ép kiểu. Trả {} nếu không hợp lệ.
## "player" do host tự gán, không bao giờ lấy từ client.
static func sanitize_command(raw: Dictionary) -> Dictionary:
	var type: String = Ser.get_string(raw, "type")
	if not COMMAND_TYPES.has(type):
		return {}
	var clean: Dictionary = {"type": type}
	match type:
		"choose_keep_replace":
			clean["choice"] = Ser.get_string(raw, "choice")
		"pick_cards":
			var indices: Array[int] = []
			for v: Variant in Ser.get_array(raw, "indices"):
				if indices.size() >= 10:
					return {}
				indices.append(Ser.get_int({"v": v}, "v", -1))
			clean["indices"] = indices
		"use_card":
			clean["card_id"] = Ser.get_string(raw, "card_id").left(40)
		"press":
			var input: Dictionary = Ser.get_dict(raw, "input")
			if input.is_empty():
				clean["index"] = Ser.get_int(raw, "index", -1)
			else:
				var action: String = Ser.get_string(input, "action").left(20)
				if action == WireMachine.ACTION_AUTO_RUN:
					return {}  # chỉ bot của host được chạy cả đoạn
				clean["input"] = {"action": action, "index": Ser.get_int(input, "index", -1), "color": Ser.get_int(input, "color", -1)}
				if action == WireMachine.ACTION_MOVE:
					var wx: float = Ser.get_float(input, "x", -1.0)
					var wy: float = Ser.get_float(input, "y", -1.0)
					if not (is_finite(wx) and is_finite(wy)):
						return {}
					clean["input"]["x"] = clampf(wx, -1.0, 2.0)
					clean["input"]["y"] = clampf(wy, -1.0, 2.0)
		"gesture":
			clean["gesture"] = Ser.get_int(raw, "gesture", 0)
		"ghost_bet":
			clean["target"] = Ser.get_int(raw, "target", -1)
		"infant_response":
			clean["in_time"] = Ser.get_bool(raw, "in_time")
	return clean
