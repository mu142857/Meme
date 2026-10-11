class_name EndCard
extends CanvasLayer

## 一晚结束的黑底字卡（关灯以后出现）：第 N 夜结束；放走了几个假货、封错了几个真梗（只报数字，不说是哪个）；
## 馆长警告 ●●○。被辞退时换成辞退的字卡，下面一个「重新开始」。
## 点一下（或者等 5 秒）继续。第 150 层：在特写之上、设置菜单之下。

signal done

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const TEXT := Color(0.9, 0.88, 0.85)
const DIM := Color(0.6, 0.58, 0.56)

var _root: Control


func show_night(night_no: int, missed: int, wrong: int, warnings: int, max_warnings: int) -> void:
	var lines := ["第 %d 夜结束" % night_no]
	if missed == 0 and wrong == 0:
		lines.append("今晚一个都没判错。")
	else:
		var parts := []
		if missed > 0:
			parts.append("放走了 %d 个假货" % missed)
		if wrong > 0:
			parts.append("封错了 %d 个真梗" % wrong)
		lines.append("，".join(parts) + "。")
	var dots := ""
	for i in max_warnings:
		dots += "●" if i < warnings else "○"
	lines.append("馆长警告  " + dots)
	await _show(lines, "")


func show_fired(night_no: int) -> void:
	await _show(["第 %d 夜结束" % night_no, "馆长警告攒满了。", "你被辞退了。"], "重新开始")


func _show(lines: Array, button: String) -> void:
	layer = 150
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var y := 96.0 - lines.size() * 10.0
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i]
		l.position = Vector2(0, y)
		l.size = Vector2(480, 18)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", FONT)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", TEXT if i == 0 else DIM)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(l)
		y += 24.0
	var hint := Label.new()
	hint.text = button if button != "" else "（点一下继续）"
	hint.position = Vector2(0, 200)
	hint.size = Vector2(480, 18)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", FONT)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", TEXT if button != "" else Color(DIM, 0.6))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hint)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.6)
	var clicked := [false]
	_root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			clicked[0] = true)
	var t := 0.0
	while not clicked[0] and (button != "" or t < 5.0):
		await get_tree().process_frame
		t += get_process_delta_time()
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.4)
	await tw.finished
	_root.queue_free()
	done.emit()
