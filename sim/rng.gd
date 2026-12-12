class_name Rng
extends RefCounted
## Bộ ngẫu nhiên có seed, lưu/khôi phục được. Mọi ngẫu nhiên của luật chơi đi qua lớp này (chỉ host dùng).

var seed_value: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(p_seed: int = 0) -> void:
	seed_value = p_seed
	_rng.seed = p_seed


## Số nguyên trong [from, to], gồm cả hai đầu.
func next_int(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## Số thực trong [0, 1].
func next_float() -> float:
	return _rng.randf()


func chance(probability: float) -> bool:
	return _rng.randf() < probability


## Chỉ số ngẫu nhiên trong [0, size). Trả -1 nếu size <= 0.
func pick_index(size: int) -> int:
	if size <= 0:
		return -1
	return _rng.randi_range(0, size - 1)


## Xáo trộn tại chỗ (Fisher-Yates).
func shuffle(items: Array) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp


## Chọn chỉ số theo trọng số (số nguyên không âm). Trả -1 nếu tổng trọng số <= 0.
func weighted_index(weights: Array[int]) -> int:
	var total: int = 0
	for w: int in weights:
		total += maxi(w, 0)
	if total <= 0:
		return -1
	var roll: int = _rng.randi_range(1, total)
	var acc: int = 0
	for i: int in weights.size():
		acc += maxi(weights[i], 0)
		if roll <= acc:
			return i
	return weights.size() - 1


## Seed và state lưu dạng chuỗi để an toàn khi đi qua JSON (số 64 bit mất độ chính xác nếu thành float).
func serialize() -> Dictionary:
	return {
		"seed": str(seed_value),
		"state": str(_rng.state),
	}


static func from_dict(d: Dictionary) -> Rng:
	var rng: Rng = Rng.new(Ser.get_string(d, "seed", "0").to_int())
	rng._rng.state = Ser.get_string(d, "state", "0").to_int()
	return rng
