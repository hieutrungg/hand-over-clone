extends TestRunner


func _ready() -> void:
	var balance: Dictionary = load_json("res://data/balance.json")
	var players: Dictionary = get_dict(balance, "players")
	check(get_int(balance, "lives") == 2 and get_int(balance, "hands") == 2, "mỗi mạng là một tay: 2 mạng, 2 tay")
	check(get_int(players, "min") == 2, "balance.players.min == 2")
	check(get_int(players, "max") == 5, "balance.players.max == 5")

	var cards: Dictionary = load_json("res://data/cards.json")
	check(get_int(cards, "version") == 1, "cards.version == 1")

	var csv: FileAccess = FileAccess.open("res://i18n/translations.csv", FileAccess.READ)
	check(csv != null, "translations.csv exists")
	if csv != null:
		var header: PackedStringArray = csv.get_csv_line()
		check(header == PackedStringArray(["keys", "en", "vi"]), "translations.csv header is keys,en,vi")

	finish()
