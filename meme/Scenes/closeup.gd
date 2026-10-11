class_name Closeup
extends CanvasLayer

## 特写：点了某样东西以后，周围压暗（16,12,22，0 → 75%，0.3 秒），中间出一张大图。点哪里都关掉。
## 现在只有申请单：show_form(数据)。抽屉的托盘垫在后面，申请单按 2 倍放大（像素画整数倍放大才不糊）。
## 申请单上每一格只写值、不写栏名，顺序和档案的五个字段一样：名字、走红时间、识别类型、来自哪里；
## 下面三行写申请事由；左下角（章的左边）写前往哪个单元。照片框里放来访者平时的样子（梗图保持高清）。
## 第 140 层：盖在切页箭头和便利贴上，在设置菜单下面。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const INK := Color8(96, 84, 120)
const SCALE := 2
## 申请单上的位置（原图 78×96 的坐标，美术/_工具/drawer.py 画的）
const HEADER := Rect2(5, 5, 68, 10)
const PHOTO := Rect2(5, 19, 26, 32)
const FIELD_X := 35
const FIELD_LINES := [23, 31, 39, 47]
const NOTE_LINES := [58, 66, 74]
const UNIT_LINE := 86

var is_open := false
var _root: Control
var _dim: ColorRect
var _form: Control


func _ready() -> void:
	layer = 140
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color8(16, 12, 22)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_click_close)
	_root.add_child(_dim)


## 打开申请单。f：{name, date, kind, from, unit, note: [三行], photo: 贴图路径}
func show_form(f: Dictionary) -> void:
	if _form != null:
		_form.queue_free()
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_STOP
	_form.gui_input.connect(_click_close)
	_root.add_child(_form)
	var tray := TextureRect.new()
	tray.texture = load("res://Art/drawer/drawer_closeup_tray.png")
	tray.position = Vector2(108, 73)
	tray.modulate = Color(0.6, 0.6, 0.7)
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(tray)
	var paper := TextureRect.new()
	paper.texture = load("res://Art/drawer/prop_application_form.png")
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(paper)
	paper.size = paper.texture.get_size() * SCALE
	paper.position = ((Vector2(480, 270) - paper.size) * 0.5).floor()
	var at := paper.position
	_text("入馆申请单", at + Vector2(HEADER.position.x * SCALE + 4, HEADER.position.y * SCALE + 3), INK)
	if str(f.get("photo", "")) != "":
		var ph := TextureRect.new()
		ph.texture = load(f.photo)
		ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE          # 先设这个，size 才压得住大图
		ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_form.add_child(ph)
		ph.position = at + PHOTO.position * SCALE + Vector2(2, 2)
		ph.size = PHOTO.size * SCALE - Vector2(4, 4)
	var vals := [f.get("name", ""), f.get("date", ""), f.get("kind", ""), f.get("from", "")]
	for i in vals.size():
		_text(str(vals[i]), at + Vector2(FIELD_X * SCALE + 2, FIELD_LINES[i] * SCALE - 14), INK)
	var notes: Array = f.get("note", [])
	for i in mini(notes.size(), NOTE_LINES.size()):
		_text(str(notes[i]), at + Vector2(5 * SCALE + 2, NOTE_LINES[i] * SCALE - 14), INK)
	if str(f.get("unit", "")) != "":
		_text("前往%s单元" % f.unit, at + Vector2(5 * SCALE + 2, UNIT_LINE * SCALE - 14), INK)
	is_open = true
	_root.visible = true
	_dim.modulate.a = 0.0
	_form.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_dim, "modulate:a", 0.75, 0.3)
	tw.tween_property(_form, "modulate:a", 1.0, 0.3)


func close() -> void:
	if not is_open:
		return
	is_open = false
	var tw := create_tween().set_parallel()
	tw.tween_property(_dim, "modulate:a", 0.0, 0.2)
	tw.tween_property(_form, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void: _root.visible = false)
	closed.emit()


func _click_close(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		close()


# 字形顶边落在 glyph_top（Label 往上挪 2 像素，和档案电脑一样量过）。
func _text(s: String, glyph_top: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.position = glyph_top - Vector2(0, 2)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(l)
	return l
