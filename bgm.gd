extends AudioStreamPlayer

@export var shuffle := true
@export var loop_playlist := true
@export var tracks: Array[AudioStream] = []

var idx := -1
var started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = "Master"

	if tracks.is_empty():
		push_warning("No tracks assigned")
		return

	if shuffle:
		tracks.shuffle()

	if not finished.is_connected(_on_finished):
		finished.connect(_on_finished)

func _unhandled_input(event: InputEvent) -> void:
	if started:
		return

	if event is InputEventMouseButton and event.pressed:
		started = true
		_play_next()
	elif event is InputEventKey and event.pressed:
		started = true
		_play_next()
	elif event is InputEventScreenTouch and event.pressed:
		started = true
		_play_next()

func _play_next() -> void:
	idx = (idx + 1) % tracks.size()
	stream = tracks[idx]
	play()

func _on_finished() -> void:
	if loop_playlist:
		_play_next()
