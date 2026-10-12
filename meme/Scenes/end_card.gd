class_name EndCard
extends CanvasLayer

## 一晚结束的黑底字卡（关灯以后出现）：第 N 夜结束；放走了几个假货、封错了几个真梗（只报数字，不说是哪个）；
## 馆长警告 ●●○。被辞退时换成辞退的字卡，下面一个「重新开始」。
## 底下两个选项：「看看错在哪」→ 今晚每一位一行：是谁、你判的、它是真是假、对没对；假的写上它身上的怪异；
## 「继续」→ 下一晚。被辞退的字卡只有「重新开始」。第 150 层：在特写之上、设置菜单之下。
## 声音：这一晚判错了（又记一次警告）字卡出来时闷响一声；被辞退是一声钟；点选项、点继续都咔一下。

signal done

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const TEXT := Color(0.9, 0.88, 0.85)
const DIM := Color(0.6, 0.58, 0.56)

var _root: Control


func show_night(night_no: int, missed: int, wrong: int, warnings: int, max_warnings: int, records: Array = [], correct := 0) -> void:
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
	lines.append("今晚判对 %d 位，得 %d 枚硬币（共 %d 枚）" % [correct, correct, Game.coins])
	if missed + wrong > 0:
		Sfx.play(self, &"warning")
	while true:
		var pick: String = await _show(lines, "", ["看看错在哪", "去商店", "下一天"])
		if pick == "看看错在哪":
			var detail := ["第 %d 夜：每一位" % night_no]
			for r: Dictionary in records:
				detail.append(_record_line(r))
			if "返回" != await _show(detail, "", ["返回", "下一天"], true):
				return
		elif pick == "去商店":
			if "返回" != await _shop():
				return
		else:
			return


## 商店：网购页面「前任小铺」（Scenes/shop_page.gd）。返回 "返回"（回总结）或 "下一天"。
## 买的东西管下一晚（撤销警告马上生效），见 Game.SHOP。
func _shop() -> String:
	var page := ShopPage.new()
	add_child(page)
	return await page.run()


## 一位来访者一行：对/错、名字、你怎么判的、它其实是什么。
static func _record_line(r: Dictionary) -> String:
	var mark := "【对】" if r.right else "【错】"
	var did := "你封存了" if r.sealed else "你放行了"
	var truth := ""
	if str(r.get("covered", "")) != "":
		mark = "【%s】" % r.covered
	if r.get("always_pass", false):
		truth = "他永远通过"
	elif r.fake:
		truth = "它是假的：" + str(r.tells) if str(r.tells) != "" else "它是假的"
	else:
		truth = "它是真的"
	if r.get("quarantine", false):
		truth += "（今夜快讯封锁了它，真的也要封）"
	return "%s%s  %s，%s。" % [mark, r.label, did, truth]


## 一轮（Game.CYCLE 天）的最后一天：馆长考评。这一轮判对的比例 → 评级 → 奖金硬币，然后这一轮的计数清零。
const GRADES := [
	[0.95, "S", 10, "这两周几乎没放跑什么。我开始怀疑你是不是人了。"],
	[0.85, "A", 7, "不错。下一轮它们会装得更像。"],
	[0.7, "B", 5, "还行。别光盯着长相，打打电话。"],
	[0.55, "C", 3, "放进来的东西，档案室都闻得到。"],
	[0.0, "D", 1, "你是不是在值班的时候睡觉？"],
]


func show_cycle(night_no: int) -> void:
	var round_no := night_no / Game.CYCLE
	var rate := float(Game.cycle_correct) / maxf(1.0, float(Game.cycle_judged))
	var g: Array = GRADES.back()
	for row: Array in GRADES:
		if rate >= float(row[0]):
			g = row
			break
	Game.coins += int(g[2])
	var lines := [
		"第 %d 轮夜班结束（第 %d～%d 天）" % [round_no, night_no - Game.CYCLE + 1, night_no],
		"这两周判了 %d 位，判对 %d 位（%d%%）" % [Game.cycle_judged, Game.cycle_correct, roundi(rate * 100.0)],
		"馆长考评：%s" % g[1],
		"「%s」" % g[3],
		"奖金 %d 枚硬币（共 %d 枚）" % [g[2], Game.coins],
		"下一轮，它们会藏得更深。",
	]
	Game.cycle_judged = 0
	Game.cycle_correct = 0
	await _show(lines, "继续")


func show_fired(night_no: int) -> void:
	Sfx.play(self, &"fired")
	await _show(["第 %d 夜结束" % night_no, "馆长警告攒满了。", "你被辞退了。"], "重新开始")


const OPT := Color(0.95, 0.93, 0.88)


## 摆一张字卡，等玩家点。options 为空：点哪里都行（button 写在下面，空的话写「点一下继续」，5 秒后自己过）；
## options 不为空：下面一排选项，返回点的那个。left = true 时一行一行左对齐、自动折行（看详情用）。
func _show(lines: Array, button: String, options: Array = [], left := false) -> String:
	layer = 150
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()                    # 自己垫一层深色底：哪怕灯没关也看得清
	bg.color = Color(0.02, 0.02, 0.03, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var y := (96.0 - lines.size() * 10.0) if not left else 24.0
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i]
		l.position = Vector2(24 if left and i > 0 else 0, y)
		if left and i > 0:
			l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			l.custom_minimum_size.x = 432           # 折行的字要用最小宽度撑住，不然会被压成一字一行
			l.add_theme_constant_override("line_spacing", -2)
		else:
			l.custom_minimum_size.x = 480            # 居中的字也用最小宽度撑住（reset_size 不会把它压窄）
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", FONT)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", TEXT if i == 0 or (left and str(lines[i]).begins_with("【错】")) else DIM)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(l)
		l.reset_size()
		y += maxf(24.0, l.get_combined_minimum_size().y + 8.0) if left else 24.0
	var picked := [""]
	if options.is_empty():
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
		_root.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and picked[0] == "":
				Sfx.play(self, &"click")
				picked[0] = "继续")
	else:
		var row := HFlowContainer.new()             # 选项多（商店）时自动换行
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("h_separation", 40 if options.size() <= 3 else 14)
		row.add_theme_constant_override("v_separation", 0)
		row.position = Vector2(20, 228 if options.size() <= 3 else 212)
		row.size = Vector2(440, 40)
		_root.add_child(row)
		for o: String in options:
			var b := Button.new()
			b.text = o
			b.flat = true
			b.add_theme_font_override("font", FONT)
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_color_override("font_color", DIM)
			for st in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
				b.add_theme_color_override(st, OPT)
			for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.pressed.connect(func() -> void:
				Sfx.play(self, &"click")
				picked[0] = o)
			row.add_child(b)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.4)
	var t := 0.0
	while picked[0] == "" and (not options.is_empty() or button != "" or t < 5.0):
		await get_tree().process_frame
		t += get_process_delta_time()
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.3)
	await tw.finished
	_root.queue_free()
	if picked[0] == "" or picked[0] == "继续":
		done.emit()
	return picked[0]
