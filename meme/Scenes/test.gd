extends Node

## 测试场景：看监控画面的效果、跟来访者对话。在编辑器里打开 Scenes/test.tscn，按 F6（运行当前场景）。
## - 监控屏里是入馆走廊（Art/feed/feed_corridor.png），来访者站在地上，轻轻呼吸；整块画面盖着老电视滤镜（Shared/cctv.gdshader）。
## - 点监控屏下边框的「按住说话」键（或按空格），屏幕下半出现问题列表，点一个问。
##   画面上先出你的问题，再一个字一个字出它的回答，同时放它的声音、换说话的姿势，说完回到平时的姿势。
## - 右下角主机上三个按钮换来访者：奶龙(真)、奶龙(假)（笑声换成别人的）、袋鼠。来访者和回答在 Data/test_visitors.json。
## - 人脸识别读数：来访者一出现先显示「识别中……」，一秒后「未识别到人脸」。
## 调试截图：Godot --path . res://Scenes/test.tscn -- --shot=<png> [--ask=0] [--visitor=1]

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const SHADER: Shader = preload("res://Shared/cctv.gdshader")
const VISITOR_H := 150.0      # 来访者在监控画面里多高（像素）
const FLOOR_Y := 190.0        # 脚踩的位置（监控画面里）
const TYPE_SPEED := 0.05      # 回答每个字的间隔（秒）
const HOLD := 2.2             # 说完以后停多久再收起字幕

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
		var base := VISITOR_H / _body.texture.get_height()
		_body.scale = Vector2(base, base * k)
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
	_body.texture = load(visitor.idle)
	_body.offset = Vector2(-_body.texture.get_width() * 0.5, -_body.texture.get_height())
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
	var pose: Texture2D = load(talk[randi() % talk.size()])
	_body.texture = pose
	_body.offset = Vector2(-pose.get_width() * 0.5, -pose.get_height())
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
	var idle: Texture2D = load(visitor.idle)
	_body.texture = idle
	_body.offset = Vector2(-idle.get_width() * 0.5, -idle.get_height())
	_talking = false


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
	var shadow := Sprite2D.new()       # 脚下一团淡淡的影子，让它站在地上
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
