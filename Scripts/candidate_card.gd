extends Panel

@onready var name_label: Label = $VBoxContainer/NameLabel
@onready var skills_label: Label = $VBoxContainer/SkillsLabel
@onready var hire_button: Button = $VBoxContainer/HireButton


var data: Dictionary
signal hire_requested(employee_data: Dictionary)

func _ready():
	if data != null:
		apply_data()

func setup(employee_data: Dictionary):
	data = employee_data
	if is_inside_tree():
		apply_data()

func apply_data():
	name_label.text = "%s - $%d/day" % [data.name, data.cost]

	var skills_text = ""
	for genre in data.skills.keys():
		skills_text += "%s: %d    " % [genre, data.skills[genre]]
	skills_label.text = skills_text.strip_edges()

	hire_button.pressed.connect(func():
		hire_requested.emit(data)
	)
