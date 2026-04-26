extends Control

@onready var complete_button: Button = $Panel/VBoxContainer/CompleteButton
@onready var time_controller = get_node("/root/Main/TimeController")
@onready var spawn_timer: Timer = $SpawnTimer
@onready var falling_container: Node = $FallingContainer
@onready var status_label: Label = $Panel/VBoxContainer/Label
@onready var score_label: Label = $ScoreLabel

@export var key_sounds: Array[AudioStream] = []

const SFX_MIN_INTERVAL_MS := 35

const SYMBOLS = [
	"A", "B", "C", "D", "E", "F", "G", "H", "I", "J",
	"K", "L", "M", "N", "O", "P", "Q", "R", "S", "T",
	"U", "V", "W", "X", "Y", "Z",
	"1", "2", "3", "4", "5", "6", "7", "8", "9", "0",
]
const CATCH_GOAL = 10

var caught = 0
var fall_speed := 200.0
var _key_player: AudioStreamPlayer
var _last_key_ms: int = 0

func _ready():
	falling_container.set_size(Vector2(928, 448))
	complete_button.pressed.connect(_on_complete_pressed)
	complete_button.visible = false
	spawn_timer.timeout.connect(spawn_symbol)
	hide()
	set_process_input(false)
	_init_key_sfx()

func start_game():
	var player = get_node("/root/Main/Player")
	player.is_in_minigame = true
	caught = 0
	score_label.text = "Score: 0 / %d" % CATCH_GOAL
	status_label.text = "Catch the symbols!"
	complete_button.visible = false

	for child in falling_container.get_children():
		child.queue_free()

	show()
	set_process_input(true)
	spawn_timer.start(0.8)

func _on_complete_pressed():
	time_controller.current_time = time_controller.work_done_time
	time_controller.has_ended_today = false
	var player = get_node("/root/Main/Player")
	player.force_stand_up()
	spawn_timer.stop()
	hide()
	set_process_input(false)
	player.is_in_minigame = false

func spawn_symbol():
	var symbol = SYMBOLS[randi() % SYMBOLS.size()]
	var label = Label.new()
	label.text = symbol
	label.name = "FallingSymbol"
	label.position = Vector2(randi_range(10, 908), 0)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_font_override("font", preload("res://Assets/Fonts/PixelOperator8-Bold.ttf"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(20, 20)
	falling_container.add_child(label)

func _process(delta):
	for label in falling_container.get_children():
		label.position.y += fall_speed * delta
		if label.position.y > 410:
			label.queue_free()

func _input(event):
	if not visible or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		_play_key_click()
		var char = event.as_text().to_upper()
		for label in falling_container.get_children():
			if label is Label and label.text == char:
				caught += 1
				score_label.text = "Score: %d / %d" % [caught, CATCH_GOAL]
				label.queue_free()
				break
		if caught >= CATCH_GOAL:
			spawn_timer.stop()
			status_label.text = "Success!"
			complete_button.visible = true

func _init_key_sfx() -> void:
	_key_player = AudioStreamPlayer.new()
	_key_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_key_player.bus = "Master"
	add_child(_key_player)

	var rand := AudioStreamRandomizer.new()
	for s in key_sounds:
		if s != null:
			var idx := rand.get_streams_count()
			rand.add_stream(idx, s)

	if rand.get_streams_count() == 0:
		push_warning("Keyboard SFX not assigned")
		return

	_key_player.stream = rand

func _play_key_click() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_key_ms < SFX_MIN_INTERVAL_MS:
		return
	_last_key_ms = now

	if _key_player and _key_player.stream:
		_key_player.pitch_scale = randf_range(0.96, 1.06)
		_key_player.play()
