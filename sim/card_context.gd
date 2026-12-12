class_name CardContext
extends RefCounted
## Mọi thứ một hiệu ứng thẻ cần để chạy. RuleEngine tạo một cái cho mỗi ván/vòng.

var match_state: MatchState
var machine: Machine
var rng: Rng
var registry: CardRegistry
## Chỉ để test hoặc tùy chọn phòng: ép thẻ Event ra một loại cụ thể ("gunman", "spiders", "infant").
var force_event_kind: StringName = &""


static func make(p_match: MatchState, p_machine: Machine, p_rng: Rng, p_registry: CardRegistry) -> CardContext:
	var c: CardContext = CardContext.new()
	c.match_state = p_match
	c.machine = p_machine
	c.rng = p_rng
	c.registry = p_registry
	return c
