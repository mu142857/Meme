class_name AchievementPage
extends CanvasLayer

## 开始菜单「成就」：全部成就三列排开，拿到的是小红花、亮字，没拿到的是灰色的花、暗字。
## 鼠标停在一条上，底下写它怎么拿。顶上写已解锁几个、最远到过第几天、一共封存了几个假货。
## 数据在 Achievements（Shared/achievements.gd）。第 160 层。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const INK := Color(0.9, 0.88, 0.85)
const DIM := Color(0.5, 0.48, 0.52)
const GOLD := Color8(244, 206, 110)
const COLS := 3
const CELL := Vector2(148, 20)
const GRID_POS := Vector2(18, 50)

var _root: Control
var _desc: Label


func open() -> void:
	layer = 160
	process_mode = Node.PROCESS_MODE_ALWAYS     # 一局里叫回来的开始菜单上也能开（游戏停着），和排行榜一样
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color8(16, 12, 22)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_label("成就", Vector2(18, 14), INK)
	_label("已解锁 %d / %d" % [Achievements.count(), Achievements.LIST.size()], Vector2(70, 14), GOLD)
	var st: Dictionary = Achievements.stats
	_label("最远到过第 %d 天，一共拦下 %d 个假货" % [int(st.best_night), int(st.sealed)], Vector2(18, 32), DIM)
	for i in Achievements.LIST.size():
		var a: Dictionary = Achievements.LIST[i]
		var at := GRID_POS + Vector2((i % COLS) * CELL.x, (i / COLS) * CELL.y)
		_cell(a, at)
	_desc = _label("", Vector2(18, 236), INK)
	var back := Button.new()
	back.text = "返回"
	back.flat = true
	back.position = Vector2(420, 232)
	back.add_theme_font_override("font", FONT)
	back.add_theme_font_size_override("font_size", 14)
	back.add_theme_color_override("font_color", DIM)
	back.add_theme_color_override("font_hover_color", INK)
	for s in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
		back.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	back.pressed.connect(close)
	_root.add_child(back)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)


func close() -> void:
	Sfx.play(self, &"click")
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	closed.emit()


func _cell(a: Dictionary, at: Vector2) -> void:
	var got := Achievements.has(str(a.id))
	var c := Control.new()
	c.position = at
	c.size = CELL - Vector2(4, 2)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(c)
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
