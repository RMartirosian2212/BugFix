extends CharacterBody2D

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

var target_position: Vector2 = Vector2.ZERO
var speed: float = 40.0

var direction: String = "down"
var is_moving := false
var is_leaving := false
var has_sit := false
var chair_collision: CollisionShape2D = null
var current_seat_offset: Vector2 = Vector2.ZERO



var employee_name: String

var sitting_animations := {
	Vector2(136, 72): "sit_right",
	Vector2(88, 38): "sit_left"
}

var seat_offsets := {
	Vector2(120, 80): Vector2(136, 72),
	Vector2(96, 56): Vector2(88, 38)
}

signal reached_target

func _ready():
	anim_sprite.z_index = true

func _physics_process(delta):
	if not has_sit and position.distance_to(target_position) > 2:
		is_moving = true
		var move_dir = (target_position - position).normalized()
		velocity = move_dir * speed
		direction = get_direction_name(move_dir)
		if anim_sprite.animation != "walk_" + direction:
			anim_sprite.play("walk_" + direction)
	else:
		if is_moving:
			is_moving = false
			velocity = Vector2.ZERO
			if not is_leaving and seat_offsets	.has(target_position):
				position = seat_offsets[target_position]
				target_position = position
				velocity = Vector2.ZERO
				var chair_node = get_chair_node_for_position(target_position)
				has_sit = true
				if chair_node:
					var chair_collider = chair_node.get_node("StaticBody2D/CollisionShape2D")
					if chair_collider:
						chair_collider.disabled = true
			emit_signal("reached_target")
			if not is_leaving:
				var anim = sitting_animations.get(target_position, "sit_left")
				anim_sprite.play(anim)
			else:
				anim_sprite.play("idle_" + direction)
	move_and_slide()
	z_index = int(global_position.y)



func get_direction_name(vec: Vector2) -> String:
	if abs(vec.x) > abs(vec.y):
		return "right" if vec.x > 0 else "left"
	else:
		return "down" if vec.y > 0 else "up"

func leave_office():
	var seat_position: Vector2 = Vector2.ZERO
	var found := false
	for k in seat_offsets.keys():
		if seat_offsets[k] == position:
			seat_position = k
			current_seat_offset = seat_offsets[k]
			found = true
			break
	if not found:
		var player = get_node("/root/Main/Player")
		if player and player.has_method("free_employee_position"):
			player.free_employee_position(employee_name)
		queue_free()
		return
	is_leaving = true
	has_sit = false
	target_position = seat_position
	reached_target.connect(_on_stand_position_reached)

func _on_stand_position_reached():
	reached_target.disconnect(_on_stand_position_reached)
	anim_sprite.play("idle_" + direction)
	target_position = Vector2(128, 140)
	reached_target.connect(_on_exit_reached)


func _on_exit_reached():
	reached_target.disconnect(_on_exit_reached)
	var chair_node = get_chair_node_for_position(current_seat_offset)
	if chair_node:
		var chair_collider = chair_node.get_node("StaticBody2D/CollisionShape2D")
		if chair_collider:
			chair_collider.disabled = false
	var player = get_node("/root/Main/Player")
	if player and player.has_method("free_employee_position"):
		player.free_employee_position(employee_name)
	queue_free()

func get_chair_node_for_position(pos: Vector2) -> Node:
	match pos:
		Vector2(136, 72):
			return get_node("/root/Main/OfficeTier1/BotChair2")
		Vector2(88, 38):
			return get_node("/root/Main/OfficeTier1/BotChair1")
		_:
			return null
