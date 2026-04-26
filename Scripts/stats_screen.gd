extends Control

@onready var close_button = $Panel/CloseButton
@onready var create_screen: Control = get_parent().get_node("CreateGameScreen")
@onready var budget_graph = $Panel/BudgetGraph

func _ready():
	close_button.pressed.connect(func():
		self.visible = false
		create_screen.visible = true
	)

	budget_graph.set_data(GameStats.get_data())

	if not GameStats.data_changed.is_connected(_on_stats_changed):
		GameStats.data_changed.connect(_on_stats_changed)

func _on_stats_changed():
	budget_graph.set_data(GameStats.get_data())
