class_name Machine
extends RefCounted
## Giao diện chung của mọi máy (Jaw, Box, Doll, Wire). Thêm máy mới không được sửa RuleEngine.


func get_id() -> StringName:
	return &""


## `cfg` là phần cấu hình của máy trong balance.json (ví dụ balance["jaw"]).
## `player_count` là số người còn sống đầu vòng.
func reset_round(_rng: Rng, _round_index: int, _player_count: int, _cfg: Dictionary) -> void:
	pass


## Gọi khi bắt đầu lượt của một người; xóa hiểu biết riêng hết hạn ở cuối lượt trước.
func begin_turn(_player_id: int) -> void:
	pass


func handle_input(_player_id: int, _input: Dictionary) -> TurnResult:
	return TurnResult.invalid("unsupported")


## Số thao tác người này phải làm trong lượt. `base` là 1 (hoặc 2 nếu có Double Turn); máy tự nhân/cộng theo luật của mình.
## RuleEngine gọi lại sau mỗi thẻ được dùng (thẻ có thể đổi số thao tác).
func presses_for_turn(_player_id: int, base: int) -> int:
	return base


## Gọi khi lượt của `player_id` kết thúc (đã biết người kế). `presses_done` là số thao tác họ đã làm.
func turn_ended(_player_id: int, _presses_done: int, _next_player_id: int) -> Array[GameEvent]:
	var none: Array[GameEvent] = []
	return none


## Đồng hồ thời gian thực của máy (Doll). RuleEngine gọi mỗi khung hình trong lượt; trả sự kiện nếu có.
func tick(_dt: float) -> Array[GameEvent]:
	var none: Array[GameEvent] = []
	return none


## Một thao tác hợp lệ ngẫu nhiên cho lượt hết giờ; {} nếu không còn thao tác nào.
func random_input(_rng: Rng) -> Dictionary:
	return {}


## ctx: { "player": int, "direction": int, ... }. Trả sự kiện (công khai hoặc riêng).
func apply_card(_card_id: StringName, _ctx: Dictionary) -> Array[GameEvent]:
	return []


## true nếu máy này tự xử lý thẻ đó trong apply_card (thẻ cấp luật như Silence không nằm ở đây).
func supports_card(_card_id: StringName) -> bool:
	return false


## Thông tin ai cũng thấy; không bao giờ chứa thông tin ẩn.
func public_view() -> Dictionary:
	return {}


## Thông tin riêng của một người (Scan/Hint).
func private_view(_player_id: int) -> Dictionary:
	return {}


## Bản đầy đủ, CHỈ host dùng (chứa thông tin ẩn).
func serialize() -> Dictionary:
	return {}
