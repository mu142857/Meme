class_name ToolPage
extends CanvasLayer

## 第二页仪器的检测页共用的底子：情绪扫描仪（ScannerView）、电话（PhoneView）、原图透镜（LensView）。
## 测温枪（TempView）是更早写的，自己一套，做法一样。
## 深色底、淡入淡出、「放下」（点空白处也放下）、14 号像素字、镜像的监控画面（_mirror_view：同一张图、同样的怪异、
## 同样的呼吸和动作，套老电视滤镜）。第 140 层，和特写一样。
## 子类重写 _build() 搭自己的画面。用过这样仪器 → mark_used(tool)：记在来访者身上（visitor.used），成就要看。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const TV: Shader = preload("res://Shared/cctv.gdshader")
const INK := Color(0.9, 0.88, 0.85)
const DIM := Color(0.62, 0.6, 0.58)
const LCD := Color8(150, 236, 170)
const BG := CampusBg.DESK                         # 仪器摆在门卫室的木桌上（原来是前作的深紫）
const PANEL_X := 296.0

var feed: CctvFeed
var gen: VisitorGen
var is_open := false
var _root: Control
var _mirror := {}            # view, bg, body, zoom：_mirror_view 搭的镜像画面


func open(f: CctvFeed, g: VisitorGen) -> void:
	feed = f
	gen = g
	layer = 140
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close())                                    # 点空白处放下
	add_child(_root)
	_root.add_child(CampusBg.make(BG))
	_build()
	is_open = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	_guard_clicks()
	Sfx.play(self, &"paper")


func _build() -> void:
	pass


func close() -> void:
	if not is_open:
		return
	is_open = false
	_closing()
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	closed.emit()


## 关掉之前（子类：挂电话之类）。
func _closing() -> void:
	pass


func visitor() -> Dictionary:
	return feed.visitor


func mark_used(tool: String) -> void:
	if feed.visitor.is_empty():
		return
	if not feed.visitor.has("used"):
		feed.visitor["used"] = {}
	feed.visitor.used[tool] = true


# ---------------------------------------------------------------------------
# 镜像的监控画面
# ---------------------------------------------------------------------------

func _mirror_view(rect: Rect2) -> Control:
	var view := Control.new()
	view.position = rect.position
	view.size = rect.size
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(view)
	var bg := TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size = rect.size
	view.add_child(bg)
	var holder := Node2D.new()
	view.add_child(holder)
	var body := Sprite2D.new()
	body.centered = false
	body.material = feed._fx                          # 同一份怪异参数
	holder.add_child(body)
	var tv := ColorRect.new()
	tv.size = rect.size
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = TV
	tv.material = m
	view.add_child(tv)
	CheapTV.cover(tv)                                   # 极简画质换成不读屏幕的便宜滤镜（Shared/cheap_tv.gd）
	var frame := Panel.new()                          # 画面外一圈细框
	var fs := StyleBoxFlat.new()
	fs.draw_center = false
	fs.border_color = Color(0.9, 0.88, 0.85, 0.35)
	fs.set_border_width_all(1)
	fs.anti_aliasing = false
	frame.add_theme_stylebox_override("panel", fs)
	frame.position = rect.position - Vector2(2, 2)
	frame.size = rect.size + Vector2(4, 4)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(frame)
	_mirror = {"view": view, "bg": bg, "body": body, "holder": holder, "tv": tv, "zoom": rect.size.x / 242.0}
	return view


func _process(_d: float) -> void:
	if _mirror.is_empty() or feed == null:
		return
	var fb: Sprite2D = feed._body
	var body: Sprite2D = _mirror.body
	var z: float = _mirror.zoom
	_mirror.bg.texture = feed._bg.texture
	_mirror.bg.modulate = feed._bg.modulate
	body.visible = fb.visible and not feed.visitor.is_empty()
	body.texture = fb.texture
	body.offset = fb.offset
	body.flip_h = fb.flip_h
	body.rotation = fb.rotation
	body.scale = fb.scale * z
	body.position = (feed._holder.position + fb.position) * z
	body.texture_filter = fb.texture_filter
	_synced()


## 每帧镜像同步完以后（子类：透镜跟着鼠标之类）。
func _synced() -> void:
	pass


# ---------------------------------------------------------------------------
# 小零件
# ---------------------------------------------------------------------------

func _label(s: String, at: Vector2, color: Color, size := 14, width := 0.0, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	if width > 0.0:
		l.custom_minimum_size.x = width
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else _root).add_child(l)
	return l


## 字按钮（「放下」、电话本里的名字……）：平的，悬停变亮。
func _text_button(s: String, at: Vector2, action: Callable, color := DIM, hover := INK) -> Button:
	var b := Button.new()
	b.text = s
	b.flat = true
	b.position = at - Vector2(0, 4)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", hover)
	b.add_theme_color_override("font_pressed_color", hover)
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.45))
	for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	_root.add_child(b)
	return b


func _put_down() -> void:
	_text_button("放下", Vector2(PANEL_X + 120, 240), close)


## 刚打开的 0.35 秒里不认点击：双击仪器时，第二下会直接点进刚打开的这一页（透镜白白照掉、电话一开就关）。
func _guard_clicks() -> void:
	var g := Control.new()
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(g)
	get_tree().create_timer(0.35).timeout.connect(g.queue_free)
