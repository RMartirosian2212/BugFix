extends AcceptDialog
@onready var content: RichTextLabel = $Content

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	exclusive = true
	content.bbcode_enabled = true
	var ok := get_ok_button()
	if ok: ok.visible = false; ok.disabled = true; ok.get_parent().visible = false

func show_reviews(result: Dictionary) -> void:
	self.title = "Ratings: \"%s\"" % String(result.get("title", result.get("genre", "Game")))
	var bb := ""
	for r in result["reviews"]:
		var score: int = int(r["score"])
		var stars5 := int(round(score / 2.0))
		var stars := "★".repeat(stars5) + "☆".repeat(5 - stars5)
		bb += "[b]%d[/b]  %s\n%s\n[i]… %s[/i]\n\n" % [score, stars, String(r["comment"]), String(r["name"])]
	bb += "[b]Average:[/b] %d/10\n" % int(result["avg"])
	bb += "[b]Revenue forecast:[/b] $%d" % int(result["revenue"])

	content.bbcode_text = bb
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	popup_centered()

	await close_requested
