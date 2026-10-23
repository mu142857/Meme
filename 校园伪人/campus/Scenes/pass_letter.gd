extends CanvasLayer

## 小卖部「木木新作·角色特批」买下以后的特批函（Game.SHOP 的 mumu_pass）：一张红头公文，盖在小卖部上面。
## 抬头「木城一中」红字 + 红线和星，文号，标题；「XX 同学：」填玩家昵称（Toy 拿到了就填，拿不到留一道横线，截图后自己写）；
## 正文写第几天、判了几位判对几位、怎么兑现（截图私信木木）；右下落款、日期，红色圆章压在落款上；左下核对编号。
## 编号怎么算、作者怎么核对：Achievements.pass_code，设计/改动清单.md「角色特批」。
## 内容来自 Achievements.special_pass（买过的那张，跨局留着）；调试截图可以塞一份 record 进来。
## 「收好了」关掉。小卖部已特批的卡片、详情页都能再打开（Scenes/shop_page.gd）。第 160 层，在小卖部（155）上面。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const PAPER := Rect2(84, 6, 312, 258)
const TEXT_X := 100.0
const TEXT_W := 280.0
const PAPER_C := [Color8(250, 244, 230), Color8(240, 232, 214), Color8(214, 204, 188)]   # 纸面、上左受光、下右背光
const INK := Color8(70, 60, 80)
const DIM := Color8(132, 124, 138)
const RED := Color8(204, 64, 64)
const RED_INK := Color8(196, 58, 66)          # 红笔填的昵称
const SEAL := Color(0.82, 0.2, 0.22, 0.72)
const NAME_MAX := 10

var record := {}
var _root: Control
var _name: Label
var _hint: Label                 # 昵称空着时「同学：」后面那句淡字


func _ready() -> void:
	layer = 160
	if record.is_empty():
		record = Achievements.special_pass
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.09, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var paper := Control.new()
	paper.position = PAPER.position
	paper.size = PAPER.size
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.draw.connect(func() -> void: _draw_paper(paper))
	_root.add_child(paper)
	_fill(paper)
	_close_key()
	_root.modulate.a = 0.0
	paper.position.y += 8
	var tw := create_tween().set_parallel()
	tw.tween_property(_root, "modulate:a", 1.0, 0.25)
	tw.tween_property(paper, "position:y", PAPER.position.y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if str(record.get("name", "")) == "" and record == Achievements.special_pass:    # 还没有昵称：问 Toy 要一次
		Cloud.ask_nickname(func(nick: String) -> void:
			if nick == "" or not is_instance_valid(_name):
				return
			Achievements.set_pass_name(nick)
			_set_name(nick))


func _draw_paper(c: Control) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.35))        # 投影
	c.draw_rect(r, PAPER_C[0])
	c.draw_rect(Rect2(0, 0, r.size.x, 1), PAPER_C[1])
	c.draw_rect(Rect2(0, 0, 1, r.size.y), PAPER_C[1])
	c.draw_rect(Rect2(0, r.size.y - 2, r.size.x, 2), PAPER_C[2])
	c.draw_rect(Rect2(r.size.x - 1, 0, 1, r.size.y), PAPER_C[2])
	var y := 40.0                                                                      # 红线，中间空出一颗星
	var mid := r.size.x * 0.5
	c.draw_rect(Rect2(16, y, mid - 26, 2), RED)
	c.draw_rect(Rect2(mid + 10, y, r.size.x - 16 - mid - 10, 2), RED)


func _fill(paper: Control) -> void:
	var day := int(record.get("day", 0))
	var date := str(record.get("date", ""))
	var dev: bool = record.get("dev", false)
	var w := PAPER.size.x
	_label("木城一中", Vector2(0, 8), RED, 28, w, true, paper)
	_label("★", Vector2(0, 34), RED, 14, w, true, paper)
	_label("木中特批〔%s〕%d 号%s" % [date.substr(0, 4), day, "（样张）" if dev else ""], Vector2(0, 48), DIM, 14, w, true, paper)
	_label("关于同意设计新游戏角色的特批函", Vector2(0, 64), INK, 14, w, true, paper)
	var x := TEXT_X - PAPER.position.x
	_name = _label("", Vector2(x, 84), RED_INK, 14, 0, false, paper)
	_label("同学：", Vector2(x + 100, 84), INK, 14, 0, false, paper)
	_hint = _label("（截图后写上昵称）", Vector2(x + 150, 84), DIM, 14, 0, false, paper)
	_set_name(str(record.get("name", "")))
	var y := 102.0                                        # 正文一段接一段往下排
	y += _para("　　你在校门口值了 %d 天班，判了 %d 位，判对 %d 位，攒下 %d 枚硬币，买下本函。经校长特批：木木的下一部游戏里，会有一个由你设计的角色。"
			% [day, int(record.get("judged", 0)), int(record.get("correct", 0)), _price()], Vector2(x, y), INK, paper) + 4
	y += _para("兑现：截图本函，私信 B 站 UP 主木木，附上角色的样子和名字（画的写的都行）。", Vector2(x, y), RED, paper) + 4
	y += _para("本函不换硬币、不转让，校长不收回。", Vector2(x, y), DIM, paper)
	y = maxf(y + 4, 206.0)
	_label("木城一中校长室", Vector2(x, y), INK, 14, TEXT_W - 8, false, paper).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var parts := date.split("-")
	var cn_date := ("%s 年 %d 月 %d 日" % [parts[0], int(parts[1]), int(parts[2])]) if parts.size() == 3 else date
	_label(cn_date, Vector2(x, y + 24), INK, 14, TEXT_W - 8, false, paper).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label("开发者模式买的，不算数" if dev else "核对编号 " + str(record.get("code", "")), Vector2(x, y + 24), DIM, 14, 0, false, paper)
	_seal(paper, Vector2(PAPER.size.x - 62, y + 3))       # 只压落款，日期要露出来（核对编号要用）


## 「XX 同学：」那一格：有昵称就用红笔填上，没有就留一道横线。
func _set_name(nick: String) -> void:
	var s := ""
	for ch in nick:
		s += ch if FONT.has_char(ch.unicode_at(0)) else "?"
	if s.length() > NAME_MAX:
		s = s.substr(0, NAME_MAX) + "…"
	_name.text = s if s != "" else "＿＿＿＿＿＿"
	_hint.visible = s == ""
	await get_tree().process_frame                      # 量完宽度再把「同学：」挪到名字后面
	if is_instance_valid(_name):
		var next: Label = _name.get_parent().get_child(_name.get_index() + 1)
		next.position.x = _name.position.x + _name.size.x + 2
		_hint.position.x = next.position.x + next.size.x + 2


## 右下角的红色圆章：一圈、中间一颗星、下面「特批」。压在落款上，半透明。
## （试过沿上沿摆「木城一中」四个字：像素字不能转，摆出来东倒西歪，去掉了。）
func _seal(paper: Control, center: Vector2) -> void:
	var s := Control.new()
	s.position = center - Vector2(34, 34)
	s.size = Vector2(68, 68)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.draw.connect(func() -> void:
		var o := Vector2(34, 34)
		s.draw_arc(o, 24, 0, TAU, 40, SEAL, 2.0, false)
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5
			star.append(o + Vector2(0, -7) + Vector2(cos(a), sin(a)) * (8.0 if i % 2 == 0 else 3.2))
		s.draw_colored_polygon(star, SEAL))
	paper.add_child(s)
	_label("特批", Vector2(20, 36), SEAL, 14, 28, true, s)


func _price() -> int:
	for it: Dictionary in Game.SHOP:
		if it.id == "mumu_pass":
			return int(it.price)
	return 0


## 一段自动换行的正文，返回它占了多高。
func _para(s: String, at: Vector2, color: Color, parent: Control) -> float:
	var l := _label(s, at, color, 14, TEXT_W, false, parent, true)
	return l.get_line_count() * (FONT.get_height(14) - 2)


func _label(s: String, at: Vector2, color: Color, size: int, width: float, center: bool, parent: Control, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	if wrap:                                     # 换行要在进树、量尺寸之前定好宽度，不然按一整行的宽度摆
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.size.x = width
	l.position = at - Vector2(0, 2)
	if width > 0.0:
		l.custom_minimum_size.x = width
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## 右下角「收好了」：照小卖部的浅色键，一块键面 + 下沿键身。
func _close_key() -> void:
	var b := Control.new()
	b.position = Vector2(404, 238)
	b.size = Vector2(68, 22)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := [false]
	b.draw.connect(func() -> void:
		b.draw_rect(Rect2(0, 0, b.size.x, b.size.y), Color8(150, 144, 160))
		b.draw_rect(Rect2(0, 0, b.size.x, b.size.y - 3), Color8(238, 234, 240) if hover[0] else Color8(224, 220, 226))
		b.draw_rect(Rect2(0, 0, b.size.x, 1), Color8(250, 248, 252)))
	b.mouse_entered.connect(func() -> void:
		hover[0] = true
		b.queue_redraw())
	b.mouse_exited.connect(func() -> void:
		hover[0] = false
		b.queue_redraw())
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			Sfx.play(self, &"click")
			close())
	var l := _label("收好了", Vector2(0, 4), INK, 14, b.size.x, true, b)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(b)


func close() -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	await tw.finished
	closed.emit()
	queue_free()
