class_name TestRunner
extends Node
## Lớp cơ sở cho test headless: gọi check(), cuối cùng finish() in PASS/FAIL và thoát.

var _passed: int = 0
var _failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: %s" % msg)


func finish() -> void:
	if _failed == 0:
		print("PASS (%d checks)" % _passed)
	else:
		print("FAIL (%d failed, %d passed)" % [_failed, _passed])
	get_tree().quit(0 if _failed == 0 else 1)


func load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		check(false, "cannot open %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		check(false, "%s is not a JSON object" % path)
		return {}
	var result: Dictionary = parsed
	return result


## Parse chuỗi JSON thành Dictionary; sai kiểu thì ghi FAIL và trả {}.
func parse_dict(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var result: Dictionary = parsed
		return result
	check(false, "not a JSON object: %s" % text.left(60))
	return {}


## Đọc số nguyên từ dictionary JSON (JSON trả float). Thiếu khóa thì trả -1.
func get_int(d: Dictionary, key: String) -> int:
	return Ser.get_int(d, key, -1)


## Đọc dictionary con. Thiếu hoặc sai kiểu thì trả {}.
func get_dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key)
	if v is Dictionary:
		var sub: Dictionary = v
		return sub
	return {}
