extends Node

## 测试场景：看监控画面的效果、跟来访者对话。在编辑器里打开 Scenes/test.tscn，按 F6（运行当前场景）。
## - 监控屏里是入馆走廊（Art/feed/feed_corridor.png），来访者站在地上，轻轻呼吸；整块画面盖着老电视滤镜（Shared/cctv.gdshader）。
## - 点监控屏下边框的「按住说话」键（或按空格），屏幕下半出现问题列表，点一个问。
##   画面上先出你的问题，再一个字一个字出它的回答，同时放它的声音、换说话的姿势，说完回到平时的姿势。
## - 右下角主机上三个按钮换来访者：奶龙(真)、奶龙(假)（笑声换成别人的）、袋鼠。来访者和回答在 Data/test_visitors.json。
## - 人脸识别读数：来访者一出现先显示「识别中……」，一秒后「未识别到人脸」。
## - 摆放看图的边：图被切齐的那条边（不透明的像素贴着图边）就贴到监控画面的同一条边上，不然像一块剪纸飘在走廊里。
##     底边切齐（胸像，比如牛来）          贴着画面底边，放大到画面九成高，像凑到了镜头跟前
##     底边 + 左右都切齐（14 酱这种头像）   再撑满画面宽度，两边的切口正好落在画面边上
##     只有左边或右边切齐                  贴到那一边
##     四边都没碰到（全身像）              站在走廊地上（FLOOR_Y），脚下有影子
## - 两个姿势之间没有动画（比如奶龙从站着到大笑），换的时候画面花一下（滤镜的 burst：撕裂 + 模糊 + 雪花），
##   在最花的那一刻换图，看起来就是信号一抖、人已经换了动作。
## 调试截图：Godot --path . res://Scenes/test.tscn -- --shot=<png> [--ask=0] [--visitor=1]

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const SHADER: Shader = preload("res://Shared/cctv.gdshader")
const VISITOR_H := 150.0      # 来访者在监控画面里多高（像素）
const FLOOR_Y := 190.0        # 脚踩的位置（监控画面里）
const TYPE_SPEED := 0.05      # 回答每个字的间隔（秒）
const HOLD := 2.2             # 说完以后停多久再收起字幕
const BURST_TIME := 0.22      # 花屏一次多久（一半变花、一半恢复）
const EDGE_CUT := 0.25        # 图的一条边上，不透明像素超过这个比例，就算这条边是切齐的
const BUST_H := 0.9           # 只有底边切齐时，占画面多高

var visitors: Array = []
var visitor: Dictionary = {}

@onready var _page: Node2D = $PageMonitors
var _feed: Control
var _body: Sprite2D
var _caption: Label
var _menu: PanelContainer
var _menu_list: VBoxContainer
var _voice: AudioStreamPlayer
var _cam: Label
var _rec: Label
var _talking := false
var _t := 0.0
var _screen := Rect2()
var _tv: ShaderMaterial
var _holder: Node2D
var _shadow: Sprite2D
var _base := 1.0             # 当前姿势的缩放（呼吸在这个上面轻轻伸缩）
var _edges := {}             # 贴图 -> 四条边的不透明比例（算一次记住）


func _ready() -> void:
	visitors = JSON.parse_string(FileAccess.get_file_as_string("res://Data/test_visitors.json"))
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json"))
	var s: Array = g.cctv.screen
	_screen = Rect2(s[0], s[1], s[2], s[3])
	_build_feed()
	_build_menu()
	_build_switcher()
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Sound"
	add_child(_voice)
	var ptt: Array = g.cctv.ptt
	var ptt_hit := Control.new()
	ptt_hit.position = Vector2(ptt[0], ptt[1])
	ptt_hit.size = Vector2(ptt[2] - ptt[0] + 1, ptt[3] - ptt[1] + 1)
	ptt_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ptt_hit.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_toggle_menu())
	$UI.add_child(ptt_hit)
	set_visitor(0)
	_debug()


func _process(delta: float) -> void:
	_t += delta
	if _body.texture != null:
		# 呼吸：脚不动，身子轻轻上下伸缩
		var k := 1.0 + sin(_t * 2.2) * 0.008
		_body.scale = Vector2(_base, _base * k)
	_rec.visible = fmod(_t, 1.2) < 0.7
	_cam.text = "CAM-01 入馆口  02:%02d:%02d" % [int(_t / 60.0) % 60 + 47, int(_t) % 60]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") and not event.is_echo():
		_toggle_menu()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------

func set_visitor(i: int) -> void:
	visitor = visitors[i]
	_voice.stop()
	_talking = false
	_caption.text = ""
	_place(load(visitor.idle))
	_menu.visible = false
	_fill_menu()
	_page.set_readout("识别中……")
	get_tree().create_timer(1.0).timeout.connect(func() -> void: _page.set_readout("未识别到人脸"))


func ask(question: String) -> void:
	if _talking:
		return
	_talking = true
	_menu.visible = false
	_page.get_node("CCTV/PttDown").visible = true
	_caption.add_theme_color_override("font_color", Color8(170, 200, 255))
	_caption.text = "你：" + question
	await get_tree().create_timer(0.9).timeout
	_page.get_node("CCTV/PttDown").visible = false
	var talk: Array = visitor.talk
	_swap_pose(load(talk[randi() % talk.size()]))
	if str(visitor.voice) != "":
		_voice.stream = load(visitor.voice)
		_voice.play()
	_caption.add_theme_color_override("font_color", Color8(240, 240, 220))
	var answer: String = visitor.answers[question]
	_caption.text = ""
	for ch in answer:
		_caption.text += ch
		await get_tree().create_timer(TYPE_SPEED).timeout
	await get_tree().create_timer(HOLD).timeout
	_caption.text = ""
	_swap_pose(load(visitor.idle))
	_talking = false


## 换姿势：画面花一下，最花的时候换图。和现在一样就不花。
func _swap_pose(tex: Texture2D) -> void:
	if tex == _body.texture:
		return
	var tw := create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, BURST_TIME * 0.5)
	tw.tween_callback(_place.bind(tex))
	tw.tween_method(_set_burst, 1.0, 0.0, BURST_TIME * 0.5)


## 换上这张图，按它哪几条边是切齐的来决定放在哪、放多大（见文件开头）。
func _place(tex: Texture2D) -> void:
	_body.texture = tex
	_body.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())   # 原点在底边正中
	var e := _edge_cut(tex)
	var size := _screen.size
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	if e.bottom:
		_base = size.x / w if e.left and e.right else size.y * BUST_H / h
		var half := w * _base * 0.5
		var x := size.x * 0.5
		if e.left and not e.right:
			x = half
		elif e.right and not e.left:
			x = size.x - half
		_holder.position = Vector2(x, size.y)
		_shadow.visible = false
	else:
		_base = VISITOR_H / h
		_holder.position = Vector2(size.x * 0.5, FLOOR_Y)
		_shadow.visible = true
	_body.scale = Vector2(_base, _base)


func _edge_cut(tex: Texture2D) -> Dictionary:
	if _edges.has(tex):
		return _edges[tex]
	var img := tex.get_image()
	img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var count := func(points: Array) -> bool:
		var n := 0
		for p: Vector2i in points:
			if img.get_pixelv(p).a > 0.5:
				n += 1
		return n > points.size() * EDGE_CUT
	var xs := range(0, w, maxi(1, w / 64))
	var ys := range(0, h, maxi(1, h / 64))
	var r := {
		"bottom": count.call(xs.map(func(x: int) -> Vector2i: return Vector2i(x, h - 1))),
		"top": count.call(xs.map(func(x: int) -> Vector2i: return Vector2i(x, 0))),
		"left": count.call(ys.map(func(y: int) -> Vector2i: return Vector2i(0, y))),
		"right": count.call(ys.map(func(y: int) -> Vector2i: return Vector2i(w - 1, y))),
	}
	_edges[tex] = r
	return r


func _set_burst(v: float) -> void:
	_tv.set_shader_parameter("burst", v)


func _toggle_menu() -> void:
	if not _talking:
		_menu.visible = not _menu.visible


# ---------------------------------------------------------------------------
# 搭画面
# ---------------------------------------------------------------------------

func _build_feed() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_feed = Control.new()
	_feed.name = "Feed"
	_feed.position = _screen.position
	_feed.size = _screen.size
	_feed.clip_contents = true
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.material = unshaded
	var cctv := _page.get_node("CCTV")
	cctv.add_child(_feed)
	cctv.move_child(_feed, cctv.get_node("Frame").get_index())   # 在外壳下面：屏幕的圆角由外壳盖住

	var bg := TextureRect.new()
	bg.texture = load("res://Art/feed/feed_corridor.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_feed.add_child(bg)
	bg.size = _screen.size          # 走廊图是 2 倍大的，缩进屏幕

	var holder := Node2D.new()
	holder.position = Vector2(_screen.size.x * 0.5, FLOOR_Y)
	_feed.add_child(holder)
	_holder = holder
	var shadow := Sprite2D.new()
	_shadow = shadow       # 脚下一团淡淡的影子，让它站在地上
	var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 64:
			var d := Vector2((x - 31.5) / 32.0, (y - 7.5) / 8.0).length()
			img.set_pixel(x, y, Color(0.05, 0.06, 0.08, clampf(1.0 - d, 0.0, 1.0) * 0.45))
	shadow.texture = ImageTexture.create_from_image(img)
	shadow.scale = Vector2(1.6, 1.0)
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	holder.add_child(shadow)
	_body = Sprite2D.new()
	_body.centered = false
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # 梗图保持高清
	holder.add_child(_body)

	_cam = _label(Color8(230, 236, 220))
	_cam.position = Vector2(5, 2)
	_feed.add_child(_cam)
	_rec = _label(Color8(240, 90, 90))
	_rec.text = "● REC"
	_rec.position = Vector2(_screen.size.x - 46, 2)
	_feed.add_child(_rec)
	_caption = _label(Color8(240, 240, 220))
	_caption.position = Vector2(6, _screen.size.y - 20)
	_caption.size = Vector2(_screen.size.x - 12, 18)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_caption.add_theme_constant_override("shadow_offset_x", 1)
	_caption.add_theme_constant_override("shadow_offset_y", 1)
	_feed.add_child(_caption)

	var tv := ColorRect.new()            # 最上面一层：老电视滤镜，处理它下面整块画面
	tv.size = _screen.size
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	tv.material = mat
	_tv = mat
	_feed.add_child(tv)
	for c in _feed.get_children():
		if c != tv and c is CanvasItem:
			(c as CanvasItem).use_parent_material = true
	for c in holder.get_children():
		(c as CanvasItem).use_parent_material = true


# 问题列表：在监控屏下半，深色半透明框，和设置菜单一个样子。不在电视滤镜里，字是清楚的。
func _build_menu() -> void:
	_menu = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.1, 0.9)
	style.border_color = Color(0.9, 0.88, 0.85, 0.4)
	style.set_border_width_all(1)
	style.set_content_margin_all(6)
	style.anti_aliasing = false
	_menu.add_theme_stylebox_override("panel", style)
	_menu.position = _screen.position + Vector2(10, 92)
	_menu.custom_minimum_size = Vector2(_screen.size.x - 20, 0)
	_menu.visible = false
	$UI.add_child(_menu)
	_menu_list = VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation", 0)
	_menu.add_child(_menu_list)


func _fill_menu() -> void:
	for c in _menu_list.get_children():
		_menu_list.remove_child(c)
		c.queue_free()
	for q: String in visitor.answers:
		_menu_list.add_child(_button(q, ask.bind(q)))


func _build_switcher() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(282, 246)   # 放在主机下半截上，不挡监控屏
	row.add_theme_constant_override("separation", 6)
	$UI.add_child(row)
	for i in visitors.size():
		row.add_child(_button(visitors[i].label, set_visitor.bind(i)))


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 18)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(0.75, 0.73, 0.7))
	for st in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(st, Color.WHITE)
	b.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	b.pressed.connect(action)
	return b


func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _debug() -> void:
	var path := ""
	var q := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--visitor="):
			set_visitor(int(arg.trim_prefix("--visitor=")))
		elif arg.begins_with("--ask="):
			q = int(arg.trim_prefix("--ask="))
		elif arg == "--burst":
			_set_burst.call_deferred(0.7)
			set_process(false)
		elif arg == "--menu":
			_menu.visible = true
	if q >= 0:
		ask.call_deferred(visitor.answers.keys()[q])
	if path.is_empty():
		return
	await get_tree().create_timer(2.6 if q >= 0 else 1.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
