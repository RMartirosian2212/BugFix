extends Node

var rng := RandomNumberGenerator.new()

var chance_per_day: float = 0.40
var current_day: int = 0
var last_fire: Dictionary = {}

func _ready() -> void:
	rng.randomize()

func maybe_trigger() -> void:
	current_day += 1
	if rng.randf() > chance_per_day:
		return

	var player = get_node_or_null("/root/Main/Player")
	var create_screen = get_node_or_null("/root/Main/UI/CreateGameScreen")
	var popup = get_node("/root/Main/UI/EventPopup")
	if player == null or popup == null:
		return

	var events: Array = _build_events(player, create_screen)
	events = events.filter(func(e): return _cooldown_ok(e))
	if events.is_empty():
		return

	var ev: Dictionary = _weighted_pick(events)

	# Подготовка текста/чисел
	match String(ev["type"]):
		"money":
			var amount: int = rng.randi_range(int(ev["min"]), int(ev["max"]))
			ev["amount"] = amount
			ev["body"] = "%s\nYou gain $%d." % [String(ev["body"]), amount]
		"days_delta":
			if create_screen == null or not create_screen.is_developing:
				return
			var d: int = rng.randi_range(int(ev["min_delta"]), int(ev["max_delta"]))
			ev["delta"] = d
			ev["body"] = "%s\nDevelopment time %s by %d day(s)." % [
				String(ev["body"]),
				("decreases" if d < 0 else "increases"),
				abs(d)
			]
		"genre_trend":
			var genres: Array = ["RPG","Shooter","Visual Novel","Simulator"]
			var g: String = genres[rng.randi_range(0, genres.size() - 1)]
			ev["genre"] = g
			ev["body"] = "%s\nTrending genre: %s. Dev speed boost for 5 days." % [String(ev["body"]), g]
		_:
			pass

	popup.show_event(String(ev["title"]), String(ev["body"]), func():
		_apply_event(ev, player, create_screen)
		last_fire[ev["id"]] = current_day
	)

func _build_events(player: Node, create_screen: Node) -> Array:
	return [
		{
			"id":"viral_boost", "title":"Viral Tweet",
			"body":"A post about your game went viral!",
			"type":"money", "min":1200, "max":3500,
			"weight": 8, "cooldown": 3
		},
		{
			"id":"grant_award", "title":"Indie Grant",
			"body":"You received a small indie grant.",
			"type":"money", "min":800, "max":2000,
			"weight": 6, "cooldown": 4
		},
		{
			"id":"bug_outbreak", "title":"Critical Bug Outbreak",
			"body":"A nasty bug set the team back.",
			"type":"days_delta", "min_delta": +1, "max_delta": +3,
			"weight": 6, "cooldown": 4
		},
		{
			"id":"game_jam", "title":"Weekend Game Jam",
			"body":"The team found a smarter solution after a jam.",
			"type":"days_delta", "min_delta": -3, "max_delta": -1,
			"weight": 6, "cooldown": 4
		},
		{
			"id":"market_trend", "title":"Market Trend Shift",
			"body":"Players crave a specific genre right now.",
			"type":"genre_trend",
			"weight": 5, "cooldown": 6
		},
		{
			"id":"legal_fee", "title":"Minor Legal Fee",
			"body":"Paperwork mistake costs you a fee.",
			"type":"money", "min": -1500, "max": -600,
			"weight": 4, "cooldown": 5
		}
	]

func _cooldown_ok(ev: Dictionary) -> bool:
	var id := String(ev["id"])
	var cd := int(ev["cooldown"])
	if not last_fire.has(id):
		return true
	return (current_day - int(last_fire[id])) >= cd

func _weighted_pick(events: Array) -> Dictionary:
	var total := 0
	for e in events:
		total += int(e["weight"])
	var roll := rng.randi_range(1, total)
	var acc := 0
	for e in events:
		acc += int(e["weight"])
		if roll <= acc:
			return e
	return events.back()

func _apply_event(ev: Dictionary, player: Node, create_screen: Node) -> void:
	match String(ev["type"]):
		"money":
			var amount: int = int(ev["amount"])
			player.balance += amount
			player.update_balance_label()

		"days_delta":
			if create_screen != null and create_screen.is_developing and create_screen.has_method("apply_schedule_delta"):
				create_screen.apply_schedule_delta(int(ev["delta"]))

		"genre_trend":
			if player.has_method("apply_genre_trend"):
				player.apply_genre_trend(String(ev["genre"]), 0.25, 5)
		_:
			pass
