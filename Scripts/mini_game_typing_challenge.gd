extends Control

@onready var word_label: Label = $Panel/CenterContainer/VBoxContainer/WordLabel
@onready var word_box: HBoxContainer = $Panel/CenterContainer/VBoxContainer/WordBox
@onready var status_label: Label = $Panel/CenterContainer/VBoxContainer/StatusLabel
@onready var complete_button: Button = $CompleteButton
@onready var time_controller = get_node("/root/Main/TimeController")

@export var key_sounds: Array[AudioStream] = []

const SFX_MIN_INTERVAL_MS := 35

const WORDS: Array[String] = [
	"DEV","TYPE","CODE","GODOT","GAME","BUG","FIX","LOOP","NULL","TRUE",
	"ERROR","CLASS","INPUT","DEBUG","WHILE","BREAK","SCRIPT","OBJECT","SPRITE","VECTOR",
	"PHYSICS","PROJECT","DISPLAY","RENDER","CONTROL","COLLIDE","HANDLER","INTEGER","BOOLEAN","TEXTURE",
	"ARRAY","EXPORT","SIGNAL","METHOD","EXTENDS","OVERRIDE","INSTANCE","STATIC","YIELD","AWAIT",
	"GLOBAL","SCENE","TILEMAP","ANIMATE","INDEX","ROTATE","SCALE","BUTTON","LABEL","CAMERA"
]

const GOAL_COUNT = 3

var current_word: String
var input_index := 0
var words_completed := 0
var _unused_words: Array[String] = []
var _key_player: AudioStreamPlayer
var _last_key_ms: int = 0
var _input_locked := false

func _ready():
	randomize()
	complete_button.pressed.connect(_on_complete_pressed)
	complete_button.visible = false
	hide()
	set_process_input(false)
	_init_key_sfx()

func start_game():
	var player = get_node("/root/Main/Player")
	player.is_in_minigame = true
	words_completed = 0
	status_label.text = ""
	complete_button.visible = false
	_unused_words = WORDS.duplicate()
	_unused_words.shuffle()
	show()
	set_process_input(true)
	next_word()

func next_word():
	input_index = 0

	if _unused_words.is_empty():
		_unused_words = WORDS.duplicate()
		_unused_words.shuffle()

	current_word = _unused_words.pop_back()
	word_label.text = current_word

	for child in word_box.get_children():
		child.queue_free()

	for i in current_word.length():
		var letter_label = Label.new()
		letter_label.text = "_"
		letter_label.name = str(i)
		letter_label.add_theme_font_override("font", preload("res://Assets/Fonts/PixelOperator8-Bold.ttf"))
		letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter_label.custom_minimum_size = Vector2(20, 20)
		word_box.add_child(letter_label)

func _input(event):
	if not visible or not is_visible_in_tree():
		return

	if _input_locked:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.unicode > 0:
		accept_event()
		_play_key_click()

		var typed_char := char(event.unicode).to_upper()

		if input_index >= current_word.length():
			return

		var label = word_box.get_child(input_index)
		label.text = typed_char

		var expected = current_word[input_index]
		if typed_char == expected:
			input_index += 1
			status_label.text = ""

			if input_index == current_word.length():
				words_completed += 1

				if words_completed >= GOAL_COUNT:
					status_label.text = "Success!"
					complete_button.visible = true
					set_process_input(false)
				else:
					_input_locked = true
					status_label.text = "Correct! (%d/%d)" % [words_completed, GOAL_COUNT]
					await get_tree().create_timer(0.8).timeout
					next_word()
					_input_locked = false
		else:
			label.add_theme_color_override("font_color", Color.RED)
			_input_locked = true
			status_label.text = "Wrong! New word..."
			await get_tree().create_timer(0.8).timeout
			next_word()
			_input_locked = false

func _on_complete_pressed():
	time_controller.current_time = time_controller.work_done_time
	time_controller.has_ended_today = false
	var player = get_node("/root/Main/Player")
	player.force_stand_up()
	hide()
	set_process_input(false)
	player.is_in_minigame = false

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
