class_name RoomCode
extends RefCounted
## Mã phòng 6 ký tự, bỏ các ký tự dễ nhầm (0/O, 1/I).

const ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const LENGTH: int = 6


static func generate(rng: Rng) -> String:
	var code: String = ""
	for i: int in LENGTH:
		code += ALPHABET[rng.pick_index(ALPHABET.length())]
	return code


## Chuẩn hóa chuỗi người dùng gõ: bỏ khoảng trắng, viết hoa.
static func normalize(text: String) -> String:
	return text.strip_edges().to_upper()


static func is_valid(code: String) -> bool:
	if code.length() != LENGTH:
		return false
	for i: int in code.length():
		if not ALPHABET.contains(code[i]):
			return false
	return true
