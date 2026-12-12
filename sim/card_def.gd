class_name CardDef
extends RefCounted
## Một dòng trong data/cards.json.

var id: StringName = &""
var name_key: String = ""
var desc_key: String = ""
var group: String = ""
var weight: int = 0
var machines: Array[StringName] = []
## Khóa trong CardEffects (nhiều thẻ có thể dùng chung một effect, ví dụ "status", "machine").
var effect: StringName = &""
## self | next | table | opponent_random | all_opponents
var target: String = "self"
## instant | turn_end | one_turn | round_end
var duration: String = "instant"
var stackable: bool = false
var params: Dictionary = {}


static func from_dict(d: Dictionary) -> CardDef:
	var c: CardDef = CardDef.new()
	c.id = StringName(Ser.get_string(d, "id"))
	c.name_key = Ser.get_string(d, "name_key")
	c.desc_key = Ser.get_string(d, "desc_key")
	c.group = Ser.get_string(d, "group")
	c.weight = Ser.get_int(d, "weight")
	for m: Variant in Ser.get_array(d, "machines"):
		if m is String or m is StringName:
			var machine_id: String = m
			c.machines.append(StringName(machine_id))
	c.effect = StringName(Ser.get_string(d, "effect"))
	c.target = Ser.get_string(d, "target", "self")
	c.duration = Ser.get_string(d, "duration", "instant")
	c.stackable = Ser.get_bool(d, "stackable")
	c.params = Ser.get_dict(d, "params").duplicate(true)
	return c


func supports_machine(machine_id: StringName) -> bool:
	return machines.has(machine_id)
