extends Control

@onready var try_again_button: Button = $Panel/TryAgainButton
@onready var description_label: Label = $Panel/DescriptionLabel
@onready var panel: Control = $Panel

func _ready():
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	try_again_button.pressed.connect(_on_try_again_pressed)
	hide()

func show_game_over(max_balance: int):
	description_label.text = "Your company went bankrupt.\nHighest balance: $%d" % max_balance
	show()

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true

	await get_tree().process_frame
	try_again_button.grab_focus()

func _on_try_again_pressed():
	get_tree().paused = false
	get_tree().reload_current_scene()

func _unhandled_input(event):
	if visible:
		accept_event()
