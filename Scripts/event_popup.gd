extends AcceptDialog

@onready var body_label: Label = $VBoxContainer/BodyLabel

var _on_accept: Callable = Callable()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	exclusive = true
	add_theme_font_override("title_font", preload("res://Assets/Fonts/PixelOperator8-Bold.ttf"))
		
	var ok_btn := get_ok_button()
	if ok_btn:
		ok_btn.visible = false
		ok_btn.disabled = true
		ok_btn.focus_mode = Control.FOCUS_NONE
		ok_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var actions := ok_btn.get_parent()
		if actions:
			actions.visible = false
			actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not close_requested.is_connected(_on_close_requested):
		close_requested.connect(_on_close_requested)

func show_event(title: String, body: String, on_accept: Callable) -> void:
	self.title = title
	body_label.text = body
	_on_accept = on_accept

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	popup_centered()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_apply_and_close()

func _on_close_requested() -> void:
	_apply_and_close()

func _apply_and_close() -> void:
	hide()
	if _on_accept.is_valid():
		_on_accept.call()
