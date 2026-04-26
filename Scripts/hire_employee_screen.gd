extends Control

@onready var candidate_card_scene = preload("res://Scenes/UI/CandidateCard.tscn")
@onready var candidate_list = $Panel/VBoxContainer/ScrollContainer/CandidateList
@onready var close_button: Button = $Panel/Close
@onready var create_screen: Control = get_parent().get_node("CreateGameScreen")
@onready var player = get_node("/root/Main/Player")
@onready var error_label = $Panel/VBoxContainer/ErrorLabel
@onready var seats_label: Label = $Panel/SeatsLabel
@onready var team_list: VBoxContainer = $Panel/VBoxContainer2
@onready var your_team_label: Label = $Panel/VBoxContainer2/YourTeam
@onready var confirm_fire_dialog: ConfirmationDialog = $Panel/ConfirmFireDialog

const UI_FONT: FontFile = preload("res://Assets/Fonts/PixelOperator8-Bold.ttf")
const UI_FONT_SIZE_MAIN := 14
const UI_FONT_SIZE_SKILLS := 8

var genres = ["RPG", "Shooter", "Visual Novel", "Simulator"]
var candidates = []
var employee_to_fire: Dictionary = {}
var days_since_last_refresh: int = 0

signal employee_hired(employee_data: Dictionary)

var bot_scenes = [
	preload("res://Scenes/Characters/Bots/BotType1.tscn"),
	preload("res://Scenes/Characters/Bots/BotType2.tscn"),
	preload("res://Scenes/Characters/Bots/BotType3.tscn"),
	preload("res://Scenes/Characters/Bots/BotType4.tscn"),
	preload("res://Scenes/Characters/Bots/BotType5.tscn"),
	preload("res://Scenes/Characters/Bots/BotType6.tscn"),
	preload("res://Scenes/Characters/Bots/BotType7.tscn"),
	preload("res://Scenes/Characters/Bots/BotType8.tscn")
]

func _ready():
	populate_candidates()
	populate_team()
	update_seats_label()
	team_list.add_theme_constant_override("separation", 20)
	var time = get_node("/root/Main/TimeController")
	if not time.day_ended.is_connected(_on_day_ended):
		time.day_ended.connect(_on_day_ended)
	confirm_fire_dialog.confirmed.connect(_on_confirm_fire)
	close_button.pressed.connect(func():
		self.visible = false
		create_screen.visible = true
	)

func show_error(text: String):
	error_label.add_theme_font_override("font", UI_FONT)
	error_label.text = text
	error_label.visible = true
	await get_tree().create_timer(2.0).timeout
	error_label.visible = false
	
func populate_candidates():
	candidates.clear()
	for child in candidate_list.get_children():
		candidate_list.remove_child(child)
		child.queue_free()
	for i in range(3):
		var emp = generate_candidate()
		candidates.append(emp)
		add_candidate_to_ui(emp)


func generate_candidate() -> Dictionary:
	var name = ["Zdenek", "Daniel", "Adam", "Robin", "Anna", "Ema"].pick_random()
	var skills = {}
	for genre in genres:
		skills[genre] = randi_range(0, 5)
	var cost = randi_range(100, 500)

	var skin_idx := randi() % bot_scenes.size()
	var skin_path := (bot_scenes[skin_idx] as PackedScene).resource_path

	return {
		"name": name,
		"skills": skills,
		"cost": cost,
		"skin_path": skin_path,
		"xp": 0,
		"level": 1,
		"xp_to_next": 10
	}

func add_candidate_to_ui(employee_data: Dictionary):
	var card = candidate_card_scene.instantiate()
	card.setup(employee_data)

	card.hire_requested.connect(func(emp_data):
		if player.get_free_seats() <= 0:
			show_error("No available desk space!")
			return
			
		player.add_employee(emp_data)
		spawn_employee_bot(emp_data)
		
		card.queue_free()
		populate_team()
		update_seats_label()
		create_screen.recalc_schedule_due_to_team_change()
		self.visible = false
		create_screen.visible = true
		)
	candidate_list.add_child(card)

func update_seats_label():
	var free_seats = player.get_free_seats()
	seats_label.text = "Seats available: %d" % free_seats

func populate_team():
	for child in team_list.get_children():
		if child != your_team_label:
			child.queue_free()

	for emp_var in player.employees:
		var emp: Dictionary = emp_var

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var info := VBoxContainer.new()

		var name: String = str(emp.get("name", "Unknown"))
		var lvl: int = int(emp.get("level", 1))
		var cost: int = int(emp.get("cost", 0))

		var main := Label.new()
		main.text = "%s  |  Level %d  |  Cost: $%d/day" % [name, lvl, cost]
		_apply_font(main, UI_FONT_SIZE_MAIN)
		info.add_child(main)

		var skills_lbl := Label.new()
		var skills_dict: Dictionary = emp.get("skills", {})
		skills_lbl.text = _format_skills(skills_dict)
		_apply_font(skills_lbl, UI_FONT_SIZE_SKILLS, Color(0.8, 0.8, 0.8)) 
		info.add_child(skills_lbl)

		row.add_child(info)

		var fire_btn := Button.new()
		fire_btn.text = "Fire"
		_apply_font(fire_btn)
		fire_btn.pressed.connect(func():
			employee_to_fire = emp
			var compensation: int = cost * 8
			confirm_fire_dialog.dialog_text = "Fire %s and pay $%d compensation?" % [name, compensation]
			confirm_fire_dialog.popup_centered()
		)
		row.add_child(fire_btn)

		team_list.add_child(row)


func fire_employee(emp: Dictionary):
	var compensation = emp.cost * 8
	player.balance -= compensation
	player.update_balance_label()

	player.employees.erase(emp)

	player.assigned_bot_positions.erase(emp.name)

	var office = get_node("/root/Main/OfficeTier1")
	print(office)
	var bot_node = office.get_node_or_null("Bot_%s" % emp.name)
	if bot_node:
		bot_node.leave_office()

	show_error("Fired %s. Paid $%d compensation." % [emp.name, compensation])

	populate_team()
	update_seats_label()
	create_screen.recalc_schedule_due_to_team_change()


func _on_confirm_fire():
	if employee_to_fire.size() == 0:
		return

	var compensation = employee_to_fire.cost * 8
	player.balance -= compensation
	player.update_balance_label()

	player.employees.erase(employee_to_fire)

	player.free_employee_position(employee_to_fire.name)
	var office = get_node("/root/Main/OfficeTier1")
	var bot_node = office.get_node_or_null("Bot_%s" % employee_to_fire.name)
	if bot_node:
		bot_node.leave_office()

	show_error("Fired %s. Paid $%d compensation." % [employee_to_fire.name, compensation])

	populate_team()
	update_seats_label()
	create_screen.recalc_schedule_due_to_team_change()
	employee_to_fire = {}


func _on_day_ended():
	for emp in player.employees:
		player.balance -= emp.cost
	player.balance -= player.office_rent
	player.update_balance_label()
	days_since_last_refresh += 1
	
	if player.balance < 0:
		var game_over_screen = get_node("/root/Main/UI/GameOverScreen")
		game_over_screen.show_game_over(player.max_balance)
		return
	if days_since_last_refresh >= 2:
		populate_candidates()
		days_since_last_refresh = 0
	EventManager.maybe_trigger()

func spawn_employee_bot(emp_data: Dictionary):
	if not emp_data.has("skin_path"):
		var idx := randi() % bot_scenes.size()
		emp_data["skin_path"] = (bot_scenes[idx] as PackedScene).resource_path

	var bot_scene := load(String(emp_data["skin_path"])) as PackedScene
	if bot_scene == null:
		bot_scene = bot_scenes[0]

	var bot = bot_scene.instantiate()

	var player = get_node("/root/Main/Player")
	var target_pos = player.assign_position_to_employee(emp_data.name)

	bot.name = "Bot_%s" % emp_data.name
	bot.position = Vector2(112, 140)
	bot.target_position = target_pos
	bot.employee_name = emp_data.name

	var world = get_node("/root/Main/OfficeTier1")
	world.add_child(bot)
	bot.add_to_group("bots")

func _format_skills(skills: Dictionary) -> String:
	var parts: Array[String] = []
	for g in genres:
		if skills.has(g):
			parts.append("%s %d" % [g, int(skills[g])])
	return String("  |  ").join(PackedStringArray(parts))

func _apply_font(ctrl: Control, size: int = -1, color: Color = Color.WHITE) -> void:
	ctrl.add_theme_font_override("font", UI_FONT)
	if size >= 0:
		ctrl.add_theme_font_size_override("font_size", size)
	if ctrl is Label:
		ctrl.add_theme_color_override("font_color", color)
