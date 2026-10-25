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
	_mirror.extras = mirror_extras(feed, view, holder, body)
	return view


## 监控画面上叠的那些也照着画：下雨地面发暗、两层雨丝（盖在人前面）、头上那把通用的伞、运动会胸前的号码布。
## 原来工具页只镜像了背景和人，玩家报「测温枪一测，雨和号码布都没了」。测温枪（TempView）也用这两个。
static func mirror_extras(f: CctvFeed, view: Control, holder: Node2D, body: Sprite2D) -> Dictionary:
	var wet := ColorRect.new()
	wet.size = view.size
	wet.color = Color(0, 0, 0, 0)
	wet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(wet)
	view.move_child(wet, holder.get_index())          # 背景上面、人下面
	var umbrella := Sprite2D.new()
	umbrella.texture = f._umbrella.texture
	umbrella.offset = f._umbrella.offset
	umbrella.centered = false
	umbrella.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	umbrella.visible = false
	holder.add_child(umbrella)
	var bib := CctvFeed.Bib.new()
	bib.visible = false
	body.add_child(bib)
	var rain: Array = []
	for r: Sprite2D in f._rain:
		var s := Sprite2D.new()
		s.texture = r.texture
		s.centered = false
		s.region_enabled = true
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.visible = false
		view.add_child(s)
		view.move_child(s, holder.get_index() + 1 + rain.size())   # 人上面、老电视滤镜下面
		rain.append(s)
	return {"wet": wet, "umbrella": umbrella, "bib": bib, "rain": rain}


static func sync_extras(f: CctvFeed, ex: Dictionary, z: float) -> void:
	(ex.wet as ColorRect).color = f._wet.color
	var u: Sprite2D = ex.umbrella
	u.visible = f._umbrella.visible and not f.visitor.is_empty()
	if u.visible:
		u.position = (f._holder.position + f._umbrella.position) * z
		u.scale = f._umbrella.scale * z
	var b: CctvFeed.Bib = ex.bib
	b.visible = f._bib.visible and not f.visitor.is_empty()
	if b.visible:
		b.position = f._bib.position
		b.rotation = f._bib.rotation
		b.modulate = f._bib.modulate
		if b.text != f._bib.text or b.w != f._bib.w or b.white != f._bib.white:   # 换人、换姿势时才重画
			b.w = f._bib.w
			b.white = f._bib.white
			b.text = f._bib.text
			b.queue_redraw()
	for i in ex.rain.size():
		var s: Sprite2D = ex.rain[i]
		var r: Sprite2D = f._rain[i]
		s.visible = r.visible
		if s.visible:
			s.modulate = r.modulate
			s.region_rect = r.region_rect
			s.scale = r.scale * z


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
	sync_extras(feed, _mirror.extras, z)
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
