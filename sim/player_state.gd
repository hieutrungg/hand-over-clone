class_name PlayerState
extends RefCounted

var id: int = 0
var player_name: String = ""
var seat: int = 0
var lives: int = 3
var hands_lost: int = 0
var cards: Array[StringName] = []
var alive: bool = true
var ghost: bool = false
## Mỗi hiệu ứng: { "id": String, "expires": String, ... } (Silence, Bound, DoubleTurn, Trap, RescueShield...)
var effects: Array[Dictionary] = []


func serialize() -> Dictionary:
	var card_names: Array[String] = []
	for c: StringName in cards:
		card_names.append(String(c))
	return {
		"id": id,
		"name": player_name,
		"seat": seat,
		"lives": lives,
		"hands_lost": hands_lost,
		"cards": card_names,
		"alive": alive,
		"ghost": ghost,
		"effects": effects.duplicate(true),
	}


static func deserialize(d: Dictionary) -> PlayerState:
	var p: PlayerState = PlayerState.new()
	p.id = Ser.get_int(d, "id")
	p.player_name = Ser.get_string(d, "name")
	p.seat = Ser.get_int(d, "seat")
	p.lives = Ser.get_int(d, "lives")
	p.hands_lost = Ser.get_int(d, "hands_lost")
	p.alive = Ser.get_bool(d, "alive", true)
	p.ghost = Ser.get_bool(d, "ghost")
	for c: Variant in Ser.get_array(d, "cards"):
		if c is String or c is StringName:
			var card_id: String = c
			p.cards.append(StringName(card_id))
	for e: Variant in Ser.get_array(d, "effects"):
		if e is Dictionary:
			var effect: Dictionary = e
			p.effects.append(effect.duplicate(true))
	return p
