class_name TurnResult
extends RefCounted
## Kết quả một thao tác của người chơi lên máy. RuleEngine áp Rescue/Trap lên `damage` và `safe`.

## false nếu lệnh bị từ chối (state máy không đổi).
var valid: bool = true
var error: String = ""
var safe: bool = true
## Số mạng bị trừ trước khi Rescue/Trap xử lý.
var damage: int = 0
var ended_round: bool = false
## true: thao tác hợp lệ nhưng lượt chưa xong (ví dụ một bước di chuyển vòng dây); RuleEngine không tính là một lần bấm.
var continues: bool = false
var events: Array[GameEvent] = []


static func invalid(message: String) -> TurnResult:
	var r: TurnResult = TurnResult.new()
	r.valid = false
	r.error = message
	return r
