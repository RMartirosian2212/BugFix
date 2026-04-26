extends CharacterBody2D

@export var speed: float = 75.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var e_prompt: Sprite2D = get_node("../OfficeTier1/BossChair/EPrompt")
@onready var e_prompt_door: Sprite2D = get_node("../OfficeTier1/Door/EPromptDoor")
@onready var collision_shape = get_node("../OfficeTier1/BossChair/StaticBody2D/CollisionShape2D")
@onready var game_screen: Control = get_node("../UI/CreateGameScreen")
@onready var hire_screen = get_node("../UI/HireEmployeeScreen")
@onready var stats_screen = get_node("../UI/StatsScreen")

const COST_PER_SKILL_POINT: int = 15
const MAX_COST_MULT: float = 1.6
const XP_PER_LEVEL: int = 5
const MAX_SKILL: int = 6


var employee_positions := {}
var occupied_bot_positions := []

var total_seats: int = 3     
var reserved_seats: int = 1  
var employees: Array = []   

var balance: int = 10000
var max_balance: int = 10000
var office_rent: int = 250


var is_developing = false
var is_near_chair: bool = false
var is_sitting: bool = false
var is_near_door: bool = false
var is_in_minigame: bool = false
var has_worked_today: bool = false

var chair_position: Vector2

func _ready():
	anim_sprite.z_as_relative = true
	has_worked_today = false
	var time = get_node("/root/Main/TimeController")
	if not time.day_ended.is_connected(_on_day_ended):
		time.day_ended.connect(_on_day_ended)
	e_prompt.visible = false
	e_prompt_door.visible = false
	update_balance_label()
	for node in get_tree().get_nodes_in_group("interactable_chair"):
		if node is Area2D:
			node.body_entered.connect(on_chair_area_entered)
			node.body_exited.connect(on_chair_area_exited)
	for node in get_tree().get_nodes_in_group("interactable_door"):
		if node is Area2D:
			node.body_entered.connect(func(body):
				if body == self:
					is_near_door = true
					e_prompt_door.visible = true
			)
			node.body_exited.connect(func(body):
				if body == self:
					is_near_door = false
					e_prompt_door.visible = false 
			)


func _physics_process(_delta):
	if Input.is_action_just_pressed("interact"):
		if is_near_door:
			_on_day_end_requested()
		elif is_sitting:
			stand_up()
		elif is_near_chair:
			sit_down()

	if is_sitting:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var input_vector = Vector2(
		Input.get_action_strength("walk_right") - Input.get_action_strength("walk_left"),
		Input.get_action_strength("walk_down") - Input.get_action_strength("walk_up")
	)

	if input_vector.length() > 0:
		input_vector = input_vector.normalized()
		play_walk_animation(input_vector)
	else:
		play_idle_animation()

	velocity = input_vector * speed
	z_index = int(global_position.y)
	move_and_slide()

func play_walk_animation(direction: Vector2):
	if abs(direction.x) > abs(direction.y):
		if direction.x > 0:
			anim_sprite.play("walk_right")
		else:
			anim_sprite.play("walk_left")
	else:
		if direction.y > 0:
			anim_sprite.play("walk_down")
		else:
			anim_sprite.play("walk_up")

func play_idle_animation():
	match anim_sprite.animation:
		"walk_down":
			anim_sprite.play("idle_down")
		"walk_up":
			anim_sprite.play("idle_up")
		"walk_left":
			anim_sprite.play("idle_left")
		"walk_right":
			anim_sprite.play("idle_right")

func on_chair_area_entered(body):
	if body == self:
		e_prompt.visible = true
		is_near_chair = true

func on_chair_area_exited(body):
	if body == self:
		e_prompt.visible = false
		is_near_chair = false

func sit_down():
	is_sitting = true
	collision_shape.disabled = true
	e_prompt.visible = false
	var sit_point: Marker2D = get_node("../OfficeTier1/BossChair/SitPoint")
	chair_position = sit_point.global_position
	anim_sprite.z_index = 10
	global_position = chair_position
	velocity = Vector2.ZERO
	anim_sprite.play("sit_left")
	game_screen.visible = true
	game_screen.refresh_ui();
	if not game_screen.development_finished.is_connected(_on_development_finished):
		game_screen.development_finished.connect(_on_development_finished)
	game_screen.refresh_ui()

func stand_up():
	if is_developing or is_in_minigame:
		return
	is_sitting = false
	game_screen.visible = false
	hire_screen.visible = false
	stats_screen.visible = false
	anim_sprite.z_index = 9
	anim_sprite.play("idle_down")
	collision_shape.disabled = false
	global_position.y -= 10
	
func _on_development_finished(revenue: int):
	balance += revenue
	if balance > max_balance:
		max_balance = balance
	update_balance_label()
	print("From the game you earned: $" + str(revenue))

func get_free_seats() -> int:
	return total_seats - reserved_seats - employees.size()

func add_employee(emp: Dictionary):
	if not emp.has("base_cost"):
		emp["base_cost"] = int(emp.get("cost", 100))
	if not emp.has("xp"):          emp["xp"] = 0
	if not emp.has("level"):       emp["level"] = 1
	if not emp.has("xp_to_next"):  emp["xp_to_next"] = XP_PER_LEVEL
	if not emp.has("skills"):      emp["skills"] = {}
	employees.append(emp	)
	print("Hired:", emp.name)

func _on_day_ended():
	if is_sitting:
		stand_up()
	await get_tree().process_frame
	global_position = Vector2(112, 128)

	var create_screen := get_node("/root/Main/UI/CreateGameScreen")
	if has_worked_today and create_screen and create_screen.is_developing:
		var leveled := _grant_daily_xp(create_screen.current_genre)
		if leveled.size() > 0:
			var lines: Array[String] = []
			for info in leveled:
				lines.append("%s: +1 %s (now %d)" % [
					String(info["name"]),
					String(info["genre"]),
					int(info["new"])
				])
			var popup = get_node_or_null("/root/Main/UI/EventPopup")
			if popup:
				popup.show_event(
					"Skill Up!",
					"Your team improved today:\n" + "\n".join(lines),
					func(): pass
				)
			else:
				print_rich("[b]Skill Up![/b]\n" + "\n".join(lines))
			if create_screen.has_method("recalc_schedule_due_to_team_change"):
				create_screen.recalc_schedule_due_to_team_change()
	has_worked_today = false
	game_screen.refresh_ui()

	var stats = get_node("/root/GameStats")
	stats.record_day(balance)

	for bot in get_tree().get_nodes_in_group("bots"):
		bot.queue_free()

	occupied_bot_positions.clear()
	employee_positions.clear()

	var office = get_node("/root/Main/OfficeTier1")
	for chair_name in ["BotChair1", "BotChair2"]:
		var chair = office.get_node_or_null(chair_name)
		if chair:
			var col := chair.get_node_or_null("StaticBody2D/CollisionShape2D")
			if col:
				col.disabled = false

	var time = get_node("/root/Main/TimeController")
	time.reset_day()

	await get_tree().process_frame

	var hire_screen = get_node("/root/Main/UI/HireEmployeeScreen")
	for emp in employees:
		hire_screen.spawn_employee_bot(emp)



func _on_day_end_requested():
	var time = get_node("/root/Main/TimeController")
	if time.has_ended_today:
		return
	time.end_day()

func update_balance_label():
	var balance_label = get_node("/root/Main/UI/BalanceLabel")
	balance_label.text = "Balance: $%d" % balance

func force_stand_up():
	is_sitting = false
	game_screen.visible = false
	hire_screen.visible = false
	anim_sprite.z_index = 9
	anim_sprite.play("idle_down")
	collision_shape.disabled = false
	global_position.y -= 10


func assign_position_to_employee(emp_name: String) -> Vector2:
	var possible_positions = [
		Vector2(120, 80),
		Vector2(96, 56),
	]

	for pos in possible_positions:
		if not occupied_bot_positions.has(pos):
			occupied_bot_positions.append(pos)
			employee_positions[emp_name] = pos
			return pos

	return Vector2.ZERO

func free_employee_position(emp_name: String):
	if employee_positions.has(emp_name):
		var pos = employee_positions[emp_name]
		occupied_bot_positions.erase(pos)
		employee_positions.erase(emp_name)


func _grant_daily_xp(current_genre: String) -> Array[Dictionary]:
	var leveled: Array[Dictionary] = []
	for i in range(employees.size()):
		var emp: Dictionary = employees[i]
		if not emp.has("xp"):     emp["xp"] = 0
		if not emp.has("skills"): emp["skills"] = {}

		emp["xp"] = int(emp["xp"]) + 1

		if int(emp["xp"]) >= XP_PER_LEVEL:
			var cur: int = int(emp["skills"].get(current_genre, 0))
			if cur < MAX_SKILL:
				cur += 1
				emp["skills"][current_genre] = cur
				_apply_salary_growth(emp, 1)

				leveled.append({
					"name": String(emp.get("name", "")),
					"genre": current_genre,
					"new": cur
				})
			emp["xp"] = int(emp["xp"]) - XP_PER_LEVEL
	return leveled


func _apply_salary_growth(emp: Dictionary, skill_points_delta: int) -> void:
	if skill_points_delta <= 0:
		return
	var base_cost: int = int(emp.get("base_cost", emp.get("cost", 100)))
	var cur_cost:  int = int(emp.get("cost", base_cost))
	var bumped:    int = cur_cost + COST_PER_SKILL_POINT * skill_points_delta
	var cap:       int = int(round(float(base_cost) * MAX_COST_MULT))
	emp["cost"] = min(bumped, cap)
