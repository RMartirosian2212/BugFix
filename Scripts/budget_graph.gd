extends Control

var data: Array = []

func set_data(new_data: Array) -> void:
	data = new_data.duplicate()
	queue_redraw()

func _nice_step(raw_step: float) -> float:
	if raw_step <= 0.0:
		return 1.0
	var exp: float = floor(log(raw_step) / log(10.0))
	var base: float = pow(10.0, exp)
	var frac: float = raw_step / base
	var nice_frac: float
	if frac <= 1.0:
		nice_frac = 1.0
	elif frac <= 2.0:
		nice_frac = 2.0
	elif frac <= 5.0:
		nice_frac = 5.0
	else:
		nice_frac = 10.0
	return nice_frac * base


func _draw() -> void:
	if data.is_empty():
		return

	var margin_y: float = 40.0
	var base_margin_left: float = 60.0
	var margin_right: float = 60.0

	var graph_height: float = max(1.0, size.y - 2.0 * margin_y)

	const Y_PADDING_PCT := 0.05
	const CENTER_ON_LAST := true 

	var min_value: float = float(data.min())
	var max_value: float = float(data.max())
	var baseline: float = float(data.back() if CENTER_ON_LAST else data[0])

	var half_range: float = maxf(max_value - baseline, baseline - min_value)
	if half_range < 1.0:
		half_range = 1.0
	half_range *= (1.0 + Y_PADDING_PCT)  

	var raw_step: float = (2.0 * half_range) / 8.0
	var step_y: float = _nice_step(raw_step)

	var start_label: float = step_y * floor((baseline - half_range) / step_y)
	var end_label: float = step_y * ceil((baseline + half_range) / step_y)

	var font: Font = get_theme_default_font()
	var font_size: int = get_theme_default_font_size()
	var line_thickness: float = 2.0
	var gutter_pad: float = 8.0

	var max_label_w: float = 0.0
	var probe: float = start_label
	while probe <= end_label + 0.001:
		var s: String = "$%d" % int(probe)
		var w: float = font.get_string_size(s, font_size).x
		if w > max_label_w:
			max_label_w = w
		probe += step_y

	var margin_left: float = max(base_margin_left, max_label_w + gutter_pad + line_thickness)

	var origin: Vector2 = Vector2(margin_left, size.y - margin_y)
	var graph_width: float = max(1.0, size.x - margin_left - margin_right)
	var spacing: float = 0.0 if data.size() <= 1 else graph_width / float(max(1, data.size() - 1))

	var labels_left: float = gutter_pad
	var labels_width: float = margin_left - gutter_pad - line_thickness
	if labels_width < 1.0:
		labels_width = 1.0

	draw_line(origin, origin - Vector2(0, graph_height), Color.WHITE, line_thickness)
	draw_line(origin, origin + Vector2(graph_width, 0), Color.WHITE, line_thickness)

	var center_y: float = origin.y - graph_height * 0.5
	var scale_y: float = (graph_height * 0.5) / half_range

	for i in range(data.size() - 1):
		var x1: float = origin.x + float(i) * spacing
		var y1: float = center_y - (float(data[i]) - baseline) * scale_y
		var x2: float = origin.x + float(i + 1) * spacing
		var y2: float = center_y - (float(data[i + 1]) - baseline) * scale_y
		draw_line(Vector2(x1, y1), Vector2(x2, y2), Color.GREEN, 2.0)

	var current: float = start_label
	while current <= end_label + 0.001:
		var y_pos: float = center_y - (current - baseline) * scale_y
		var text: String = "$%d" % int(current)
		draw_string(font, Vector2(labels_left, y_pos),
			text, HORIZONTAL_ALIGNMENT_RIGHT, labels_width, font_size, Color.WHITE)
		current += step_y

	for i in range(data.size()):
		var x: float = origin.x + float(i) * spacing
		draw_string(font, Vector2(x - 15.0, origin.y + 20.0),
			"Day %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)
