extends Node

signal data_changed

var daily_balances: Array[int] = []

func record_day(balance: int) -> void:
	daily_balances.append(balance)
	data_changed.emit()

func get_data() -> Array:
	return daily_balances.duplicate()

func clear() -> void:
	daily_balances.clear()
	data_changed.emit()
