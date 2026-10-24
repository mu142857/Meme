class_name EndCard
extends CanvasLayer

## 一晚结束的字卡（关灯以后出现）。底子不是纯黑：关了灯的屋里一片深紫，越往下越暖，最底下透一点天快亮的光，
## 几粒灰慢慢往上飘（_backdrop，所有字卡共用）。
## 每晚的总结是一张「夜班交班单」（_show_sheet）：米色纸，第几夜、判对几位、放走几个假货、封错几个真梗（只报数字）、
## 硬币、馆长警告 ●●○，右下角盖一个章（全对 / 记警告 / 已交班）；纸下面三个按键。
## 被辞退时换成辞退的字卡，下面一个「重新开始」。
## 底下两个选项：「看看错在哪」→ 今晚每一位一行：是谁、你判的、它是真是假、对没对；假的写上它身上的怪异；
## 「继续」→ 下一晚。被辞退的字卡只有「重新开始」。第 150 层：在特写之上、设置菜单之下。
## 声音：这一晚判错了（又记一次警告）字卡出来时闷响一声；被辞退是一声钟；点选项、点继续都咔一下。

signal done

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const TEXT := Color(0.9, 0.88, 0.85)
const DIM := Color(0.6, 0.58, 0.56)
## 交班单（颜色照商店和特写里的纸）
const PAPER := Color8(234, 230, 218)
const PAPER_EDGE := Color8(214, 208, 192)
const PAPER_SHADOW := Color8(46, 34, 56, 110)
const INK := Color8(70, 60, 80)
const INK_DIM := Color8(132, 124, 138)
const RED := Color8(206, 70, 86)
const GOAL_DONE := Color8(86, 150, 98)    # 进度条走满（明晚就解锁）
const SHEET := Rect2(40, 4, 400, 218)        # 成绩单（2026-10-23 重做）：左边成绩表，右边等第和下一个目标
## 按键：键面、悬停、按下、键身（下沿）、字
const KEY := [Color8(224, 220, 226), Color8(238, 234, 240), Color8(208, 204, 212), Color8(150, 144, 160), Color8(70, 60, 80)]
const KEY_GO := [Color8(226, 118, 74), Color8(240, 136, 90), Color8(208, 100, 62), Color8(168, 80, 58), Color8(255, 246, 236)]

var _root: Control
var day_bonus := 0        # 今晚特殊日全对的奖励硬币（Night._end 填）：成绩单右下那一块换成它


## 返回 "下一天" 或 "保存并退出"（Night 存档后回开始菜单）。
func show_night(night_no: int, missed: int, wrong: int, _warnings: int, max_warnings: int, records: Array = [], correct := 0) -> String:
	if missed + wrong > 0:
		Sfx.play(self, &"warning")
	var first := true
	while true:
		var pick: String = await _show_sheet(night_no, missed, wrong, Game.warnings, max_warnings, records, correct, first)   # 警告用当下的：商店里撤销了要马上看到
		first = false
		if pick == "看看错在哪":
			var detail := ["第 %d 晚：每一位" % night_no]
			for r: Dictionary in records:
				detail.append(_record_line(r))
			if "返回" != await _show(detail, "", ["返回", "下一天"], true):
				return "下一天"
		elif pick == "去小卖部":
			if "返回" != await _shop():
				return "下一天"
		else:
			return pick
	return "下一天"


## 商店：网购页面「老员工小铺」（Scenes/shop_page.gd）。返回 "返回"（回总结）或 "下一天"。
## 买的东西管下一晚（撤销警告马上生效），见 Game.SHOP。
func _shop() -> String:
	var page := ShopPage.new()
	add_child(page)
	return await page.run()


## 一位来访者一行：对/错、名字、你怎么判的、它其实是什么。
static func _record_line(r: Dictionary) -> String:
	var mark := "【对】" if r.right else "【错】"
	var did := "你拦下了" if r.sealed else "你放行了"
	var truth := ""
	if str(r.get("covered", "")) != "":
		mark = "【%s】" % r.covered
	if r.get("always_pass", false):
		truth = "他永远通过"
	elif r.fake:
		truth = "它是假的：" + str(r.tells) if str(r.tells) != "" else "它是假的"
	else:
		var why := str(r.get("v", {}).get("excuse", ""))
		truth = "它是真的" + ("：" + why if why != "" else "")
	if r.get("quarantine", false):
		truth += "（今晚快讯说它请假在家，真的也要拦）"
	return "%s%s  %s，%s。" % [mark, r.label, did, truth]


## 一轮（Game.CYCLE 天）的最后一天：馆长考评。这一轮判对的比例 → 评级 → 奖金硬币，然后这一轮的计数清零。
const GRADES := [
	[0.95, "S", 10, "这两周几乎没放跑什么。我开始怀疑你是不是人了。"],
	[0.85, "A", 7, "不错。下一轮它们会装得更像。"],
	[0.7, "B", 5, "还行。别光盯着长相，打打电话。"],
	[0.55, "C", 3, "放进来的东西，门卫室都闻得到。"],
	[0.0, "D", 1, "你是不是在值班的时候睡觉？"],
]


## 先结算（发奖金、计数清零），返回考评字卡上的几行；Night 结算完马上存档，再 show_cycle 摆出来。
## 分开是为了退出躲不掉：字卡还没点完就关游戏，奖金和清零也已经存进去了。
static func settle_cycle(night_no: int) -> Array:
	var round_no := night_no / Game.CYCLE
	var rate := float(Game.cycle_correct) / maxf(1.0, float(Game.cycle_judged))
	var g: Array = GRADES.back()
	for row: Array in GRADES:
		if rate >= float(row[0]):
			g = row
			break
	Game.coins += int(g[2])
	var lines := [
		"第 %d 轮值班结束（第 %d～%d 天）" % [round_no, night_no - Game.CYCLE + 1, night_no],
		"这两周判了 %d 位，判对 %d 位（%d%%）" % [Game.cycle_judged, Game.cycle_correct, roundi(rate * 100.0)],
		"校长考评：%s" % g[1],
		"「%s」" % g[3],
		"奖金 %d 枚硬币（共 %d 枚）" % [g[2], Game.coins],
		"下一轮，它们会藏得更深。",
	]
	Game.cycle_judged = 0
	Game.cycle_correct = 0
	return lines


func show_cycle(lines: Array) -> void:
	await _show(lines, "继续")


func show_fired(night_no: int) -> void:
	Sfx.play(self, &"fired")
	await _show(["第 %d 晚结束" % night_no, "校长警告攒满了。", "你被辞退了。"], "重新开始")


const OPT := Color(0.95, 0.93, 0.88)


## 摆一张字卡，等玩家点。options 为空：点哪里都行（button 写在下面，空的话写「点一下继续」，5 秒后自己过）；
## options 不为空：下面一排选项，返回点的那个。left = true 时一行一行左对齐、自动折行（看详情用）。
func _show(lines: Array, button: String, options: Array = [], left := false) -> String:
	layer = 150
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(_backdrop())                 # 自己垫一层底：哪怕灯没关也看得清
	var y := (96.0 - lines.size() * 10.0) if not left else 24.0
	# 「看看错在哪」（左对齐、下面有选项）：一晚最多 9 位，每位常常折两行，放不下 → 标题下面一块能拖的列表
	var list: VBoxContainer = null
	if left and not options.is_empty():
		var scroll := ScrollContainer.new()
		scroll.position = Vector2(24, 48)
		scroll.size = Vector2(444, 172)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_root.add_child(scroll)
		list = VBoxContainer.new()
		list.add_theme_constant_override("separation", 8)
		scroll.add_child(list)
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i]
		l.position = Vector2(24 if left and i > 0 else 0, y)
		if left and i > 0:
			l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			l.custom_minimum_size.x = 432 if list == null else 420   # 折行的字要用最小宽度撑住，不然会被压成一字一行
			l.add_theme_constant_override("line_spacing", -2)
		else:
			l.custom_minimum_size.x = 480            # 居中的字也用最小宽度撑住（reset_size 不会把它压窄）
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", FONT)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", TEXT if i == 0 or (left and str(lines[i]).begins_with("【错】")) else DIM)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if list != null and i > 0:
			l.position = Vector2.ZERO
			list.add_child(l)
			continue
		_root.add_child(l)
		l.reset_size()
		y += maxf(24.0, l.get_combined_minimum_size().y + 8.0) if left else 24.0
	var picked := [""]
	if options.is_empty():
		var hint := Label.new()
		hint.text = button if button != "" else "（点一下继续）"
		hint.position = Vector2(0, clampf(y + 4.0, 200.0, 250.0) if left else 200.0)   # 左对齐的长字卡（今夜快讯）：跟在最后一行下面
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


# ---------------------------------------------------------------------------
# 底子：关了灯的屋里，天快亮了
# ---------------------------------------------------------------------------

## 深紫的屋里，越往下越暖；最底下中间一团天快亮的光（两像素一档，一圈一圈往外淡）。几粒灰慢慢往上飘。
## 字卡的底（校园版 2026-10-23，原来是前作的深紫渐变）：默认黑板（Shared/campus_bg.gd），成绩单是木桌、信是软木板。
## 上面飘几粒粉笔灰。
func _backdrop(kind := CampusBg.BOARD) -> Control:
	var bg := CampusBg.make(kind)
	for i in 18:                                                            # 飘着的粉笔灰
		var mote := ColorRect.new()
		mote.size = Vector2(1, 1)
		mote.color = Color8(230, 236, 226, 40 + (i * 37) % 60)
		mote.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var x := float((i * 97 + 31) % 470) + 5.0
		var y := float((i * 53 + 17) % 230) + 30.0
		mote.position = Vector2(x, y)
		bg.add_child(mote)
		var tw := mote.create_tween().set_loops()
		var secs := 9.0 + (i % 5) * 2.0
		tw.tween_property(mote, "position", Vector2(x + (6.0 if i % 2 else -6.0), y - 30.0), secs).set_trans(Tween.TRANS_SINE)
		tw.tween_property(mote, "position", Vector2(x, y), secs).set_trans(Tween.TRANS_SINE)
	return bg


# ---------------------------------------------------------------------------
# 夜班交班单
# ---------------------------------------------------------------------------

## 每晚的总结：「木城一中 校门值班成绩单」（作者 2026-10-23：页面得重做，不能跟前作一样）+ 下面四个按键。
## 返回点的那个（"看看错在哪" / "去小卖部" / "保存并退出" / "下一天"）。
## 抬头：校名、第几天（特殊日写上是什么）、日期、天气；左边一张成绩表（放行、拦下、判对、放走假货、拦错真人、校长警告、硬币）；
## 右边等第（优秀 / 良好 / 及格 / 不及格，全对贴一朵小红花）和下一个目标（都解锁以后是天数榜）；
## 下面「班主任评语」（COMMENTS 按表现挑一句）、「下次活动」，右下角盖「木城一中保卫处」的红章。
## first：这晚第一次出来——纸从下面滑上来，章晚一点盖下去（砰一声）；从详情、商店回来时直接摆好。
func _show_sheet(night_no: int, missed: int, wrong: int, warnings: int, max_warnings: int, records: Array, correct: int, first: bool) -> String:
	layer = 150
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(_backdrop(CampusBg.DESK))                              # 成绩单摊在教室的木桌上
	var w := SHEET.size.x
	var h := SHEET.size.y
	var sheet := Control.new()
	sheet.position = SHEET.position
	sheet.size = SHEET.size
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.draw.connect(func() -> void:
		sheet.draw_rect(Rect2(3, 4, w, h), PAPER_SHADOW)                     # 纸的影子：淡、偏紫
		sheet.draw_rect(Rect2(0, 0, w, h), PAPER)
		sheet.draw_rect(Rect2(0, h - 4, w, 4), PAPER_EDGE)                   # 下沿厚度
		sheet.draw_rect(Rect2(0, 0, w, 40), Color8(222, 216, 202))           # 抬头深一档
		sheet.draw_rect(Rect2(0, 40, w, 2), Color(RED, 0.75))                # 抬头下面一道红线（成绩单的红头）
		for i in TABLE_ROWS + 1:                                             # 成绩表：横线
			sheet.draw_rect(Rect2(TABLE.position.x, TABLE.position.y + i * ROW_H, TABLE.size.x, 1), PAPER_EDGE if 0 < i and i < TABLE_ROWS else INK_DIM)
		for x in [TABLE.position.x, TABLE.position.x + 78, TABLE.end.x - 1]:  # 竖线
			sheet.draw_rect(Rect2(x, TABLE.position.y, 1, TABLE_ROWS * ROW_H + 1), PAPER_EDGE if x == TABLE.position.x + 78 else INK_DIM)
		sheet.draw_rect(Rect2(GRADE_BOX.position, GRADE_BOX.size), Color8(226, 220, 206))   # 等第那一格：浅一档的底
		sheet.draw_rect(Rect2(GRADE_BOX.position.x, GRADE_BOX.end.y - 2, GRADE_BOX.size.x, 2), PAPER_EDGE)
		for x in range(10, int(w) - 10, 6):                                  # 评语上面一道虚线
			sheet.draw_rect(Rect2(x, COMMENT_Y - 4, 3, 1), INK_DIM))
	_root.add_child(sheet)
	# 抬头
	var sd_today := str(SpecialDay.NAMES.get(Game.special_day, ""))
	var date := Time.get_date_dict_from_system()
	_sheet_text(sheet, "木城一中  校门值班成绩单", Vector2(10, 4), INK)
	_sheet_text(sheet, "%d月%d日  %s" % [int(date.month), int(date.day), Weather.today], Vector2(10, 4), INK_DIM, w - 20, true)
	_sheet_text(sheet, "第 %d 天" % night_no + ("（%s）" % sd_today if sd_today != "" else ""), Vector2(10, 21), RED if sd_today != "" else INK)
	_sheet_text(sheet, "交班 06:00", Vector2(10, 21), INK_DIM, w - 20, true)
	# 成绩表
	var judged := records.size()
	var sealed_n := records.filter(func(r: Dictionary) -> bool: return r.get("sealed", false)).size()
	var dots := ""
	for i in max_warnings:
		dots += "●" if i < warnings else "○"
	var rows := [
		["放行", "%d 人" % (judged - sealed_n), INK],
		["拦下", "%d 人" % sealed_n, INK],
		["判对", "%d / %d 位" % [correct, judged], INK],
		["放走假货", "%d 个" % missed, RED if missed > 0 else INK],
		["拦错真人", "%d 个" % wrong, RED if wrong > 0 else INK],
		["校长警告", dots, RED if warnings > 0 else INK],
		["硬币", "+%d（共 %d）" % [correct * Game.COIN_PER_RIGHT + day_bonus, Game.coins], GOAL_DONE if day_bonus > 0 else INK],
	]
	for i in rows.size():
		var y := TABLE.position.y + i * ROW_H + 1
		_sheet_text(sheet, rows[i][0], Vector2(TABLE.position.x + 5, y), INK_DIM)
		_sheet_text(sheet, rows[i][1], Vector2(TABLE.position.x + 80, y), rows[i][2], TABLE.size.x - 86, true)
	# 等第
	var grade := grade_of(missed + wrong, judged)
	_sheet_text(sheet, "等第", GRADE_BOX.position + Vector2(5, 2), INK_DIM)
	var g := _sheet_text(sheet, grade, GRADE_BOX.position + Vector2(8, 20), RED if grade != "优秀" else Color8(196, 52, 64))
	g.scale = Vector2(2, 2)
	if missed + wrong == 0 and judged > 0:                                  # 全对：贴一朵小红花（成就那朵）
		var flower := TextureRect.new()
		flower.texture = load("res://Art/achieve/flower.png")
		flower.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flower.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		flower.size = Vector2(32, 32)
		flower.position = GRADE_BOX.position + Vector2(GRADE_BOX.size.x - 40, 14)
		flower.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.add_child(flower)
	# 下一个目标（Game.next_goal）：两行字、一格一晚的进度条，右边那样东西的图标。
	# 所有装备都解锁了（撑过第 10 天）以后，这一块换成天数榜的排名（_rank_block）。
	if day_bonus > 0:                                                       # 特殊日全对：这一块换成奖励（醒目）
		_sheet_text(sheet, "%s全对！奖励" % sd_today, Vector2(GOAL_X, GOAL_Y), RED)
		var big := _sheet_text(sheet, "+%d 枚" % day_bonus, Vector2(GOAL_X, GOAL_Y + 16), GOAL_DONE)
		big.scale = Vector2(2, 2)
		_goal_icon(sheet, "res://Art/tools/tool_coin_jar.png", true)
		if first:
			Sfx.play(self, &"buy")
	elif Game.all_unlocked(night_no):
		_rank_block(sheet, night_no)
	else:
		var goal := Game.next_goal(night_no)
		var left: int = goal.left
		var soon := left == 0 if not goal.review else left == 1          # 明晚就有了
		var when := ""
		if goal.review:
			when = "撑过明晚" if left == 1 else "再撑 %d 晚" % left
		else:
			when = "明晚解锁" if left == 0 else "再撑 %d 晚，解锁" % left
		_sheet_text(sheet, when, Vector2(GOAL_X, GOAL_Y), INK_DIM)
		_sheet_text(sheet, "两周考评、发奖金" if goal.review else str(goal.name), Vector2(GOAL_X, GOAL_Y + 16), GOAL_DONE if soon else INK)
		var icon_path := "res://Art/tools/tool_coin_jar.png" if goal.review else str(goal.icon)
		_goal_icon(sheet, icon_path, soon)
		_goal_bar(sheet, int(goal.cells), int(goal.filled))
	# 班主任评语
	_sheet_text(sheet, "班主任评语：", Vector2(10, COMMENT_Y), INK_DIM)
	var c := _sheet_text(sheet, comment_of(night_no, missed, wrong, judged, max_warnings - warnings), Vector2(94, COMMENT_Y), INK)
	c.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	c.custom_minimum_size.x = COMMENT_W
	c.size.x = COMMENT_W
	# 下次活动（特殊日预告，作者 2026-10-23：让玩家有期待）
	var sd := SpecialDay.next_after(night_no)
	_sheet_text(sheet, "下次：第 %d 天%s（全对 +%d 枚）" % [sd[0], sd[1], SpecialDay.bonus(sd[0])], Vector2(10, h - 22), GOAL_DONE if sd[0] == night_no + 1 else INK_DIM)
	_sheet_text(sheet, "木城一中保卫处", Vector2(10, h - 22), INK, w - 26, true)
	var stamp := _guard_seal(sheet, Vector2(w - 56, h - 34))
	var picked := [""]
	var opts := [["看看错在哪", KEY], ["去小卖部", KEY], ["保存并退出", KEY], ["下一天 →", KEY_GO]]
	var kw := 84.0
	var x0 := 240.0 - (kw * opts.size() + 8 * (opts.size() - 1)) * 0.5
	for i in opts.size():
		var o: Array = opts[i]
		var name := str(o[0]).trim_suffix(" →")
		_sheet_key(str(o[0]), Rect2(x0 + i * (kw + 8), 226, kw, 24), o[1], func() -> void: picked[0] = name)
	if first:                                                               # 纸从下面滑上来，章晚一点盖下去
		sheet.position.y += 14
		sheet.modulate.a = 0.0
		stamp.visible = false
		var tw := create_tween()
		tw.set_parallel()
		tw.tween_property(sheet, "position:y", SHEET.position.y, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sheet, "modulate:a", 1.0, 0.35)
		tw.chain().tween_interval(0.35)
		tw.chain().tween_callback(func() -> void:
			stamp.visible = true
			stamp.scale = Vector2(1.8, 1.8)
			stamp.modulate.a = 0.0
			Sfx.play(self, &"seal_key"))
		tw.chain().set_parallel()
		tw.tween_property(stamp, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(stamp, "modulate:a", 0.85, 0.08)
		Sfx.play(self, &"paper")
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.4)
	while picked[0] == "":
		await get_tree().process_frame
	var out := create_tween()
	out.tween_property(_root, "modulate:a", 0.0, 0.3)
	await out.finished
	_root.queue_free()
	return picked[0]


## 成绩单的格子（纸上的坐标）
const TABLE := Rect2(10, 48, 220, 0)       # 高度按行数算
const TABLE_ROWS := 7
const ROW_H := 15.0
const GRADE_BOX := Rect2(240, 48, 150, 54)
const COMMENT_Y := 160.0
const COMMENT_W := 290.0                   # 一直写到纸边，红章半透明压在上面（像真盖上去的）


## 等第：错几个（放走的假货 + 拦错的真人）。一位都没来算「及格」以上没意义，写「—」。
static func grade_of(errors: int, judged: int) -> String:
	if judged == 0:
		return "—"
	if errors == 0:
		return "优秀"
	if errors == 1:
		return "良好"
	if errors == 2 and judged >= 5:
		return "及格"
	return "不及格"


## 班主任评语（口吻像教导主任 / 门卫大爷，作者 2026-10-23 要俏皮）：按表现分档，同一晚从详情、商店回来还是同一句。
## 不写死、鬼、血（Toy 手册）。一句不超过 20 个字：评语栏一行放 20 个字，多一个字句号就单独掉到第二行。
const COMMENTS := {
	"perfect": ["该同学目光如炬，建议评为三好门卫。", "一个没放过，一个没冤枉，提出表扬。", "今晚校门固若金汤，校长睡了个好觉。",
		"火眼金睛，下学期的流动红旗是你的。", "伪人群里在传：今晚别去一中，门卫太狠。"],
	"blackout": ["黑灯瞎火也没看走眼，手电筒没白拿。"],
	"sports": ["冒牌选手一个没溜进运动会，体育组点赞。"],
	"exam": ["替考的一个没漏，教务处给你记一功。"],
	"missed": ["今晚有同学没回宿舍，你知道是谁吗？", "放进去一个不太对劲的，明早早读注意点名。", "宿管说楼里多了个「同学」，你自己看着办。"],
	"wrong": ["有位同学被拦在门外，委屈得写了三页检讨。", "拦错一个真同学，班主任已经打电话来问了。"],
	"pass": ["及格万岁，但别骄傲。", "门卫大爷直摇头：小伙子，学生卡要对一对。", "今晚的表现，像极了没复习的月考。"],
	"fail": ["今晚校门像菜市场，明天交一份情况说明。", "建议回炉重读《门卫守则》第一章。", "教导主任在你桌上放了本《火眼金睛速成》。"],
	"last": ["校长原话：再记一次警告，明天就不用来了。"],
	"empty": ["今晚一个人都没来，门卫大爷陪你下了盘棋。"],
}


static func comment_of(night_no: int, missed: int, wrong: int, judged: int, left: int) -> String:
	var key := ""
	if judged == 0:
		key = "empty"
	elif left == 1:                                  # 离辞退只差一次：先说这个
		key = "last"
	elif missed + wrong == 0:
		key = Game.special_day if COMMENTS.has(Game.special_day) and night_no % 2 == 0 else "perfect"
	elif missed + wrong == 1:
		key = "missed" if missed > 0 else "wrong"
	elif missed + wrong == 2 and judged >= 5:
		key = "pass"
	else:
		key = "fail"
	var pool: Array = COMMENTS[key]
	return str(pool[(night_no * 7 + missed * 3 + wrong) % pool.size()])


## 右下角「木城一中保卫处」的红章：一圈、上面一颗星，圈里两行字（像素字不能沿着圈转，见 Scenes/pass_letter.gd 的 _seal）。
## 压在落款上，半透明。返回章（first 时要做盖章的动画）。
func _guard_seal(sheet: Control, center: Vector2) -> Control:
	var s := Control.new()
	s.size = Vector2(76, 76)
	s.position = center - s.size * 0.5
	s.pivot_offset = s.size * 0.5
	s.rotation_degrees = -8.0
	s.modulate.a = 0.85
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seal := Color8(206, 52, 64)
	s.draw.connect(func() -> void:
		var o := s.size * 0.5
		s.draw_arc(o, 35, 0, TAU, 48, seal, 2.0, false)
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5
			star.append(o + Vector2(0, -22) + Vector2(cos(a), sin(a)) * (6.0 if i % 2 == 0 else 2.4))
		s.draw_colored_polygon(star, seal))
	sheet.add_child(s)
	_sheet_text(s, "木城一中", Vector2(0, 22), seal, s.size.x)
	_sheet_text(s, "保卫处", Vector2(0, 38), seal, s.size.x)
	return s


## 成绩单「下一个目标」那一块的位置（右栏、等第下面）：两行字从 GOAL_Y 起，进度条在下面，图标在右边一格框里。
const GOAL_X := 240.0
const GOAL_Y := 106.0
const ICON_BOX := Rect2(352, 108, 40, 30)


## 下一样要解锁的东西的图标（第二页上它自己的像素图，等比缩进框里）。没到日子是暗影，明晚就有了才亮。
func _goal_icon(sheet: Control, path: String, lit: bool) -> void:
	if path == "" or not ResourceLoader.exists(path):
		return
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE       # 先设这个，size 才压得住比框大的图
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = load(path)
	t.position = ICON_BOX.position
	t.size = ICON_BOX.size
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = Color.WHITE if lit else Color(0.22, 0.2, 0.28, 0.9)
	sheet.add_child(t)
	if lit:                                              # 明晚就有：轻轻一闪一闪
		var tw := t.create_tween().set_loops()
		tw.tween_property(t, "modulate", Color(1.25, 1.25, 1.25), 0.6)
		tw.tween_property(t, "modulate", Color.WHITE, 0.6)


## 一格一晚的进度条；走满了是绿的（明晚就有）。
func _goal_bar(sheet: Control, cells: int, filled: int) -> void:
	var bar := Control.new()
	bar.position = Vector2(GOAL_X, GOAL_Y + 36)
	bar.size = Vector2(150, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		var gap := 2.0 if cells <= 20 else 1.0
		var w := floorf((bar.size.x - gap * (cells - 1)) / cells)
		for i in cells:
			var r := Rect2(i * (w + gap), 0, w, bar.size.y)
			if i < filled:
				bar.draw_rect(r, GOAL_DONE if filled >= cells else INK)
			else:
				bar.draw_rect(r, INK_DIM, false, 1.0))
	sheet.add_child(bar)


## 都解锁以后：天数榜上排第几、离前一名还差几晚。网页上问 Toy 的排行榜（Cloud.ask_rank），回来以前写「正在查」。
func _rank_block(sheet: Control, night_no: int) -> void:
	var main := _sheet_text(sheet, "天数榜：正在查……", Vector2(GOAL_X, GOAL_Y + 2), INK)
	var sub := _sheet_text(sheet, "", Vector2(GOAL_X, GOAL_Y + 22), INK_DIM)
	var mine := maxi(Cloud.value(Cloud.BOARD_DAYS), night_no)
	if not OS.has_feature("web"):
		main.text = "最远撑过第 %d 天" % mine
		sub.text = "在 B 站里能看到排名"
		return
	Cloud.ask_rank(Cloud.BOARD_DAYS, func(result: Dictionary) -> void:
		if not is_instance_valid(main):
			return
		var data = result.get("data")
		if result.get("status") != "ok" or not (data is Dictionary) or not (data.get("list") is Array):
			main.text = "最远撑过第 %d 天" % mine
			sub.text = "排名没查到，等下再看"
			return
		if str(data.get("submit", "ok")) not in ["ok", "none"]:
			main.text = "最远撑过第 %d 天" % mine
			sub.text = "登录 B 站后才能上榜"
			return
		var above := -1                                  # 比我多的人里最少的那个成绩：再撑过它就往前一名
		var ahead := 0
		for e in data.list:
			if e is Dictionary:
				var v: int = int(Cloud.decode(int(e.get("score", 0)))[0])
				if v > mine:
					ahead += 1
					above = v if above < 0 else mini(above, v)
		var rank := ahead + 1
		var my = data.get("mine")
		if my is Dictionary:
			var m: Dictionary = my.data if my.get("data") is Dictionary else my
			if int(m.get("rank", 0)) > 0:
				rank = int(m.rank)
		main.text = "天数榜：第 %d 名" % rank
		sub.text = "你是第一名！" if above < 0 else "再撑 %d 晚，超过前一名" % (above + 1 - mine))


## 主线剧情的一封信（Data/chapters.json）：老员工留的是黄色便利贴（上沿一条胶带、下面落款），
## 馆长的是白色通知单（抬头一条）。title 写在纸的抬头；options 为空时点哪里都行，返回 "继续"；
## 不为空时纸下面一排键（第一个是橙色的主键），返回点的那个。
const NOTE_PAPER := Color8(236, 214, 122)
const NOTE_TAPE := Color8(214, 190, 150, 200)


func show_letter(who: String, lines: Array, options: Array = [], title := "") -> String:
	layer = 150
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(_backdrop(CampusBg.CORK))                              # 信钉在公告栏的软木板上
	var note := who == "老员工"
	var w := 272.0
	var h := 50.0 + lines.size() * 20.0 + (18.0 if note else 0.0)
	var paper := Control.new()
	paper.size = Vector2(w, h)
	var area := 226.0 if options.is_empty() else 216.0      # 纸摆在这块里的正中（下面要留给按键或「点一下继续」）
	paper.position = Vector2(floorf((480.0 - w) * 0.5), floorf((area - h) * 0.5))
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.rotation_degrees = -1.2 if note else 0.0
	paper.pivot_offset = paper.size * 0.5
	paper.draw.connect(func() -> void:
		paper.draw_rect(Rect2(3, 4, w, h), PAPER_SHADOW)
		paper.draw_rect(Rect2(0, 0, w, h), NOTE_PAPER if note else PAPER)
		if note:
			paper.draw_rect(Rect2(w * 0.5 - 30, -6, 60, 14), NOTE_TAPE)                # 一条胶带
		else:
			paper.draw_rect(Rect2(0, 0, w, 22), Color8(222, 216, 202))              # 通知单的抬头
			paper.draw_rect(Rect2(0, h - 4, w, 4), PAPER_EDGE))
	_root.add_child(paper)
	var head := title if title != "" else ("老员工留的便利贴" if note else "校长通知")
	_sheet_text(paper, head, Vector2(12, 4), INK_DIM if note else INK)
	for i in lines.size():
		_sheet_text(paper, str(lines[i]), Vector2(14, 30 + i * 20), INK)
	if note:
		_sheet_text(paper, "—— 老员工", Vector2(14, h - 26), INK_DIM, w - 28, true)
	var picked := [""]
	if options.is_empty():
		var hint := _sheet_text(_root, "（点一下继续）", Vector2(0, 236), Color(0.9, 0.88, 0.85, 0.6), 480)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_root.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and picked[0] == "":
				Sfx.play(self, &"click")
				picked[0] = "继续")
	else:
		var kw := 184.0
		var x0 := 240.0 - (kw * options.size() + 16 * (options.size() - 1)) * 0.5
		for i in options.size():
			var o := str(options[i])
			_sheet_key(o, Rect2(x0 + i * (kw + 16), 228, kw, 24), KEY_GO if i == 0 else KEY, func() -> void: picked[0] = o)
	if note:
		Sfx.play(self, &"paper")
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.4)
	while picked[0] == "":
		await get_tree().process_frame
	var out := create_tween()
	out.tween_property(_root, "modulate:a", 0.0, 0.3)
	await out.finished
	_root.queue_free()
	return picked[0]


## 交班单上的一行字。right：在 width 里靠右。
func _sheet_text(parent: Control, s: String, at: Vector2, color: Color, width := 0.0, right := false) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at
	if width > 0.0:
		l.custom_minimum_size.x = width
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## 一个实体按键（照商店的键）：键面 + 下沿键身，悬停亮一档，按下去沉 2 像素。c：KEY / KEY_GO。
func _sheet_key(s: String, r: Rect2, c: Array, action: Callable) -> void:
	var b := Button.new()
	b.text = s
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 14)
	for st in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(st, c[4])
	for pair in [[&"normal", 0, 3, 0], [&"hover", 1, 3, 0], [&"pressed", 2, 1, 2], [&"hover_pressed", 2, 1, 2], [&"focus", 0, 3, 0]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c[pair[1]]
		sb.border_color = c[3]
		sb.border_width_bottom = pair[2]
		sb.expand_margin_top = -pair[3]                 # 按下去：键面往下沉
		sb.content_margin_top = pair[3]
		sb.anti_aliasing = false
		b.add_theme_stylebox_override(pair[0], sb)
	b.pressed.connect(func() -> void:
		Sfx.play(self, &"click")
		action.call())
	_root.add_child(b)
