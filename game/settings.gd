class_name GameSettings
extends RefCounted
## Cài đặt người chơi lưu ở user://settings.cfg: âm lượng tổng và ngôn ngữ.

const PATH: String = "user://settings.cfg"

## Ngoại hình đã chọn (xem Wardrobe); rỗng = chưa chọn, dùng mặc định theo ghế.
static var look: Dictionary = {}


static func load_and_apply() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	var saved: Variant = cfg.get_value("audio", "volume", 0.8)
	if saved is float or saved is int:
		var level: float = saved
		set_volume(level)
	var saved_look: Variant = cfg.get_value("player", "look", {})
	if saved_look is Dictionary:
		look = saved_look
	var locale_value: Variant = cfg.get_value("ui", "locale", "")
	var locale: String = locale_value if locale_value is String else ""
	if locale == "en" or locale == "vi":
		TranslationServer.set_locale(locale)


## `linear` trong [0, 1]; 0 là tắt tiếng.
static func set_volume(linear: float) -> void:
	var v: float = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(0, v <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))


static func volume() -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(0))


static func save() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "volume", volume())
	cfg.set_value("ui", "locale", TranslationServer.get_locale().substr(0, 2))
	cfg.set_value("player", "look", look)
	cfg.save(PATH)
