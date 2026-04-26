extends OptionButton

@export var my_font: Font

func _ready():
	add_theme_font_override("font", my_font)
	var popup = get_popup()
	popup.add_theme_font_override("font", my_font)
