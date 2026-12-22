class_name GameEvent
extends RefCounted
## Sự kiện host phát ra. private_to = -1 là công khai; >= 0 là chỉ gửi cho người chơi có id đó.

# Công khai
const MATCH_STARTED: StringName = &"MatchStarted"
const DRAFT_STARTED: StringName = &"DraftStarted"
const ROUND_STARTED: StringName = &"RoundStarted"
const TURN_STARTED: StringName = &"TurnStarted"
const CARD_USED: StringName = &"CardUsed"
const BUTTON_PRESSED: StringName = &"ButtonPressed"
const LIFE_LOST: StringName = &"LifeLost"
const PLAYER_ELIMINATED: StringName = &"PlayerEliminated"
const ROUND_ENDED: StringName = &"RoundEnded"
const MATCH_ENDED: StringName = &"MatchEnded"
const DIRECTION_CHANGED: StringName = &"DirectionChanged"
const EVENT_CARD_RESULT: StringName = &"EventCardResult"
const DRAFT_PICKED: StringName = &"DraftPicked"
const RESCUE_USED: StringName = &"RescueUsed"
const TRAP_TRIGGERED: StringName = &"TrapTriggered"
const TURN_ENDED: StringName = &"TurnEnded"
const TURN_TIMEOUT: StringName = &"TurnTimeout"
const GHOST_WHISPER: StringName = &"GhostWhisper"
const GHOST_BET: StringName = &"GhostBet"
const BET_RESULT: StringName = &"BetResult"
const GESTURE: StringName = &"Gesture"
const CRANK: StringName = &"Crank"
const WIRE_MOVE: StringName = &"WireMove"
const WIRE_TOUCH: StringName = &"WireTouch"
const WIRE_CHECKPOINT: StringName = &"WireCheckpoint"
const WIRE_DONE: StringName = &"WireDone"
const DOLL_SIGNAL: StringName = &"DollSignal"
const DOLL_STEP: StringName = &"DollStep"
const DOLL_CAUGHT: StringName = &"DollCaught"
const SIMON_PRESS: StringName = &"SimonPress"
const SIMON_DONE: StringName = &"SimonDone"
const SIMON_WRONG: StringName = &"SimonWrong"
# Riêng
const HAND_DEALT: StringName = &"HandDealt"
const SCAN_RESULT: StringName = &"ScanResult"
const HINT_RESULT: StringName = &"HintResult"
const STOLEN_NOTICE: StringName = &"StolenNotice"
const STEAL_RESULT: StringName = &"StealResult"

var type: StringName = &""
var data: Dictionary = {}
var private_to: int = -1


static func make(p_type: StringName, p_data: Dictionary = {}, p_private_to: int = -1) -> GameEvent:
	var e: GameEvent = GameEvent.new()
	e.type = p_type
	e.data = p_data.duplicate(true)
	e.private_to = p_private_to
	return e


func is_public() -> bool:
	return private_to < 0


func to_dict() -> Dictionary:
	return {
		"type": String(type),
		"data": data.duplicate(true),
		"private_to": private_to,
	}


static func from_dict(d: Dictionary) -> GameEvent:
	return GameEvent.make(
		StringName(Ser.get_string(d, "type")),
		Ser.get_dict(d, "data"),
		Ser.get_int(d, "private_to", -1),
	)
