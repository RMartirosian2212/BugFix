extends Control

@onready var hire_screen: Control = get_parent().get_node("HireEmployeeScreen")
@onready var stats_screen: Control = get_parent().get_node("StatsScreen")
@onready var stats_button: Button = $Panel/StatsButton
@onready var option_button: OptionButton = $Panel/VBoxContainer/OptionButton
@onready var progress_bar: ProgressBar = $Panel/VBoxContainer/ProgressBar
@onready var button: Button = $Panel/VBoxContainer/Button
@onready var estimation_label: Label = $Panel/VBoxContainer/EstimationLabel
@onready var hire_button: Button = $Panel/HireButton
@onready var mini_game_symbol: Control = get_node("/root/Main/UI/MiniGame_SymbolCatch")
@onready var mini_game_typing: Control = get_node("/root/Main/UI/MiniGame_TypingChallenge")
@onready var mini_game_sequence: Control = get_node("/root/Main/UI/MiniGame_SequenceRepeat")
@onready var start_work_button: Button = $Panel/VBoxContainer/StartWorkButton
@onready var review_popup: AcceptDialog = get_node("/root/Main/UI/ReviewPopup")


signal development_finished(revenue: int)

var planned_days: int = 0
var is_developing = false
var current_genre: String = ""
var days_needed: int = 0
var days_passed: int = 0
var progress_counted_today: bool = false
var graphics_choice: int = -1
var stage1_shown: bool = false
var stage1_values: Vector3i = Vector3i(30, 40, 30) # Engine / Gameplay / Story
var stage2_shown: bool = false
var stage2_values: Vector3i = Vector3i(30, 40, 30) # Dialogs / Level Design / AI
var stage3_shown: bool = false
var stage3_values: Vector3i = Vector3i(25, 50, 25) # World / Graphics / Sound
var stage_picks_by_genre: Dictionary = {}


const GENRE_BASE_DAYS := {
	"RPG": 26,
	"Shooter": 22,
	"Visual Novel": 13,
	"Simulator": 18
}


const GRAPHICS_STAGE := {
	"title": "Features - Graphics",
	"question": "Select graphics:",
	"options": [
		{"name": "2D graphics (0 days)",  "extra_days": 0},
		{"name": "3D graphics (+6 days)", "extra_days": 6}
	]
}

const STAGE_BUDGET := 100
const STAGE_MIN := 0
const STAGE_MAX := 100

var _rebalancing := false


func _ready():
	progress_bar.visible = false
	option_button.clear()
	option_button.add_item("RPG")
	option_button.add_item("Shooter")
	option_button.add_item("Visual Novel")
	option_button.add_item("Simulator")
	option_button.item_selected.connect(_on_genre_selected)
	start_work_button.pressed.connect(_on_start_work_pressed)
	start_work_button.visible = false
	_on_genre_selected(option_button.selected)
	hire_button.pressed.connect(_on_HireButton_pressed)
	refresh_ui()
	var time := get_node("/root/Main/TimeController")
	if not time.day_ended.is_connected(_on_day_ended):
		time.day_ended.connect(_on_day_ended)


func _on_HireButton_pressed():
	self.visible = false
	hire_screen.visible = true

func _on_button_pressed():
	current_genre = option_button.get_item_text(option_button.selected)
	days_needed = calculate_development_time(current_genre)
	planned_days = days_needed 
	days_passed = 0
	is_developing = true
	progress_counted_today = false

	option_button.disabled = true
	button.disabled = true
	progress_bar.visible = true
	progress_bar.max_value = days_needed
	progress_bar.value = 0
	estimation_label.text = "Days left: %d" % days_needed
	start_work_button.visible = true
	refresh_ui()
	await _show_graphics_choice()
	stage1_shown = false
	stage2_shown = false
	stage3_shown = false


func calculate_development_time(genre: String) -> int:
	var base_days: int = int(GENRE_BASE_DAYS.get(genre, 28))

	var player = get_node("/root/Main/Player")
	var team: Array = player.employees.duplicate()
	team.append({"skills": {"RPG": 1, "Shooter": 1, "Visual Novel": 1, "Simulator": 1}})
	var genre_skills: Array[int] = []
	for emp in team:
		if emp is Dictionary and emp.has("skills") and emp.skills.has(genre):
			genre_skills.append(int(emp.skills[genre]))

	if genre_skills.is_empty():
		return max(base_days + 6, 12)

	genre_skills.sort()
	genre_skills.reverse() 

	var weights: Array[float] = [1.0, 0.85, 0.7, 0.5, 0.35]
	var eff_skill: float = 0.0
	for i in range(genre_skills.size()):
		var w: float = 0.2
		if i < weights.size():
			w = weights[i]
		eff_skill += float(genre_skills[i]) * w

	var team_size: int = genre_skills.size()
	var coordination: float = 1.0 + float(max(0, team_size - 4)) * 0.03 

	var adjusted: float = float(base_days) / (1.0 + eff_skill * 0.12)
	adjusted *= coordination

	var days: int = int(round(adjusted))
	if days < 7:
		days = 7
	return days


func advance_day(successful := false):
	if not is_developing:
		return
	
	if progress_counted_today:
		return
	progress_counted_today = true
	
	days_passed += 1
	if successful:
		days_needed = max(days_needed - 1, days_passed)
	
	progress_bar.value = days_passed

	var days_left = max(days_needed - days_passed, 0)
	estimation_label.text = "Days left: %d" % days_left

	if days_passed >= days_needed:
		finish_development()



func finish_development():
	is_developing = false
	progress_bar.visible = false
	hide()

	var player = get_node("/root/Main/Player")
	var team: Array = player.employees.duplicate()
	team.append({"skills": {"RPG": 1, "Shooter": 1, "Visual Novel": 1, "Simulator": 1}})

	var picks: Dictionary = get_stage_picks_for_genre(current_genre)

	var result: Dictionary = CriticReviews.generate(
		current_genre,
		team,
		days_passed,
		planned_days,
		current_genre,
		picks,
		graphics_choice
	)

	await review_popup.show_reviews(result)

	var revenue: int = int(result["revenue"])
	development_finished.emit(revenue)

	button.disabled = false
	option_button.disabled = false

	days_passed = 0
	days_needed = 0
	progress_counted_today = false
	start_work_button.visible = false
	progress_bar.value = 0
	
	stage1_shown = false
	stage1_values = Vector3i(30, 40, 30)
	stage2_shown = false
	stage2_values = Vector3i(30, 40, 30)
	stage3_shown = false
	stage3_values = Vector3i(25, 50, 25)
	_refresh_estimate_for_selected_genre()


func _on_genre_selected(index: int):
	var genre = option_button.get_item_text(index)
	var estimated_days = calculate_development_time(genre)
	estimation_label.text = "Estimated time: %d days" % estimated_days
	
func _on_start_work_pressed():
	var player = get_node("/root/Main/Player")
	if player.has_worked_today:
		start_work_button.disabled = true
		return
	await _maybe_show_stage1_before_work()
	await _maybe_show_stage2_before_work()
	await _maybe_show_stage3_before_work()
	player.has_worked_today = true
	start_work_button.disabled = true
	self.visible = false

	match randi() % 3:
		0:
			mini_game_symbol.visible = true
			mini_game_symbol.start_game()
		1:
			mini_game_typing.visible = true
			mini_game_typing.start_game()
		2:
			mini_game_sequence.visible = true
			mini_game_sequence.start_game()

	
func refresh_ui():
	var player = get_node("/root/Main/Player")
	if is_developing and not player.has_worked_today:
		start_work_button.disabled = false
	else:
		start_work_button.disabled = true


func _on_stats_button_pressed():
	self.visible = false
	stats_screen.visible = true

func _on_day_ended():
	if not is_developing:
		return
	var player = get_node("/root/Main/Player")
	if player.has_worked_today and not progress_counted_today:
		advance_day(false)
	progress_counted_today = false

func apply_schedule_delta(delta: int) -> void:
	if not is_developing:
		return

	days_needed = max(days_passed, days_needed + delta)

	planned_days = max(days_passed, planned_days + delta)

	progress_bar.max_value = max(progress_bar.value, days_needed)

	var days_left: int = max(days_needed - days_passed, 0)
	estimation_label.text = "Days left: %d" % days_left


func recalc_schedule_due_to_team_change() -> void:
	var genre: String = option_button.get_item_text(option_button.selected)

	if not is_developing:
		var est: int = calculate_development_time(genre)
		estimation_label.text = "Estimated time: %d days" % est
		planned_days = est
		return

	var D0: float = float(planned_days)
	if D0 <= 0.0:
		D0 = float(days_needed) if days_needed > 0 else float(calculate_development_time(current_genre))

	var progress_frac: float = clamp(float(days_passed) / D0, 0.0, 0.999)

	var D_new: float = float(calculate_development_time(current_genre))
	var computed_remaining: int = int(ceil((1.0 - progress_frac) * D_new))

	var prev_remaining: int = max(days_needed - days_passed, 0)
	var alpha: float = 0.5
	var blended_remaining: int = int(round(lerp(float(prev_remaining), float(computed_remaining), alpha)))
	var new_remaining: int = blended_remaining

	days_needed = max(days_passed, days_passed + new_remaining)
	progress_bar.max_value = float(days_needed)
	progress_bar.value = float(days_passed)

	var days_left: int = max(days_needed - days_passed, 0)
	estimation_label.text = "Days left: %d" % days_left


func _refresh_estimate_for_selected_genre() -> void:
	var genre := option_button.get_item_text(option_button.selected)
	var est := calculate_development_time(genre)
	planned_days = est
	estimation_label.text = "Estimated time: %d days" % est

func _show_graphics_choice() -> void:
	var dlg: AcceptDialog = AcceptDialog.new()
	dlg.title = "Features - Graphics"
	dlg.exclusive = true
	dlg.unresizable = true
	dlg.min_size = Vector2(600, 300)

	dlg.close_requested.connect(func(): dlg.call_deferred("show"))
	dlg.visibility_changed.connect(func():
		if is_instance_valid(dlg) and not dlg.visible:
			dlg.call_deferred("show")
	)

	var ui_font := preload("res://Assets/Fonts/PixelOperator8-Bold.ttf")
	dlg.add_theme_font_override("title_font", ui_font)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)

	var q := Label.new()
	q.text = "Choose graphics:"
	q.add_theme_font_override("font", ui_font)
	vb.add_child(q)

	var opt := OptionButton.new()
	opt.add_item("2D graphics (0 days)")
	opt.add_item("3D graphics (+6 days)")
	opt.select(0)
	opt.add_theme_font_override("font", ui_font)
	opt.get_popup().add_theme_font_override("font", ui_font)
	vb.add_child(opt)

	dlg.add_child(vb)
	add_child(dlg)

	dlg.get_ok_button().text = "Select"
	dlg.get_ok_button().add_theme_font_override("font", ui_font)

	dlg.popup_centered()
	await dlg.confirmed

	var idx: int = opt.get_selected()
	graphics_choice = idx
	var extra_days: int = 6 if idx == 1 else 0
	if extra_days != 0:
		apply_schedule_delta(extra_days)

	dlg.queue_free()




func _on_dialog_close_requested(dlg: Window) -> void:
	if is_instance_valid(dlg):
		dlg.call_deferred("show")

func _on_dialog_gui_input(event: InputEvent, dlg: Window) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_tree().set_input_as_handled()
		dlg.call_deferred("show")

func _on_dialog_canceled(dlg: Window) -> void:
	if is_instance_valid(dlg):
		dlg.call_deferred("show")



func _on_graphics_dialog_close_requested(dlg: Window) -> void:
	if is_instance_valid(dlg):
		dlg.call_deferred("show")

func _progress_fraction() -> float:
	var denom := (days_needed if days_needed > 0 else planned_days)
	if denom <= 0:
		return 0.0
	return clamp(float(days_passed) / float(denom), 0.0, 1.0)

func _maybe_show_stage1_before_work() -> void:
	if not is_developing:
		return
	if stage1_shown:
		return
	var f := _progress_fraction()
	if f >= 0.15 and f <= 0.35:
		await _show_stage1_dialog()
		stage1_shown = true

func _show_stage1_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "Development Stage 1"
	dlg.exclusive = true
	dlg.unresizable = true
	dlg.min_size = Vector2(720, 420)

	var ui_font := preload("res://Assets/Fonts/PixelOperator8-Bold.ttf")
	dlg.add_theme_font_override("title_font", ui_font)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	var genre_lbl := Label.new()
	genre_lbl.text = "Genre: %s" % current_genre
	genre_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	genre_lbl.add_theme_font_override("font", ui_font)
	root.add_child(genre_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 32)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER

	var engine := _make_stage_column(cols, "Engine", ui_font, stage1_values.x)
	var gameplay := _make_stage_column(cols, "Gameplay", ui_font, stage1_values.y)
	var story := _make_stage_column(cols, "Story / Quests", ui_font, stage1_values.z)
	root.add_child(cols)

	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_override("font", ui_font)
	root.add_child(info)
	
	_wire_stage_sliders([engine, gameplay, story] as Array[VSlider], info)
	
	dlg.add_child(root)
	add_child(dlg)

	dlg.close_requested.connect(Callable(self, "_on_graphics_dialog_close_requested").bind(dlg))

	dlg.get_ok_button().text = "OK"
	dlg.get_ok_button().add_theme_font_override("font", ui_font)


	dlg.popup_centered()
	await dlg.confirmed
	
	stage1_values = Vector3i(int(engine.value), int(gameplay.value), int(story.value))
	_save_stage_values(1, stage1_values)
	_debug_print_stage(1, stage1_values)
	dlg.queue_free()


func _make_stage_column(parent: HBoxContainer, title: String, fnt: Font, default_value: int) -> VSlider:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var s := VSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.value = clamp(default_value, 0, 100)
	s.custom_minimum_size = Vector2(48, 220)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(s)

	var lab := Label.new()
	lab.text = title
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.add_theme_font_override("font", fnt)
	col.add_child(lab)

	parent.add_child(col)
	return s

func _maybe_show_stage2_before_work() -> void:
	if not is_developing:
		return
	if stage2_shown:
		return
	var f := _progress_fraction()
	if f >= 0.40 and f <= 0.65:
		await _show_stage2_dialog()
		stage2_shown = true

func _show_stage2_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "Development Stage 2"
	dlg.exclusive = true
	dlg.unresizable = true
	dlg.min_size = Vector2(720, 420)

	var ui_font := preload("res://Assets/Fonts/PixelOperator8-Bold.ttf")
	dlg.add_theme_font_override("title_font", ui_font)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical   = Control.SIZE_EXPAND_FILL

	var genre_lbl := Label.new()
	genre_lbl.text = "Genre: %s" % current_genre
	genre_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	genre_lbl.add_theme_font_override("font", ui_font)
	root.add_child(genre_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 32)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER

	var dialogs_slider := _make_stage_column(cols, "Dialogs", ui_font, stage2_values.x)
	var level_design_slider := _make_stage_column(cols, "Level Design", ui_font, stage2_values.y)
	var ai_slider := _make_stage_column(cols, "AI", ui_font, stage2_values.z)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical   = Control.SIZE_EXPAND_FILL

	var middle := CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	middle.add_child(cols)

	margin.add_child(middle)
	root.add_child(margin)
	
	var info2 := Label.new()
	info2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info2.add_theme_font_override("font", ui_font)
	root.add_child(info2)

	_wire_stage_sliders(
	[dialogs_slider, level_design_slider, ai_slider] as Array[VSlider],
	info2)
	dlg.add_child(root)
	add_child(dlg)

	dlg.close_requested.connect(Callable(self, "_on_graphics_dialog_close_requested").bind(dlg))

	dlg.get_ok_button().text = "OK"
	dlg.get_ok_button().add_theme_font_override("font", ui_font)

	dlg.popup_centered()
	await dlg.confirmed
	stage2_values = Vector3i(
		int(dialogs_slider.value),
		int(level_design_slider.value),
		int(ai_slider.value)
	)
	_save_stage_values(2, stage2_values)
	_debug_print_stage(2, stage2_values)
	dlg.queue_free()

func _maybe_show_stage3_before_work() -> void:
	if not is_developing:
		return
	if stage3_shown:
		return
	var f := _progress_fraction()
	if f >= 0.70 and f <= 1:
		await _show_stage3_dialog()
		stage3_shown = true

func _show_stage3_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "Development Stage 3"
	dlg.exclusive = true
	dlg.unresizable = true
	dlg.min_size = Vector2(720, 420)

	var ui_font := preload("res://Assets/Fonts/PixelOperator8-Bold.ttf")
	dlg.add_theme_font_override("title_font", ui_font)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical   = Control.SIZE_EXPAND_FILL

	var genre_lbl := Label.new()
	genre_lbl.text = "Genre: %s" % current_genre
	genre_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	genre_lbl.add_theme_font_override("font", ui_font)
	root.add_child(genre_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 32)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER

	var world_slider   := _make_stage_column(cols, "World Design", ui_font, stage3_values.x)
	var graphics_slider:= _make_stage_column(cols, "Graphics", ui_font, stage3_values.y)
	var sound_slider   := _make_stage_column(cols, "Sound", ui_font, stage3_values.z)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical   = Control.SIZE_EXPAND_FILL

	var middle := CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	middle.add_child(cols)

	margin.add_child(middle)
	root.add_child(margin)
	
	var info3 := Label.new()
	info3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info3.add_theme_font_override("font", ui_font)
	root.add_child(info3)

	_wire_stage_sliders(
		[world_slider, graphics_slider, sound_slider] as Array[VSlider],
		info3)

	dlg.add_child(root)
	add_child(dlg)

	dlg.close_requested.connect(Callable(self, "_on_graphics_dialog_close_requested").bind(dlg))

	dlg.get_ok_button().text = "OK"
	dlg.get_ok_button().add_theme_font_override("font", ui_font)

	dlg.popup_centered()
	await dlg.confirmed

	stage3_values = Vector3i(
		int(world_slider.value),
		int(graphics_slider.value),
		int(sound_slider.value)
	)
	
	_save_stage_values(3, stage3_values)
	_debug_print_stage(3, stage3_values)
	_print_all_picks_for_current_genre()  

	dlg.queue_free()

func _cmp_slider_desc(a: int, b: int, sliders: Array[VSlider]) -> bool:
	return int(sliders[a].value) > int(sliders[b].value)

func _cmp_slider_asc(a: int, b: int, sliders: Array[VSlider]) -> bool:
	return int(sliders[a].value) < int(sliders[b].value)


func _wire_stage_sliders(sliders: Array[VSlider], info_label: Label = null) -> void:
	for i in range(sliders.size()):
		sliders[i].value_changed.connect(
			Callable(self, "_on_stage_slider_changed").bind(sliders, i, info_label)
		)
	if info_label:
		_update_stage_info(info_label, sliders)


func _on_stage_slider_changed(
	_v: float,
	sliders: Array[VSlider],
	changed_idx: int,
	info_label: Label = null
) -> void:
	if _rebalancing:
		return
	_rebalancing = true

	for s: VSlider in sliders:
		s.value = clampi(int(s.value), STAGE_MIN, STAGE_MAX)

	var sum_now: int = 0
	for s: VSlider in sliders:
		sum_now += int(s.value)

	if sum_now > STAGE_BUDGET:
		var delta: int = sum_now - STAGE_BUDGET
		var others: Array[int] = []
		for i in range(sliders.size()):
			if i != changed_idx:
				others.append(i)
		others.sort_custom(Callable(self, "_cmp_slider_desc").bind(sliders))
		for idx in others:
			if delta <= 0: break
			var can: int = int(sliders[idx].value) - STAGE_MIN
			if can <= 0: continue
			var take: int = min(delta, can)
			sliders[idx].set_block_signals(true)
			sliders[idx].value = int(sliders[idx].value) - take
			sliders[idx].set_block_signals(false)
			delta -= take
		if delta > 0:
			var s: VSlider = sliders[changed_idx]
			s.set_block_signals(true)
			s.value = int(s.value) - delta
			s.set_block_signals(false)

	elif sum_now < STAGE_BUDGET:
		var delta: int = STAGE_BUDGET - sum_now
		var others: Array[int] = []
		for i in range(sliders.size()):
			if i != changed_idx:
				others.append(i)
		others.sort_custom(Callable(self, "_cmp_slider_asc").bind(sliders))
		for idx in others:
			if delta <= 0: break
			var can: int = STAGE_MAX - int(sliders[idx].value)
			if can <= 0: continue
			var give: int = min(delta, can)
			sliders[idx].set_block_signals(true)
			sliders[idx].value = int(sliders[idx].value) + give
			sliders[idx].set_block_signals(false)
			delta -= give
		if delta > 0:
			var s: VSlider = sliders[changed_idx]
			s.set_block_signals(true)
			s.value = min(STAGE_MAX, int(s.value) + delta)
			s.set_block_signals(false)

	if info_label:
		_update_stage_info(info_label, sliders)
	_rebalancing = false


func _update_stage_info(lbl: Label, sliders: Array[VSlider]) -> void:
	var sum_now: int = 0
	for s: VSlider in sliders:
		sum_now += int(s.value)

func _save_stage_values(stage: int, values: Vector3i) -> void:
	var genre: String = current_genre
	var g: Dictionary = stage_picks_by_genre.get(genre, {}) as Dictionary
	match stage:
		1:
			g["stage1"] = {
				"engine": values.x,
				"gameplay": values.y,
				"story": values.z
			}
		2:
			g["stage2"] = {
				"dialogs": values.x,
				"level_design": values.y,
				"ai": values.z
			}
		3:
			g["stage3"] = {
				"world": values.x,
				"graphics": values.y,
				"sound": values.z
			}
	stage_picks_by_genre[genre] = g

func _debug_print_stage(stage: int, v: Vector3i) -> void:
	match stage:
		1:
			print("[", current_genre, "] Stage1 -> Engine=", v.x, "%  Gameplay=", v.y, "%  Story=", v.z, "%")
		2:
			print("[", current_genre, "] Stage2 -> Dialogs=", v.x, "%  LevelDesign=", v.y, "%  AI=", v.z, "%")
		3:
			print("[", current_genre, "] Stage3 -> World=", v.x, "%  Graphics=", v.y, "%  Sound=", v.z, "%")

func get_stage_picks_for_genre(genre: String) -> Dictionary:
	return stage_picks_by_genre.get(genre, {}) as Dictionary

func _dget(d: Dictionary, k: String, def: int = 0) -> int:
	var v: int = def
	if d.has(k):
		v = int(d[k])
	return v

func _print_all_picks_for_current_genre() -> void:
	var g := current_genre
	var picks: Dictionary = get_stage_picks_for_genre(g)

	var s1: Dictionary = picks.get("stage1", {}) as Dictionary
	var s2: Dictionary = picks.get("stage2", {}) as Dictionary
	var s3: Dictionary = picks.get("stage3", {}) as Dictionary

	var out := "[" + g + "] All stage picks:\n"
	out += "Stage 1 -> Engine=" + str(_dget(s1, "engine")) + "%;  "
	out += "Gameplay=" + str(_dget(s1, "gameplay")) + "%;  "
	out += "Story=" + str(_dget(s1, "story")) + "%\n"

	out += "Stage 2 -> Dialogs=" + str(_dget(s2, "dialogs")) + "%;  "
	out += "LevelDesign=" + str(_dget(s2, "level_design")) + "%;  "
	out += "AI=" + str(_dget(s2, "ai")) + "%\n"

	out += "Stage 3 -> World=" + str(_dget(s3, "world")) + "%;  "
	out += "Graphics=" + str(_dget(s3, "graphics")) + "%;  "
	out += "Sound=" + str(_dget(s3, "sound")) + "%"

	print(out)

func _on_dialog_keep_open(dlg: Window) -> void:
	if is_instance_valid(dlg):
		dlg.call_deferred("show")
