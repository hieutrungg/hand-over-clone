class_name CardRegistry
extends RefCounted
## Danh mục thẻ nạp từ data/cards.json, cùng việc rút thẻ theo trọng số.

const VALID_GROUPS: Array[String] = ["info", "defense", "control", "attack", "glove"]
const VALID_TARGETS: Array[String] = ["self", "next", "table", "opponent_random", "all_opponents"]
const VALID_DURATIONS: Array[String] = ["instant", "turn_end", "one_turn", "round_end"]

var _cards: Dictionary = {}
var _order: Array[StringName] = []
## Lỗi gặp khi nạp (JSON hỏng, id trùng...). Rỗng nếu ổn.
var load_errors: Array[String] = []


static func load_file(path: String) -> CardRegistry:
	var reg: CardRegistry = CardRegistry.new()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		reg.load_errors.append("cannot open %s" % path)
		return reg
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var root: Dictionary = parsed
		reg._load_dict(root)
	else:
		reg.load_errors.append("%s is not a JSON object" % path)
	return reg


static func from_dict(root: Dictionary) -> CardRegistry:
	var reg: CardRegistry = CardRegistry.new()
	reg._load_dict(root)
	return reg


func _load_dict(root: Dictionary) -> void:
	for entry: Variant in Ser.get_array(root, "cards"):
		if not (entry is Dictionary):
			load_errors.append("card entry is not an object")
			continue
		var entry_dict: Dictionary = entry
		var def: CardDef = CardDef.from_dict(entry_dict)
		if _cards.has(def.id):
			load_errors.append("duplicate card id: %s" % def.id)
			continue
		_cards[def.id] = def
		_order.append(def.id)


## Bản sao danh mục không có các thẻ này (tùy chọn phòng: tắt Trap/Event). Định nghĩa thẻ dùng chung, không sao chép.
func without_ids(ids: Array[StringName]) -> CardRegistry:
	var reg: CardRegistry = CardRegistry.new()
	for id: StringName in _order:
		if not ids.has(id):
			reg._cards[id] = _cards[id]
			reg._order.append(id)
	reg.load_errors = load_errors.duplicate()
	return reg


func get_def(id: StringName) -> CardDef:
	var v: Variant = _cards.get(id)
	if v is CardDef:
		var def: CardDef = v
		return def
	return null


func has_card(id: StringName) -> bool:
	return _cards.has(id)


func all_ids() -> Array[StringName]:
	return _order.duplicate()


func ids_for_machine(machine_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in _order:
		var def: CardDef = get_def(id)
		if def != null and def.supports_machine(machine_id):
			result.append(id)
	return result


## Danh sách lỗi dữ liệu (rỗng nếu hợp lệ), gồm cả lỗi lúc nạp.
func validate() -> Array[String]:
	var errors: Array[String] = load_errors.duplicate()
	for id: StringName in _order:
		var def: CardDef = get_def(id)
		if def.name_key.is_empty() or def.desc_key.is_empty():
			errors.append("%s: missing name_key/desc_key" % id)
		if def.weight <= 0:
			errors.append("%s: weight must be > 0" % id)
		if def.machines.is_empty():
			errors.append("%s: no machines" % id)
		if not CardEffects.is_known_effect(def.effect):
			errors.append("%s: unknown effect '%s'" % [id, def.effect])
		if not VALID_GROUPS.has(def.group):
			errors.append("%s: bad group '%s'" % [id, def.group])
		if not VALID_TARGETS.has(def.target):
			errors.append("%s: bad target '%s'" % [id, def.target])
		if not VALID_DURATIONS.has(def.duration):
			errors.append("%s: bad duration '%s'" % [id, def.duration])
		if def.effect == &"status" and Ser.get_string(def.params, "status").is_empty():
			errors.append("%s: status effect needs params.status" % id)
	return errors


## Rút một thẻ theo trọng số trong số thẻ hỗ trợ máy. `full_health` thì không rút Heal. Trả &"" nếu không có thẻ nào.
func draw_card(rng: Rng, machine_id: StringName, full_health: bool) -> StringName:
	var pool: Array[StringName] = []
	var weights: Array[int] = []
	for id: StringName in ids_for_machine(machine_id):
		var def: CardDef = get_def(id)
		if full_health and def.effect == &"heal":
			continue
		pool.append(id)
		weights.append(def.weight)
	var index: int = rng.weighted_index(weights)
	if index < 0:
		return &""
	return pool[index]


## `count` thẻ gợi ý cho màn chọn thẻ; có thể trùng nhau.
func offer_cards(rng: Rng, machine_id: StringName, count: int, full_health: bool) -> Array[StringName]:
	var offered: Array[StringName] = []
	for i: int in count:
		var id: StringName = draw_card(rng, machine_id, full_health)
		if id != &"":
			offered.append(id)
	return offered
