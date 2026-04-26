extends Node

var work_start_time = 9 * 60
var work_done_time  = 17 * 60
var work_end_time   = 17 * 60 + 30
var current_time = work_start_time

var time_speed = 1.0
var has_ended_today = false
var bots_leaving_triggered: bool = false

signal day_ended

@onready var clock_label: Label = $"../UI/ClockLabel"

func _process(delta):
	if has_ended_today:
		return

	current_time += delta * time_speed

	if not bots_leaving_triggered and current_time >= work_done_time:
		_trigger_bots_leave()

	if current_time >= work_end_time:
		end_day()

	update_clock_display()

func _trigger_bots_leave() -> void:
	bots_leaving_triggered = true
	for bot in get_tree().get_nodes_in_group("bots"):
		if bot.has_method("leave_office") and (not bot.is_leaving):
			bot.leave_office()

func update_clock_display():
	var hours = int(current_time / 60)
	var minutes = int(current_time) % 60
	clock_label.text = "%02d:%02d" % [hours, minutes]

func w():
	current_time = work_start_time
	has_ended_today = false
	bots_leaving_triggered = false   
	set_process(true)

func end_day():
	if has_ended_today:
		return
	has_ended_today = true
	emit_signal("day_ended")

func reset_day():
	current_time = work_start_time
	has_ended_today = false
	bots_leaving_triggered = false
	set_process(true)
