class_name Ser
extends RefCounted
## Đọc Dictionary (dữ liệu JSON/serialize) có kiểu, tránh ép kiểu Variant không an toàn.


static func get_int(d: Dictionary, key: String, fallback: int = 0) -> int:
	var v: Variant = d.get(key)
	if v is int:
		var i: int = v
		return i
	if v is float:
		var f: float = v
		return int(f)
	return fallback


static func get_float(d: Dictionary, key: String, fallback: float = 0.0) -> float:
	var v: Variant = d.get(key)
	if v is float:
		var f: float = v
		return f
	if v is int:
		var i: int = v
		return float(i)
	return fallback


static func get_bool(d: Dictionary, key: String, fallback: bool = false) -> bool:
	var v: Variant = d.get(key)
	if v is bool:
		var b: bool = v
		return b
	return fallback


static func get_string(d: Dictionary, key: String, fallback: String = "") -> String:
	var v: Variant = d.get(key)
	if v is String or v is StringName:
		var s: String = v
		return s
	return fallback


static func get_dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key)
	if v is Dictionary:
		var sub: Dictionary = v
		return sub
	return {}


static func get_array(d: Dictionary, key: String) -> Array:
	var v: Variant = d.get(key)
	if v is Array:
		var a: Array = v
		return a
	return []
