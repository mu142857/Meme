class_name TempView
extends CanvasLayer

## 测温枪的检测页（第 3 晚解锁，第二页点洞洞板上的测温枪打开）。
## 左边：放大的监控画面（同一个走廊、同一个来访者、同样的老电视滤镜，跟着它呼吸），鼠标是一个准星。
## 点它身上 → 测出体温；点到空的地方 → 测到的是墙（室温）。
## 右边：枪上的读数（大字）、档案里写的热度范围（数值页那一行，当场对照）、最近几次读数。
## 读数：真身在档案范围里，每次差不了 0.1；假货看 visitor.temp（Shared/anomaly.gd）：
##   offset 偏一截 / room 和室温一样 / jump 每次都乱跳 / none 测不出（---）/ spot 头上烫 / neg 负的
## 点「放下」或者右边空白处关掉。第 140 层，和特写一样。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const TV: Shader = preload("res://Shared/cctv.gdshader")
const VIEW := Rect2(18, 22, 264, 231)        # 放大的监控画面（和监控屏一样 242:212 的比例）
const PANEL_X := 296.0
const INK := Color(0.9, 0.88, 0.85)
const DIM := Color(0.62, 0.6, 0.58)
const LCD := Color8(150, 236, 170)
const ROOM := 20.5                            # 走廊的室温

var feed: CctvFeed
var gen: VisitorGen
var is_open := false
var _root: Control
var _view: Control
var _bg: TextureRect
var _body: Sprite2D
var _cross: Control
var _reading: Label
var _note: Label
var _history: Label
var _range: Label
var _shots: Array = []
var _zoom := 1.0
var _extras := {}             # 雨、伞、号码布（ToolPage.mirror_extras）


func open(f: CctvFeed, g: VisitorGen) -> void:
	feed = f
	gen = g
	layer = 140
	_zoom = VIEW.size.x / 242.0
	_build()
	is_open = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	_guard_clicks()
	Sfx.play(self, &"paper")


func close() -> void:
	if not is_open:
		return
	is_open = false
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	closed.emit()


func _process(_d: float) -> void:
	if _body == null or feed == null:
		return
	# 跟着监控画面里的样子走：同一张图、同样的怪异、同样的呼吸和动作
	var fb: Sprite2D = feed._body
	_bg.texture = feed._bg.texture
	_bg.modulate = feed._bg.modulate
	_body.visible = fb.visible and not feed.visitor.is_empty()
	_body.texture = fb.texture
	_body.offset = fb.offset
	_body.flip_h = fb.flip_h
	_body.rotation = fb.rotation
	_body.scale = fb.scale * _zoom
	_body.position = (feed._holder.position + fb.position.rotated(0.0)) * _zoom
	_body.texture_filter = fb.texture_filter
	ToolPage.sync_extras(feed, _extras, _zoom)
	_cross.queue_redraw()


# ---------------------------------------------------------------------------
# 测
# ---------------------------------------------------------------------------

func _measure(at: Vector2) -> void:
	var v: Dictionary = feed.visitor
	if not v.is_empty():                             # 记一笔：对它用过测温枪（成就看）
		if not v.has("used"):
			v["used"] = {}
		v.used["thermometer"] = true
	var hit := false
	var local := Vector2.ZERO
	if _body.visible and _body.texture != null:
		local = _body.to_local(at)
		hit = _body.is_pixel_opaque(local)
	var text := ""
	var note := ""
	if not hit:
		text = "%.1f℃" % (ROOM + randf_range(-0.4, 0.4))
		note = "测到的是墙。"
	else:
		var r := gen.heat_range(str(v.get("meme", "")))
		if not v.has("temp_base"):                 # 离两头各留 0.1：加上 ±0.1 的抖动，真身也不会测出档案范围
			v["temp_base"] = randf_range(r.x + 0.1, r.y - 0.1) if r.y - r.x > 0.2 else (r.x + r.y) * 0.5
		var tp: Dictionary = v.get("temp", {})
		# 今夜快讯「暖气坏了」：今晚的体温都偏一截；没看快讯的假货（noshift）还是档案里的数
		var shift := 0.0 if str(tp.get("mode", "")) == "noshift" else NightRules.temp_shift()
		var base: float = v.temp_base + shift
		var t := base + randf_range(-0.1, 0.1)
		match str(tp.get("mode", "")):
			"offset":                                # 偏一截，而且一定落在档案范围外面至少 0.2（「稍微高一点」以前常常还在范围里）
				var d := float(tp.get("d", 0.0))
				t = base + d
				t = maxf(t, r.y + shift + 0.3) if d > 0.0 else minf(t, r.x + shift - 0.3)
				t += randf_range(-0.1, 0.1)
			"room":
				t = ROOM + 1.0 + randf_range(-0.3, 0.3)
			"jump":
				t = randf_range(r.x - 6.0, r.y + 6.0)
			"neg":
				t = -base + randf_range(-0.1, 0.1)
			"spot":
				var tex_h := float(_body.texture.get_height())
				if (local.y - _body.offset.y) < tex_h * 0.35:
					t = r.y + randf_range(3.0, 4.5)
		text = "---" if str(tp.get("mode", "")) == "none" else "%.1f℃" % t
	_reading.text = text
	_note.text = note
	_shots.push_front(text + ("（墙）" if not hit else ""))
	_shots = _shots.slice(0, 4)
	_history.text = "最近：\n" + "\n".join(_shots)
	Sfx.play(self, &"beep")


# ---------------------------------------------------------------------------
# 搭画面
# ---------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close())                                    # 点画面以外的地方就放下
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color8(16, 12, 22, 255)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	# 放大的监控画面
	_view = Control.new()
	_view.position = VIEW.position
	_view.size = VIEW.size
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_view.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_view.accept_event()
			_measure(_view.get_global_mouse_position()))
	_root.add_child(_view)
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_bg)
	_bg.size = VIEW.size
	var holder := Node2D.new()
	_view.add_child(holder)
	_body = Sprite2D.new()
	_body.centered = false
	_body.material = feed._fx                          # 同一份怪异参数
	holder.add_child(_body)
	var tv := ColorRect.new()
	tv.size = VIEW.size
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = TV
	tv.material = m
	_view.add_child(tv)
	CheapTV.cover(tv)                                   # 极简画质换成不读屏幕的便宜滤镜（Shared/cheap_tv.gd）
	_extras = ToolPage.mirror_extras(feed, _view, holder, _body)
	_cross = Control.new()                              # 准星
	_cross.size = VIEW.size
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	_view.add_child(_cross)
	var frame := Panel.new()                            # 画面外一圈细框
	var fs := StyleBoxFlat.new()
	fs.draw_center = false
	fs.border_color = Color(0.9, 0.88, 0.85, 0.35)
	fs.set_border_width_all(1)
	fs.anti_aliasing = false
	frame.add_theme_stylebox_override("panel", fs)
	frame.position = VIEW.position - Vector2(2, 2)
	frame.size = VIEW.size + Vector2(4, 4)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(frame)

	# 右边：读数和对照
	_label("测温枪", Vector2(PANEL_X, 22), INK, 14)
	var lcd := ColorRect.new()
	lcd.color = Color8(20, 34, 26)
	lcd.position = Vector2(PANEL_X, 44)
	lcd.size = Vector2(164, 44)
	lcd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(lcd)
	_reading = _label("--.-℃", Vector2(PANEL_X + 8, 50), LCD, 28)
	_note = _label("", Vector2(PANEL_X, 92), DIM, 14)
	var r := gen.heat_range(str(feed.visitor.get("meme", "")))
	var who := str(feed.visitor.get("label", ""))
	_range = _label(("卡上体温：\n%.1f～%.1f℃" % [r.x, r.y]) if who != "" else "校门口没人。", Vector2(PANEL_X, 118), INK, 14)
	_history = _label("", Vector2(PANEL_X, 160), DIM, 14)
	_label("点它身上测温", Vector2(VIEW.position.x, VIEW.end.y + 3), DIM, 14)
	var put := Button.new()
	put.text = "放下"
	put.flat = true
	put.position = Vector2(PANEL_X + 120, 236)
	put.add_theme_font_override("font", FONT)
	put.add_theme_font_size_override("font_size", 14)
	put.add_theme_color_override("font_color", DIM)
	put.add_theme_color_override("font_hover_color", INK)
	for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
		put.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	put.pressed.connect(close)
	_root.add_child(put)


func _label(s: String, at: Vector2, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _draw_cross() -> void:
	var p := _view.get_local_mouse_position()
	if not Rect2(Vector2.ZERO, VIEW.size).has_point(p):
		return
	p = p.floor()
	var c := Color(1.0, 0.35, 0.3, 0.9)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		for i in range(3, 9):
			_cross.draw_rect(Rect2(p + d * i, Vector2.ONE), c)
	_cross.draw_rect(Rect2(p, Vector2.ONE), c)


## 刚打开的 0.35 秒里不认点击：双击仪器时，第二下会直接点进刚打开的这一页（透镜白白照掉、电话一开就关）。
func _guard_clicks() -> void:
	var g := Control.new()
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(g)
	get_tree().create_timer(0.35).timeout.connect(g.queue_free)
