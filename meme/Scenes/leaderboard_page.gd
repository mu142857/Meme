class_name LeaderboardPage
extends CanvasLayer

## 排行榜（开始菜单「排行榜」、设置菜单「排行榜」都能打开）：两个榜，上面两个页签切换。
##   天数榜：最远撑过第几天（Cloud.BOARD_DAYS）；成就榜：拿了几个成就（Cloud.BOARD_ACH）。
## 打开一个榜：先把自己的成绩传上去，再拉前 100 名和自己的名次（Cloud.ask_rank）。
## 拿到白班调令（最高的成就）的人名字镀金（分数里编着，Cloud.decode）。
## 不在网页上（编辑器里）没有榜单，只写自己的成绩。昵称里像素字体没有的字换成「?」，太长的截断。
## 照 Toy 手册：榜单放在 ScrollContainer 里；点空白处不关（玩家可能在拖），只有「返回」能关。
## 第 170 层（设置菜单 160 之上），游戏暂停时也能用。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const INK := Color(0.9, 0.88, 0.85)
const DIM := Color(0.55, 0.53, 0.57)
const GOLD := Color8(244, 206, 110)
const GILT := Color8(255, 222, 120)       # 镀金的名字（拿到白班调令）
const GILT_EDGE := Color8(122, 78, 18)
const LIST := Rect2(18, 64, 444, 156)
const NAME_MAX := 10

var _root: Control
var _board := Cloud.BOARD_DAYS
var _tabs := {}
var _mine: Label
var _list: VBoxContainer
var _status: Label
var _ask_id := 0


func open() -> void:
	layer = 170
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color8(16, 12, 22)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_label("排行榜", Vector2(18, 14), INK, _root)
	_tabs[Cloud.BOARD_DAYS] = _flat("天数榜", Vector2(90, 14), func() -> void: _show(Cloud.BOARD_DAYS))
	_tabs[Cloud.BOARD_ACH] = _flat("成就榜", Vector2(150, 14), func() -> void: _show(Cloud.BOARD_ACH))
	_mine = _label("", Vector2(18, 38), GOLD, _root)
	var line := ColorRect.new()
	line.color = Color(INK, 0.15)
	line.position = Vector2(18, 58)
	line.size = Vector2(LIST.size.x, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.position = LIST.position
	scroll.size = LIST.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = LIST.size.x - 12
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)
	_status = _label("", Vector2(18, 228), DIM, _root)
	_flat("返回", Vector2(420, 236), close)
	_show(Cloud.BOARD_DAYS)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)


func close() -> void:
	_ask_id += 1
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	closed.emit()


func _show(board: int) -> void:
	_board = board
	_ask_id += 1
	var id := _ask_id
	for b: int in _tabs:
		(_tabs[b] as Button).add_theme_color_override("font_color", INK if b == board else DIM)
	for c in _list.get_children():
		c.queue_free()
	var n := Cloud.value(board)
	if board == Cloud.BOARD_DAYS:
		_mine.text = ("我的成绩：最远撑过第 %d 天" % n) if n > 0 else "我的成绩：还没撑过一天"
	else:
		_mine.text = "我的成绩：%d / %d 个成就" % [n, Achievements.LIST.size()]
	if Achievements.has(Cloud.GOLD_ID):
		_mine.text += "  · 名字已镀金"
	if not OS.has_feature("web"):
		_status.text = "排行榜要在 B 站 Toy 里打开才能看。"
		return
	_status.text = "加载中……"
	Cloud.ask_rank(board, func(result: Dictionary) -> void:
		if id == _ask_id and is_instance_valid(_list):
			_fill(result))


func _fill(result: Dictionary) -> void:
	var data = result.get("data")
	if result.get("status") != "ok" or not (data is Dictionary) or not (data.get("list") is Array):
		_status.text = "排行榜加载失败，稍后再试。"
		return
	# 服务器按原始分数排，1.0 以前的旧分数会沉底：按解出来的成绩重排；一样的话镀金在前，再一样保持服务器的先后
	var rows := []
	for e in data.list:
		if e is Dictionary:
			var d: Array = Cloud.decode(int(e.get("score", 0)))
			rows.append({"name": str(e.get("nickname", "？")), "v": int(d[0]), "gold": bool(d[1]), "order": rows.size()})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.v != b.v:
			return a.v > b.v
		if a.gold != b.gold:
			return a.gold
		return a.order < b.order)
	for i in rows.size():
		var e: Dictionary = rows[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_list.add_child(row)
		var top := i < 3
		_cell(row, "%d" % (i + 1), 34, GOLD if top else DIM)
		var name_cell := _cell(row, _clean(e.name), 200, INK if top else Color(INK, 0.85))
		if e.gold:                                     # 拿到白班调令的：名字镀金
			_gild(name_cell)
		var sc: int = e.v
		_cell(row, ("第 %d 天" % sc) if _board == Cloud.BOARD_DAYS else ("%d 个成就" % sc), 120, GOLD if top else DIM)
	if rows.is_empty():
		_status.text = "还没有人上榜。"
	elif str(data.get("submit", "ok")) not in ["ok", "none"]:
		_status.text = "登录 B 站后才能上榜。"
	else:
		var mine = data.get("mine")
		var rank := 0
		if mine is Dictionary:
			var m: Dictionary = mine.data if mine.get("data") is Dictionary else mine   # 有的版本外面再包一层
			rank = int(m.get("rank", 0))
		_status.text = ("我的名次：第 %d 名" % rank) if rank > 0 else "还没上榜。"


## 昵称：像素字体里没有的字换成「?」，太长的截断。
func _clean(s: String) -> String:
	var out := ""
	for ch in s:
		out += ch if FONT.has_char(ch.unicode_at(0)) else "?"
	return out if out.length() <= NAME_MAX else out.substr(0, NAME_MAX) + "…"


## 镀金的名字：金色，底下压一道深一点的金边，一眼和前三名的金色名次区分开。
func _gild(l: Label) -> void:
	l.add_theme_color_override("font_color", GILT)
	l.add_theme_color_override("font_outline_color", GILT_EDGE)
	l.add_theme_constant_override("outline_size", 2)


func _cell(row: HBoxContainer, s: String, w: float, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.custom_minimum_size.x = w
	l.clip_text = true
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	row.add_child(l)
	return l


func _label(s: String, at: Vector2, color: Color, parent: Control) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _flat(s: String, at: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.flat = true
	b.position = at - Vector2(0, 4)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", DIM)
	b.add_theme_color_override("font_hover_color", INK)
	for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void:
		Sfx.play(self, &"click")
		action.call())
	_root.add_child(b)
	return b
