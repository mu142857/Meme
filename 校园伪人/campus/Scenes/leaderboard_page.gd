class_name LeaderboardPage
extends CanvasLayer

## 排行榜（开始菜单「排行榜」、设置菜单「排行榜」都能打开）：两个榜，上面两个页签切换。
##   天数榜：最远撑过第几天（Cloud.BOARD_DAYS）；成就榜：拿了几个成就（Cloud.BOARD_ACH）。
## 打开一个榜：先把自己的成绩传上去，再拉前 100 名和自己的名次（Cloud.ask_rank）。
## 拿到白班调令（最高的成就）的人名字镀金（分数里编着，Cloud.decode）。
## 名字四种颜色（作者 2026-10-24 加了红色，让大家有动力冲排名）：
##   红色  这个榜的前 TOP_N 名（RED，在红和浅红之间慢慢闪）；
##   金色  评上三好门卫（买下白班调令，GOLD，榜单上别的字不用金色）；
##   蓝色  内测和捉虫的玩家，名单在 Data/honors.json（BLUE）；
##   白色  普通。
## 几种都占时只取一种：前几名 > 金色 > 蓝色（_name_color）。有颜色的名字都带描边。
## 顶上右边一行小字写三种颜色各是什么，「说明」里写怎么拿到。
## 不在网页上（编辑器里）没有榜单，只写自己的成绩。昵称里像素字体没有的字换成「?」，太长的截断。
## 照 Toy 手册：榜单放在 ScrollContainer 里；点空白处不关（玩家可能在拖），只有「返回」能关。
## 第 170 层（设置菜单 160 之上），游戏暂停时也能用。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const INK := Color(0.9, 0.88, 0.85)
const DIM := Color(0.55, 0.53, 0.57)
const GOLD := Color8(244, 206, 110)        # 只给金色名字用（买下白班调令）；排行榜上别的字都不用金色，免得混
const BLUE := Color8(110, 200, 255)        # 蓝色名字：内测玩家（Data/honors.json）
const RED := Color8(255, 98, 88)           # 红色名字：这个榜的前 TOP_N 名（校园红），在 RED 和 RED_HI 之间闪
const RED_HI := Color8(255, 188, 156)
const RED_EDGE := Color8(112, 22, 26)
const TOP_N := 3
const MINE := Color8(196, 210, 228)        # 「我的成绩」那一行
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
var _shine := []               # 红色名字：每帧换一下颜色（_process）
var _t := 0.0


func open() -> void:
	layer = 170
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(CampusBg.make(CampusBg.BOARD))  # 榜单抄在黑板上（原来是前作的深紫）
	_label("排行榜", Vector2(18, 14), INK, _root)
	_tabs[Cloud.BOARD_DAYS] = _flat("天数榜", Vector2(90, 14), func() -> void: _show(Cloud.BOARD_DAYS))
	_tabs[Cloud.BOARD_ACH] = _flat("成就榜", Vector2(150, 14), func() -> void: _show(Cloud.BOARD_ACH))
	_flat("说明", Vector2(210, 14), _show_help)
	_legend()
	_mine = _label("", Vector2(18, 38), MINE, _root)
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


## Esc 先关排行榜自己（_input 比设置的 _unhandled_input 先收到）：不然 Esc 会把底下的设置关掉、游戏接着跑，
## 排行榜却还整屏盖着（它挂在 root 上，连重载场景都带不走）。
func _input(event: InputEvent) -> void:
	if _root != null and not _closing and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


var _closing := false


func close() -> void:
	if _closing:
		return
	_closing = true
	_ask_id += 1
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	closed.emit()


func _process(delta: float) -> void:
	if _shine.is_empty():
		return
	_t += delta
	var c := RED.lerp(RED_HI, 0.5 + 0.5 * sin(_t * 3.0))
	for l in _shine:
		if is_instance_valid(l):
			l.add_theme_color_override("font_color", c)


## 右上角一行小字：三种颜色的名字各是什么（字就用那个颜色写）。
func _legend() -> void:
	var parts := [["前三名", RED], ["三好门卫", GOLD], ["内测", BLUE]]
	var gap := 10.0
	var total := -gap
	for p: Array in parts:
		total += FONT.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + gap
	var x := LIST.end.x - total
	for p: Array in parts:
		var l := _label(p[0], Vector2(x, 14), p[1], _root)
		_paint(l, p[1])
		x += FONT.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + gap


func _show(board: int) -> void:
	_board = board
	_ask_id += 1
	var id := _ask_id
	for b: int in _tabs:
		(_tabs[b] as Button).add_theme_color_override("font_color", INK if b == board else DIM)
	for c in _list.get_children():
		c.queue_free()
	_shine = _shine.filter(func(l) -> bool: return is_instance_valid(l) and not _list.is_ancestor_of(l))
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
			rows.append({"name": str(e.get("nickname", "？")), "v": int(d[0]), "gold": bool(d[1]), "order": rows.size(),
					"honor": _honor(e)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.v != b.v:
			return a.v > b.v
		var sa: bool = a.gold or a.honor != null       # 金色、蓝色同一级：成绩一样时都排在白色前面
		var sb: bool = b.gold or b.honor != null
		if sa != sb:
			return sa
		return a.order < b.order)
	for i in rows.size():
		var e: Dictionary = rows[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_list.add_child(row)
		var top := i < 3
		_cell(row, "%d" % (i + 1), 34, INK if top else DIM)
		var name_cell := _cell(row, _clean(e.name), 200, INK if top else Color(INK, 0.85))
		var c = _name_color(i, e)
		if c != null:
			_paint(name_cell, c)
		var sc: int = e.v
		_cell(row, ("第 %d 天" % sc) if _board == Cloud.BOARD_DAYS else ("%d 个成就" % sc), 120, INK if top else DIM)
	if rows.is_empty():
		_status.text = "还没有人上榜。"
	elif str(data.get("submit", "ok")) not in ["ok", "none"]:
		_status.text = "登录 B 站后才能上榜。"
	else:
		var mine = data.get("mine")
		var best := int(Cloud.decode(Cloud._my_score(mine))[0]) if Cloud._my_score(mine) > 0 else 0
		if _board == Cloud.BOARD_DAYS and best > int(Achievements.stats.best_night):   # 本地丢过数据：用榜上的补回来，「我的成绩」跟着改
			Achievements.merge([], {"best_night": best})
			_mine.text = "我的成绩：最远撑过第 %d 天" % best
		var rank := 0
		if mine is Dictionary:
			var m: Dictionary = mine.data if mine.get("data") is Dictionary else mine   # 有的版本外面再包一层
			rank = int(m.get("rank", 0))
		_status.text = ("我的名次：第 %d 名" % rank) if rank > 0 else "还没上榜。"


## 名字用什么颜色（null 是白色）。几种都占时：前几名 > 金色 > 蓝色。
func _name_color(rank: int, e: Dictionary) -> Variant:
	if rank < TOP_N:
		return RED
	if e.gold:
		return GOLD
	if e.honor != null:
		return e.honor
	return null


## 给名字上色：红色会闪，金色镀金，其余（蓝色、honors.json 里指定的颜色）加深一档的描边。
func _paint(l: Label, c: Color) -> void:
	if c == RED:
		_tint(l, RED, RED_EDGE)
		_shine.append(l)
	elif c == GOLD:
		_gild(l)
	else:
		_tint(l, c, c.darkened(0.62))


## 昵称：像素字体里没有的字换成「?」，太长的截断。
func _clean(s: String) -> String:
	var out := ""
	for ch in s:
		out += ch if FONT.has_char(ch.unicode_at(0)) else "?"
	return out if out.length() <= NAME_MAX else out.substr(0, NAME_MAX) + "…"


## 「说明」：名字的三种颜色怎么来的、两个榜怎么排。盖在榜单上，点「返回」收起。
func _show_help() -> void:
	var box := CampusBg.make(CampusBg.BOARD)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(box)
	var y := 12.0
	for spec: Array in [
			["名字的颜色", INK],
			["红色  这个榜的前三名，冲进去名字就会闪", RED],
			["金色  评上「三好门卫」，上了校门口光荣榜", GOLD],
			["蓝色  内测 / 捉虫", BLUE],
			["白色  普通玩家", INK],
			["几种都占时：前三名 > 金色 > 蓝色。", DIM],
			["", INK],
			["天数榜：最远撑过第几天。", DIM],
			["成就榜：拿到几个成就。", DIM],
			["成绩一样时，金色、蓝色的名字排前面。", DIM],
			["发现 bug 欢迎到视频评论区告诉作者。", DIM]]:
		if spec[0] != "":
			var l := _label(spec[0], Vector2(18, y), spec[1], box)
			if spec[1] != INK and spec[1] != DIM:
				_paint(l, spec[1])
		y += 19.0
	var back := Button.new()
	back.text = "返回"
	back.flat = true
	back.position = Vector2(420, 232)
	back.add_theme_font_override("font", FONT)
	back.add_theme_font_size_override("font_size", 14)
	back.add_theme_color_override("font_color", DIM)
	back.add_theme_color_override("font_hover_color", INK)
	for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
		back.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	back.pressed.connect(func() -> void:
		Sfx.play(self, &"click")
		box.queue_free())
	box.add_child(back)


## Data/honors.json：作者指定颜色的玩家。按 ID（如果榜单给了）或 B 站昵称认。
static var _honors = null
var _keys_logged := false


## 这一行是不是指定的玩家：是就返回名字的颜色，不是返回 null。
func _honor(e: Dictionary) -> Variant:
	if not _keys_logged:                           # 榜单一行有哪些字段（给作者找玩家 ID 用，只在浏览器控制台里）
		_keys_logged = true
		print("排行榜一行的字段：", e.keys())
	if _honors == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://Data/honors.json")) if FileAccess.file_exists("res://Data/honors.json") else null
		_honors = d.get("players", []) if d is Dictionary else []
	var name := str(e.get("nickname", ""))
	var ids := []
	for k in ["toyOpenId", "toy_open_id", "openId", "open_id", "mid", "uid"]:
		if e.has(k):
			ids.append(str(e[k]))
	for p: Dictionary in _honors:
		var pid := str(p.get("id", ""))
		if (pid != "" and pid in ids) or (str(p.get("name", "")) != "" and str(p.name) == name):
			return Color.from_string(str(p.get("color", "")), BLUE)
	return null


## 镀金的名字：金色，底下压一道深一点的金边，一眼和前三名的金色名次区分开。
func _gild(l: Label) -> void:
	_tint(l, GILT, GILT_EDGE)


## 有颜色的名字（金色、蓝色）：名字的颜色 + 一道深一档的描边。
func _tint(l: Label, fill: Color, edge: Color) -> void:
	l.add_theme_color_override("font_color", fill)
	l.add_theme_color_override("font_outline_color", edge)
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
