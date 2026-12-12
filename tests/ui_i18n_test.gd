extends TestRunner
## Mọi khóa dịch dùng trong ui/ và game/ phải có en và vi, cùng số chỗ thay thế (%s/%d);
## EventText.format chạy được cho mọi loại sự kiện ở cả hai ngôn ngữ.

const KEY_PATTERN: String = "\"((?:UI|HUD|MSG|STATUS|REASON|WORD|ERR)_[A-Z0-9_]+)\""

var _table: Dictionary = {}
var _registry: CardRegistry


func _ready() -> void:
	_registry = CardRegistry.load_file("res://data/cards.json")
	_load_csv()
	_test_scripts_use_known_keys()
	_test_placeholders_match()
	_test_locale_switch()
	_test_maps_cover_ids()
	_test_event_formatting()
	finish()


func _load_csv() -> void:
	var file: FileAccess = FileAccess.open("res://i18n/translations.csv", FileAccess.READ)
	check(file != null, "đọc được translations.csv")
	if file == null:
		return
	file.get_csv_line()
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 3 and not row[0].is_empty():
			_table[row[0]] = {"en": row[1], "vi": row[2]}


func _script_files(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return found
	for entry: String in dir.get_files():
		if entry.ends_with(".gd"):
			found.append(dir_path.path_join(entry))
	for sub: String in dir.get_directories():
		found.append_array(_script_files(dir_path.path_join(sub)))
	return found


func _test_scripts_use_known_keys() -> void:
	var regex: RegEx = RegEx.create_from_string(KEY_PATTERN)
	var files: Array[String] = _script_files("res://ui")
	files.append_array(_script_files("res://game"))
	check(files.size() >= 8, "tìm thấy các script giao diện (%d)" % files.size())
	var used: Dictionary = {}
	for path: String in files:
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		var text: String = file.get_as_text()
		for m: RegExMatch in regex.search_all(text):
			used[m.get_string(1)] = path
	check(used.size() >= 30, "có nhiều khóa được dùng (%d)" % used.size())
	for key: Variant in used.keys():
		var k: String = str(key)
		check(_table.has(k), "khóa %s (dùng ở %s) có trong CSV" % [k, str(used[k])])
		if _table.has(k):
			var row: Dictionary = Ser.get_dict(_table, k)
			check(not Ser.get_string(row, "en").is_empty(), "%s có bản en" % k)
			check(not Ser.get_string(row, "vi").is_empty(), "%s có bản vi" % k)


func _count_specifiers(text: String) -> int:
	var regex: RegEx = RegEx.create_from_string("%[sd]")
	return regex.search_all(text).size()


func _test_placeholders_match() -> void:
	for key: Variant in _table.keys():
		var row: Dictionary = Ser.get_dict(_table, str(key))
		var en_count: int = _count_specifiers(Ser.get_string(row, "en"))
		var vi_count: int = _count_specifiers(Ser.get_string(row, "vi"))
		check(en_count == vi_count, "%s: en và vi cùng số chỗ thay thế (%d và %d)" % [str(key), en_count, vi_count])


func _test_locale_switch() -> void:
	TranslationServer.set_locale("en")
	check(EventText.t("UI_PLAY") == "Play", "locale en: UI_PLAY")
	TranslationServer.set_locale("vi")
	check(EventText.t("UI_PLAY") == "Chơi", "locale vi: UI_PLAY")
	check(EventText.t("HUD_YOUR_TURN") == "ĐẾN LƯỢT BẠN", "locale vi: HUD_YOUR_TURN")
	TranslationServer.set_locale("en")
	check(EventText.t("HUD_YOUR_TURN") == "YOUR TURN", "locale en: HUD_YOUR_TURN")
	for id: StringName in _registry.all_ids():
		var def: CardDef = _registry.get_def(id)
		TranslationServer.set_locale("en")
		var en_name: String = EventText.card_name(_registry, String(id), false)
		TranslationServer.set_locale("vi")
		var vi_name: String = EventText.card_name(_registry, String(id), false)
		check(en_name != def.name_key and vi_name != def.name_key, "thẻ %s có tên đã dịch ở cả hai ngôn ngữ" % id)
	TranslationServer.set_locale("en")


func _test_maps_cover_ids() -> void:
	var statuses: Array[StringName] = [
		CardEffects.SILENCE, CardEffects.BOUND, CardEffects.TRAP, CardEffects.DOUBLE_TURN,
		CardEffects.RESCUE, CardEffects.RETURN, CardEffects.PASS, CardEffects.SABOTAGE, CardEffects.INFANT_ATTACK,
	]
	for id: StringName in statuses:
		check(EventText.STATUS_KEYS.has(String(id)), "trạng thái %s có khóa dịch" % id)
	for reason: String in ["mine", "trap", "timeout", "gunman", "infant", "lives"]:
		check(EventText.REASON_KEYS.has(reason), "lý do loại %s có khóa dịch" % reason)
	for group: String in CardRegistry.VALID_GROUPS:
		check(EventText.GROUP_COLORS.has(group), "nhóm thẻ %s có màu" % group)
	check(EventText.error_text("không_có_mã") == EventText.t("ERR_GENERIC"), "mã lỗi lạ dùng ERR_GENERIC")


func _sample_events() -> Array[GameEvent]:
	var list: Array[GameEvent] = []
	list.append(GameEvent.make(GameEvent.MATCH_STARTED, {}))
	list.append(GameEvent.make(GameEvent.ROUND_STARTED, {"round_index": 2}))
	list.append(GameEvent.make(GameEvent.TURN_STARTED, {"player": 1, "seconds": 30.0}))
	list.append(GameEvent.make(GameEvent.CARD_USED, {"player": 1, "card_id": "hint"}))
	list.append(GameEvent.make(GameEvent.CARD_USED, {"player": 1, "card_id": "mimic", "copied": "steal"}))
	list.append(GameEvent.make(GameEvent.BUTTON_PRESSED, {"player": 1, "index": 4, "result": "safe"}))
	list.append(GameEvent.make(GameEvent.BUTTON_PRESSED, {"player": 1, "index": 4, "result": "mine"}))
	list.append(GameEvent.make(GameEvent.LIFE_LOST, {"player": 1, "lives": 2, "reason": "mine"}))
	list.append(GameEvent.make(GameEvent.PLAYER_ELIMINATED, {"player": 1, "reason": "gunman"}))
	list.append(GameEvent.make(GameEvent.ROUND_ENDED, {"round_index": 2}))
	list.append(GameEvent.make(GameEvent.MATCH_ENDED, {"winner": 0}))
	list.append(GameEvent.make(GameEvent.MATCH_ENDED, {"winner": -1}))
	list.append(GameEvent.make(GameEvent.DIRECTION_CHANGED, {"direction": -1}))
	list.append(GameEvent.make(GameEvent.RESCUE_USED, {"player": 1}))
	list.append(GameEvent.make(GameEvent.TRAP_TRIGGERED, {"player": 1}))
	list.append(GameEvent.make(GameEvent.TURN_TIMEOUT, {"player": 1}))
	list.append(GameEvent.make(GameEvent.EVENT_CARD_RESULT, {"kind": "gunman", "targets": [1]}))
	list.append(GameEvent.make(GameEvent.EVENT_CARD_RESULT, {"kind": "spiders", "targets": [0, 1]}))
	list.append(GameEvent.make(GameEvent.EVENT_CARD_RESULT, {"kind": "infant", "targets": [1]}))
	list.append(GameEvent.make(GameEvent.DRAFT_PICKED, {"player": 1}))
	list.append(GameEvent.make(GameEvent.SCAN_RESULT, {"index": 2, "state": "safe"}, 0))
	list.append(GameEvent.make(GameEvent.SCAN_RESULT, {"index": 2, "state": "mine"}, 0))
	list.append(GameEvent.make(GameEvent.HINT_RESULT, {"index": 7}, 0))
	list.append(GameEvent.make(GameEvent.STEAL_RESULT, {"card_id": "scan"}, 0))
	list.append(GameEvent.make(GameEvent.STOLEN_NOTICE, {"card_id": "scan"}, 0))
	return list


func _test_event_formatting() -> void:
	var ctx: Dictionary = {"names": {0: "An", 1: "Binh"}, "registry": _registry, "human": 0}
	for locale: String in ["en", "vi"]:
		TranslationServer.set_locale(locale)
		for e: GameEvent in _sample_events():
			var line: String = EventText.format(e, ctx)
			check(not line.is_empty(), "[%s] %s có dòng log" % [locale, e.type])
			check(not line.contains("MSG_") and not line.contains("HUD_") and not line.contains("WORD_"), "[%s] %s đã dịch hết khóa" % [locale, e.type])
	TranslationServer.set_locale("en")

	# Nội dung cụ thể và màu theo nhóm thẻ.
	var used: String = EventText.format(GameEvent.make(GameEvent.CARD_USED, {"player": 1, "card_id": "trap"}), ctx)
	check(used.contains("Binh") and used.contains("Trap") and used.contains(EventText.group_color("attack")), "log dùng thẻ có tên người và màu nhóm attack")
	var scan: String = EventText.format(GameEvent.make(GameEvent.SCAN_RESULT, {"index": 2, "state": "mine"}, 0), ctx)
	check(scan.contains("3") and scan.contains("a mine"), "Scan hiện nút số 3 (đếm từ 1) là mìn")

	# Sự kiện riêng của người khác không hiện.
	var other: GameEvent = GameEvent.make(GameEvent.HINT_RESULT, {"index": 7}, 1)
	check(EventText.format(other, ctx).is_empty(), "sự kiện riêng của người khác không lọt vào log")

	# Sự kiện không có dòng log.
	for type: StringName in [GameEvent.TURN_ENDED, GameEvent.DRAFT_STARTED, GameEvent.HAND_DEALT]:
		check(EventText.format(GameEvent.make(type, {"player": 0}), ctx).is_empty(), "%s không có dòng log" % type)
