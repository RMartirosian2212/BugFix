extends Control

@onready var title_label: Label      = $Panel/VBoxContainer/TitleLabel
@onready var status_label: Label     = $Panel/VBoxContainer/StatusLabel
@onready var seq_box: HBoxContainer  = $Panel/VBoxContainer/SequenceBox
@onready var complete_button: Button = $CompleteButton
@onready var play_timer: Timer       = $PlayTimer
@onready var time_controller         = get_node("/root/Main/TimeController")

@export var key_sounds: Array[AudioStream] = []

const SFX_MIN_INTERVAL_MS := 35
var _key_player: AudioStreamPlayer
var _last_key_ms: int = 0

const SYMBOLS := [
	"A","B","C","D","E","F","G","H","I","J",
	"K","L","M","N","O","P","Q","R","S","T",
	"U","V","W","X","Y","Z",
	"0","1","2","3","4","5","6","7","8","9"
]

const START_LEN := 3
const GOAL_ROUNDS := 3
const HIDE_AFTER_PLAYBACK := true

var sequence: Array[String] = []
var round_idx: int = 1
var show_idx: int = -1
var input_idx: int = 0
var is_playback: bool = false

func _ready() -> void:
	hide()
	set_process_input(false)
	complete_button.visible = false
	complete_button.pressed.connect(_on_complete_pressed)
	play_timer.timeout.connect(_on_play_tick)
	_init_key_sfx()

func start_game() -> void:
	var player = get_node("/root/Main/Player")
	player.is_in_minigame = true

	round_idx = 1
	sequence.clear()
	sequence.resize(START_LEN)
	for i in range(START_LEN):
		sequence[i] = SYMBOLS[randi() % SYMBOLS.size()]

	_redraw_placeholders()
	status_label.text = "Watch the sequence..."
	complete_button.visible = false
	show()
	set_process_input(true)
	_start_playback()

func _start_playback() -> void:
	is_playback = true
	input_idx = 0
	show_idx = -1
	status_label.text = "Watch the sequence..."
	play_timer.wait_time = 0.55
	play_timer.start()

func _on_play_tick() -> void:
	show_idx += 1
	if show_idx >= sequence.size():
		play_timer.stop()
		is_playback = false
		if HIDE_AFTER_PLAYBACK:
			_mask_sequence()
		status_label.text = "Repeat it!"
		return
	for i in range(seq_box.get_child_count()):
		var lbl := seq_box.get_child(i) as Label
		if lbl:
			lbl.add_theme_color_override("font_color", Color.GRAY)
	if show_idx < seq_box.get_child_count():
		var cur := seq_box.get_child(show_idx) as Label
		if cur:
			cur.add_theme_color_override("font_color", Color.WHITE)
			cur.text = sequence[show_idx]

func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if is_playback:
		return
	if event is InputEventKey and event.pressed:
		var char: String = event.as_text().to_upper()
		if char.length() != 1:
			return
		if input_idx >= sequence.size():
			return
		if input_idx >= seq_box.get_child_count():
			return

		_play_key_click()

		var expected := sequence[input_idx]
		var lbl := seq_box.get_child(input_idx) as Label
		if lbl == null:
			return

		lbl.text = char
		if char == expected:
			lbl.add_theme_color_override("font_color", Color.LIME_GREEN)
			input_idx += 1
			if input_idx == sequence.size():
				if round_idx >= GOAL_ROUNDS:
					status_label.text = "Success!"
					complete_button.visible = true
					set_process_input(false)
				else:
					round_idx += 1
					is_playback = true
					input_idx = 0
					await get_tree().create_timer(0.7).timeout
					sequence.append(SYMBOLS[randi() % SYMBOLS.size()])
					_redraw_placeholders()
					_start_playback()
		else:
			lbl.add_theme_color_override("font_color", Color.RED)
			status_label.text = "Wrong! Watch again..."
			is_playback = true
			input_idx = 0
			await get_tree().create_timer(0.7).timeout
			_redraw_placeholders()
			_start_playback()


func _redraw_placeholders() -> void:
	for c in seq_box.get_children():
		c.queue_free()
	for i in range(sequence.size()):
		var l := Label.new()
		l.text = "•"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(24, 24)
		l.add_theme_font_override("font", preload("res://Assets/Fonts/PixelOperator8-Bold.ttf"))
		l.add_theme_color_override("font_color", Color.GRAY)
		seq_box.add_child(l)

func _mask_sequence() -> void:
	for i in range(seq_box.get_child_count()):
		var lbl := seq_box.get_child(i) as Label
		lbl.text = "•"
		lbl.add_theme_color_override("font_color", Color.GRAY)

func _on_complete_pressed() -> void:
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
