class_name AchievementPage
extends CanvasLayer

## 开始菜单「成就」：全部成就三列排开，拿到的是小红花、亮字，没拿到的是灰色的花、暗字。
## 鼠标停在一条上（手机上点一下），底下写它怎么拿。顶上写已解锁几个、最远到过第几天、一共拦下了几个假货。
## 一页 3 × 7 条，多了右上角「下一页」翻。
## 底图是软木板（CampusBg.CORK），左上、左下、右上钉着三张便利贴、右下一颗图钉（美术/_工具/校园底图.py 的 cork()），
## 所以字和图标都排在 x 52～432 之间（AREA），碰不到它们。
## 数据在 Achievements（Shared/achievements.gd）。第 160 层。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const INK := Color(0.9, 0.88, 0.85)
const DIM := Color(0.5, 0.48, 0.52)
const GOLD := Color8(244, 206, 110)
const COLS := 3
const ROWS := 7
const AREA := Rect2(52, 10, 380, 252)          # 便利贴、图钉都在这块外面
const CELL := Vector2(126, 20)
const GRID_POS := Vector2(52, 52)

var _page := 0
var _cells: Control
var _turn: Button

var _root: Control
var _desc: Label


func open() -> void:
	layer = 160
	process_mode = Node.PROCESS_MODE_ALWAYS     # 一局里叫回来的开始菜单上也能开（游戏停着），和排行榜一样
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.add_child(CampusBg.make(CampusBg.CORK))   # 光荣榜：公告栏软木板（原来是前作的深紫）
	var x := AREA.position.x
	_label("成就", Vector2(x, 14), INK)
	_label("已解锁 %d / %d" % [Achievements.count(), Achievements.LIST.size()], Vector2(x + 44, 14), GOLD)
	var st: Dictionary = Achievements.stats
	_label("最远到过第 %d 天，一共拦下 %d 个假货" % [int(st.best_night), int(st.sealed)], Vector2(x, 32), DIM)
	_cells = Control.new()
	_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cells)
	_desc = _label("", Vector2(x, 202), INK)
	_desc.custom_minimum_size.x = AREA.size.x
	_desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_desc.add_theme_constant_override("line_spacing", -2)
	_turn = _button("下一页", Vector2(AREA.end.x - 44, 12), _flip)
	_turn.visible = _pages() > 1
	_button("返回", Vector2(AREA.end.x - 30, 240), close)
	if "--ach-page2" in OS.get_cmdline_user_args():   # 调试截图：直接翻到第二页
		_page = 1
	_show_page()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)


func close() -> void:
	Sfx.play(self, &"click")
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	closed.emit()


func _pages() -> int:
	return ceili(Achievements.LIST.size() / float(COLS * ROWS))


func _flip() -> void:
	Sfx.play(self, &"click")
	_page = (_page + 1) % _pages()
	_show_page()


func _show_page() -> void:
	for c in _cells.get_children():
		c.queue_free()
	_desc.text = ""
	_turn.text = "下一页" if _page < _pages() - 1 else "上一页"
	var per := COLS * ROWS
	for i in range(_page * per, mini((_page + 1) * per, Achievements.LIST.size())):
		var k := i - _page * per
		_cell(Achievements.LIST[i], GRID_POS + Vector2((k % COLS) * CELL.x, (k / COLS) * CELL.y))


func _button(s: String, at: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.flat = true
	b.position = at
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", DIM)
	b.add_theme_color_override("font_hover_color", INK)
	for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(action)
	_root.add_child(b)
	return b


func _cell(a: Dictionary, at: Vector2) -> void:
	var got := Achievements.has(str(a.id))
	var c := Control.new()
	c.position = at
	c.size = CELL - Vector2(4, 2)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	_cells.add_child(c)
	var icon := TextureRect.new()
	icon.texture = load("res://Art/achieve/flower.png" if got else "res://Art/achieve/flower_locked.png")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.position = Vector2(0, 2)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(icon)
	var l := _label(str(a.name), Vector2(20, 3), GOLD if got else DIM, c)
	c.mouse_entered.connect(func() -> void:
		l.add_theme_color_override("font_color", INK)
		_desc.text = "%s：%s" % [a.name, a.desc] + ("" if got else "（未解锁）"))
	c.mouse_exited.connect(func() -> void:
		l.add_theme_color_override("font_color", GOLD if got else DIM)
		_desc.text = "")


func _label(s: String, at: Vector2, color: Color, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else _root).add_child(l)
	return l
