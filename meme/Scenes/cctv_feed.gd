class_name CctvFeed
extends Node

## 监控画面：单元走廊 + 来访者 + 老电视滤镜 + 问话。放在 PageMonitors 下面（做成它的子节点），
## 第一页隐藏时这些也跟着隐藏。教学关和测试场景共用。
## - 来访者（set_visitor）：一个字典，见 Data/test_visitors.json：idle 平时的图、talk 说话的图、loop 动作循环、
##   voice 声音、answers 问题 -> 回答、meme 档案 id。
## - 摆放看图的边：图被切齐的那条边贴到画面的同一条边上（胸像贴底边，头像撑满宽度，全身像站在地上）。
## - 换姿势时画面花一下（滤镜的 burst），最花的时候换图。
## - 直接点监控画面（或按住说话键、空格）弹出问题列表，点一个问；画面上先出你的问题，再一个字一个字出回答。
## - 走廊：来访者走进它要去的单元（Game.UNITS，按档案里的 kind；假货可能走错：unit_override），
##   背景换成那个单元的走廊（Art/feed/feed_corridor_A～E.png），左上角机位跟着变。
## - 来访者可以自带背景（backdrop：走进单元后背景换成它，比如木木用他的头像）、按像素画显示（pixel：最近邻，
##   不平滑）；stand = true 时不管图边切没切齐，都站在地上。
## - 它也会主动开口（prompt）：字幕一个字一个字出它的话，下面出几个回答让你选，选完画面上出「你：……」。
## - 人脸识别读数：识别中 → 未识别到人脸 → 读数窗闪几下 → 识别类型：××（档案里的 kind；假货可能被改过：kind_override）。
## - 假货的画面破绽（visitor.fx，VisitorGen 生成）：左右反、颜色偏、太对称、污渍、眼睛发红/黑洞/变大、嘴没了，
##   用 Shared/visitor_fx.gdshader 直接改图；眼睛和嘴的位置跟着姿势换（visitor.points）。声音变调用 visitor.pitch。

signal asked(question: String)
signal answered(question: String)
signal scanned(kind: String)
signal chosen(option: String)

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const SHADER: Shader = preload("res://Shared/cctv.gdshader")
const FX: Shader = preload("res://Shared/visitor_fx.gdshader")
const VISITOR_H := 150.0
const FLOOR_Y := 190.0
const TYPE_SPEED := 0.05
const HOLD := 2.2
const BURST_TIME := 0.22
const EDGE_CUT := 0.25
const BUST_H := 0.9

var visitor: Dictionary = {}
var talking := false
var can_ask := true            # 为 false 时点画面不出问题列表
var voice_on_answer := true    # 回答时放不放它的声音（教学关前半段不放，免得笑声提前露馅）
var choosing := false          # 它主动问你话、等你选回答的时候（这时点画面不会收起选项）

var _page: Node2D
var _screen := Rect2()
var _feed: Control
var _bg: TextureRect
var unit := "A"                # 现在监控切在哪个单元
var _body: Sprite2D
var _holder: Node2D
var _shadow: Sprite2D
var _caption: Label
var _cam: Label
var _rec: Label
var _tv: ShaderMaterial
var _menu: PanelContainer
var _menu_list: VBoxContainer
var _voice: AudioStreamPlayer
var _base := 1.0
var _edges := {}
var _loop: Array = []
var _loop_t := 0.0
var _t := 0.0
var _scan_id := 0
var _memes: Array = []
var _fx: ShaderMaterial
var _card: Control             # 封存后盖在画面上的「无信号 / 清除成功」
var _card_title: Label
var _card_sub: Label
var _alarm: ColorRect          # 封存时监控屏闪红
var _boot: Control             # 开机蓝屏：进度条 + 自检的字
var _boot_status: Label
var _boot_pct: Label
var _boot_bar: Control
var _boot_p := 0.0


func _ready() -> void:
	_page = get_parent()
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json"))
	var s: Array = g.cctv.screen
	_screen = Rect2(s[0], s[1], s[2], s[3])
	_memes = JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json"))
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Sound"
	add_child(_voice)
	_build_feed()
	_build_input(g)
	clear_visitor()


func _process(delta: float) -> void:
	_t += delta
	if _body.visible and _body.texture != null:
		var k := 1.0 + sin(_t * 2.2) * 0.008
		_body.scale = Vector2(_base, _base * k)
	_rec.visible = fmod(_t, 1.2) < 0.7
	_cam.text = "CAM-0%d %s单元  02:%02d:%02d" % ["ABCDE".find(unit) + 1, unit, int(_t / 60.0) % 60 + 47, int(_t) % 60]
	if not _loop.is_empty() and not talking:
		_loop_t += delta
		var f: Texture2D = _loop[int(_loop_t * float(visitor.get("loop_fps", 8))) % _loop.size()]
		if f != _body.texture:
			_place(f)


func _unhandled_input(event: InputEvent) -> void:
	if _page.visible and event.is_action_pressed(&"ui_accept") and not event.is_echo():
		toggle_menu()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# 来访者
# ---------------------------------------------------------------------------

## 换来访者（画面花一下）。scan = true 时顺便跑一遍人脸识别读数。
func set_visitor(v: Dictionary, scan := true) -> void:
	visitor = v
	_voice.stop()
	talking = false
	_caption.text = ""
	_menu.visible = false
	_loop = []
	_loop_t = 0.0
	for path: String in v.get("loop", []):
		_loop.append(load(path))
	_fill_menu()
	_voice.pitch_scale = float(v.get("pitch", 1.0))
	var fx: Dictionary = v.get("fx", {})
	for k in ["hue_shift", "symmetric", "stain", "eye_glow", "eye_hollow", "eye_big", "mouth_gone"]:
		_fx.set_shader_parameter(k, float(fx.get(k, 0.0)))
	_body.flip_h = bool(fx.get("mirror", false))
	var u := unit_of_visitor(v)
	burst(func() -> void:
		_set_unit(u)
		if v.has("backdrop"):
			_bg.texture = load(str(v.backdrop))
		_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if v.get("pixel", false) else CanvasItem.TEXTURE_FILTER_LINEAR
		_card.visible = false
		_body.visible = true
		_place(load(v.idle)))
	if scan:
		run_scan()


## 走廊里没人。
func clear_visitor() -> void:
	visitor = {}
	_loop = []
	_body.visible = false
	_shadow.visible = false
	_caption.text = ""
	_menu.visible = false


## 封存（约 3.6 秒，可以 await）：监控屏整块红光闪几下（警报；只闪这块屏，不是整个画面），监控画面猛花一下、人没了，
## 换成「无信号」（雪花 + 字闪），再花一下变「清除成功」，最后回到空走廊。读数跟着走：无信号 → 清除成功。
func capture() -> void:
	_scan_id += 1
	_voice.stop()
	talking = false
	_menu.visible = false
	_alarm.visible = true
	var red := create_tween()
	for a: Array in [[0.7, 0.05], [0.15, 0.28], [0.6, 0.06], [0.1, 0.28], [0.45, 0.06], [0.0, 0.5]]:
		red.tween_property(_alarm, "color:a", a[0], a[1])
	red.tween_callback(func() -> void: _alarm.visible = false)

	var tw := create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, 0.12)
	tw.tween_callback(func() -> void:
		clear_visitor()
		_show_card("无信号", "NO SIGNAL", Color8(235, 70, 60))
		_tv.set_shader_parameter("noise_amount", 0.32)
		_tv.set_shader_parameter("glitch", 4.0)
		_page.set_readout("无信号"))
	tw.tween_method(_set_burst, 1.0, 0.0, 0.3)
	await tw.finished
	for i in 6:                                     # 「无信号」闪
		_card_title.visible = i % 2 == 0
		await get_tree().create_timer(0.2).timeout
	_card_title.visible = true

	tw = create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, 0.1)
	tw.tween_callback(func() -> void:
		_show_card("清除成功", "PURGE COMPLETE", Color8(150, 235, 160))
		_tv.set_shader_parameter("noise_amount", 0.05)
		_tv.set_shader_parameter("glitch", 1.0)
		_page.set_readout("清除成功"))
	tw.tween_method(_set_burst, 1.0, 0.0, 0.2)
	await tw.finished
	await get_tree().create_timer(1.5).timeout
	burst(func() -> void: _card.visible = false)


## 开机蓝屏摆出来，进度 0%（屏幕还黑着的时候先摆好，屏幕一闪露出来的就是它）。
func show_boot() -> void:
	_boot.visible = true
	_set_boot(0.0, "")


## 跑开机进度条（约 2.8 秒，可以 await）：一段一段往前走，中间卡一下，每段换一行自检的字；
## 到 100% 停一下，画面花一下切到走廊。
func run_boot() -> void:
	for step: Array in [[0.12, 0.3, "检测内存……"], [0.31, 0.35, "检测硬盘……"], [0.38, 0.5, "连接 CAM-01 入馆口……"],
			[0.66, 0.3, "载入人脸识别模块……"], [0.9, 0.45, "载入梗档案……"], [1.0, 0.2, "启动完成"]]:
		_boot_status.text = step[2]
		var tw := create_tween()
		tw.tween_method(_set_boot.bind(step[2]), _boot_p, step[0], step[1])
		await tw.finished
		await get_tree().create_timer(randf_range(0.05, 0.2)).timeout
	await get_tree().create_timer(0.35).timeout
	burst(func() -> void: _boot.visible = false)
	await get_tree().create_timer(BURST_TIME).timeout


func _set_boot(p: float, status: String) -> void:
	_boot_p = p
	_boot_status.text = status
	_boot_pct.text = "%d%%" % int(p * 100.0)
	_boot_bar.queue_redraw()


func _show_card(title: String, sub: String, color: Color) -> void:
	_card.visible = true
	_card_title.text = title
	_card_title.add_theme_color_override("font_color", color)
	_card_sub.text = sub
	_card_sub.add_theme_color_override("font_color", color.darkened(0.25))


func ask(question: String) -> void:
	if talking or visitor.is_empty():
		return
	talking = true
	_menu.visible = false
	asked.emit(question)
	_page.get_node("CCTV/PttDown").visible = true
	_caption.add_theme_color_override("font_color", Color8(170, 200, 255))
	_caption.text = "你：" + question
	await get_tree().create_timer(0.9).timeout
	_page.get_node("CCTV/PttDown").visible = false
	var talk: Array = visitor.talk
	swap_pose(load(talk[randi() % talk.size()]))
	if voice_on_answer:
		play_voice()
	_caption.add_theme_color_override("font_color", Color8(240, 240, 220))
	var answer: String = visitor.answers[question]
	_caption.text = ""
	for ch in answer:
		_caption.text += ch
		await get_tree().create_timer(TYPE_SPEED).timeout
	await get_tree().create_timer(HOLD).timeout
	_caption.text = ""
	swap_pose(load(visitor.idle))
	talking = false
	answered.emit(question)


## 它主动问你一句，等你从 options 里选一个，返回选了哪个。
func say(line: String, hold := 2.0) -> void:
	talking = true
	_menu.visible = false
	_caption.add_theme_color_override("font_color", Color8(240, 240, 220))
	_caption.text = ""
	for ch in line:
		_caption.text += ch
		await get_tree().create_timer(TYPE_SPEED).timeout
	await get_tree().create_timer(hold).timeout
	_caption.text = ""
	talking = false


## （prompt 见下）它自己说一句不用你选的话用 say()，说完停 hold 秒。
func prompt(line: String, options: Array) -> String:
	talking = true
	choosing = true
	_menu.visible = false
	_caption.add_theme_color_override("font_color", Color8(240, 240, 220))
	_caption.text = ""
	for ch in line:
		_caption.text += ch
		await get_tree().create_timer(TYPE_SPEED).timeout
	_fill_menu(options)
	_menu.visible = true
	if "--auto-choose" in OS.get_cmdline_user_args():     # 调试截图：自动选第一个
		get_tree().create_timer(0.5).timeout.connect(func() -> void: chosen.emit(options[0]))
	var opt: String = await chosen
	_menu.visible = false
	choosing = false
	_caption.add_theme_color_override("font_color", Color8(170, 200, 255))
	_caption.text = "你：" + opt
	await get_tree().create_timer(1.2).timeout
	_caption.text = ""
	_fill_menu()
	talking = false
	return opt


## 放它的声音（visitor.voice）。
func play_voice() -> void:
	if str(visitor.get("voice", "")) != "":
		_voice.stream = load(visitor.voice)
		_voice.play()


## 它自己开始笑（教学关）：换几次说话的姿势，同时放声音 times 遍，最后回到平时的样子。
func laugh(times := 2) -> void:
	if visitor.is_empty():
		return
	talking = true
	_menu.visible = false
	var talk: Array = visitor.talk
	for i in times:
		swap_pose(load(talk[i % talk.size()]))
		play_voice()
		var len := 2.0
		if _voice.stream != null:
			len = maxf(1.0, _voice.stream.get_length())
		await get_tree().create_timer(len * 0.5).timeout
		swap_pose(load(talk[(i + 1) % talk.size()]))
		await get_tree().create_timer(len * 0.5 + 0.2).timeout
	swap_pose(load(visitor.idle))
	talking = false


func swap_pose(tex: Texture2D) -> void:
	if tex == _body.texture:
		return
	burst(_place.bind(tex))


## 画面花一下，最花的时候执行 at_peak。
func burst(at_peak: Callable = Callable()) -> void:
	var tw := create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, BURST_TIME * 0.5)
	if at_peak.is_valid():
		tw.tween_callback(at_peak)
	tw.tween_method(_set_burst, 1.0, 0.0, BURST_TIME * 0.5)


func toggle_menu() -> void:
	if choosing:
		return
	if talking or visitor.is_empty() or not can_ask:
		_menu.visible = false
		return
	_menu.visible = not _menu.visible


## 它实际走进了哪个单元：档案类型对应的单元，假货可能走错。
func unit_of_visitor(v: Dictionary) -> String:
	return str(v.get("unit_override", Game.unit_of(kind_of(str(v.get("meme", ""))))))


func _set_unit(u: String) -> void:
	unit = u
	_bg.texture = load("res://Art/feed/feed_corridor_%s.png" % u)


func kind_of(meme_id: String) -> String:
	for m: Dictionary in _memes:
		if m.id == meme_id:
			return str(m.get("kind", "？"))
	return "？"


## 人脸识别读数：识别中 → 未识别到人脸 → 闪 → 识别类型。换来访者时上一轮作废。
func run_scan() -> void:
	_scan_id += 1
	var id := _scan_id
	_page.set_readout("识别中……")
	await get_tree().create_timer(1.0).timeout
	if id != _scan_id:
		return
	_page.set_readout("未识别到人脸")
	await get_tree().create_timer(1.4).timeout
	if id != _scan_id:
		return
	var readout: CanvasItem = _page.get_node("CCTV/Readout")
	var glow: CanvasItem = _page.get_node("CCTV/DisplayOn")
	for i in 6:
		readout.visible = i % 2 == 1
		glow.visible = i % 2 == 1
		await get_tree().create_timer(0.06 + randf() * 0.05).timeout
	readout.visible = true
	glow.visible = true
	if id == _scan_id:
		var kind := str(visitor.get("kind_override", kind_of(str(visitor.get("meme", "")))))
		_page.set_readout("识别类型：" + kind)
		scanned.emit(kind)


# ---------------------------------------------------------------------------
# 摆放
# ---------------------------------------------------------------------------

func _place(tex: Texture2D) -> void:
	_body.texture = tex
	_fx.set_shader_parameter("aspect", float(tex.get_height()) / tex.get_width())
	var pts: Dictionary = visitor.get("points", {}).get(tex.resource_path, {})
	var eyes: Array = pts.get("eyes", [])
	_fx.set_shader_parameter("eye1", Vector3(eyes[0][0], eyes[0][1], eyes[0][2]) if eyes.size() > 0 else Vector3(-1, -1, -1))
	_fx.set_shader_parameter("eye2", Vector3(eyes[1][0], eyes[1][1], eyes[1][2]) if eyes.size() > 1 else Vector3(-1, -1, -1))
	var m: Array = pts.get("mouth", [])
	_fx.set_shader_parameter("mouth", Vector4(m[0], m[1], m[2], m[3]) if m.size() == 4 else Vector4(-1, -1, -1, -1))
	_body.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
	var e := _edge_cut(tex)
	if visitor.get("stand", false):
		e = {"bottom": false, "top": false, "left": false, "right": false}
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
	# 抠图的边是软的，每条边看最靠边的 4 排，取最满的那一排
	var cut := func(side: String) -> bool:
		var best := 0.0
		for d in 4:
			var n := 0
			var total := 0
			var along := w if side == "top" or side == "bottom" else h
			for i in range(0, along, maxi(1, along / 64)):
				var p: Vector2i
				match side:
					"bottom": p = Vector2i(i, h - 1 - d)
					"top": p = Vector2i(i, d)
					"left": p = Vector2i(d, i)
					_: p = Vector2i(w - 1 - d, i)
				total += 1
				if img.get_pixelv(p).a > 0.2:
					n += 1
			best = maxf(best, float(n) / total)
		return best > EDGE_CUT
	var r := {"bottom": cut.call("bottom"), "top": cut.call("top"), "left": cut.call("left"), "right": cut.call("right")}
	_edges[tex] = r
	return r


func _set_burst(v: float) -> void:
	_tv.set_shader_parameter("burst", v)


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
	cctv.move_child(_feed, cctv.get_node("Frame").get_index())

	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_feed.add_child(_bg)
	_bg.size = _screen.size
	_set_unit(unit)

	_holder = Node2D.new()
	_feed.add_child(_holder)
	_shadow = Sprite2D.new()
	var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 64:
			var d := Vector2((x - 31.5) / 32.0, (y - 7.5) / 8.0).length()
			img.set_pixel(x, y, Color(0.05, 0.06, 0.08, clampf(1.0 - d, 0.0, 1.0) * 0.45))
	_shadow.texture = ImageTexture.create_from_image(img)
	_shadow.scale = Vector2(1.6, 1.0)
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_holder.add_child(_shadow)
	_body = Sprite2D.new()
	_body.centered = false
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fx = ShaderMaterial.new()
	_fx.shader = FX
	_body.material = _fx
	_holder.add_child(_body)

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

	_card = ColorRect.new()
	(_card as ColorRect).color = Color8(8, 8, 12)
	_card.size = _screen.size
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	_feed.add_child(_card)
	_card_title = _label(Color.WHITE)
	_card_title.add_theme_font_size_override("font_size", 28)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_title.position = Vector2(0, _screen.size.y * 0.5 - 26)
	_card_title.size = Vector2(_screen.size.x, 30)
	_card_title.use_parent_material = true
	_card.add_child(_card_title)
	_card_sub = _label(Color.WHITE)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_sub.position = Vector2(0, _screen.size.y * 0.5 + 6)
	_card_sub.size = Vector2(_screen.size.x, 16)
	_card_sub.use_parent_material = true
	_card.add_child(_card_sub)

	_build_boot()

	var tv := ColorRect.new()
	tv.size = _screen.size
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv = ShaderMaterial.new()
	_tv.shader = SHADER
	tv.material = _tv
	_feed.add_child(tv)
	for c in _feed.get_children():
		if c != tv and c is CanvasItem:
			(c as CanvasItem).use_parent_material = true
	_shadow.use_parent_material = true

	_alarm = ColorRect.new()                        # 封存时监控屏整块闪红（只是这块屏，不是整个画面）；放在滤镜上面，免得被褪色洗掉
	_alarm.color = Color(0.9, 0.04, 0.04, 0.0)
	_alarm.size = _screen.size
	_alarm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alarm.visible = false
	_alarm.use_parent_material = true
	_feed.add_child(_alarm)


# 开机蓝屏：老录像机那种整块蓝底，上面一条型号，中间「正在开机」和一格一格的进度条，下面一行自检的字。
# 盖在走廊和来访者上面、老电视滤镜下面（扫描线、色散照样有）。
func _build_boot() -> void:
	var w := _screen.size.x
	var h := _screen.size.y
	var bg := ColorRect.new()
	bg.color = Color8(30, 54, 160)
	bg.size = _screen.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	_feed.add_child(bg)
	_boot = bg
	var light := Color8(206, 218, 255)
	var dim := Color8(140, 160, 230)
	var add := func(c: CanvasItem) -> void:
		c.use_parent_material = true
		_boot.add_child(c)
	var model := _label(light)
	model.text = "MEME-ARCHIVE  DVR"
	model.position = Vector2(8, 4)
	add.call(model)
	var ver := _label(dim)
	ver.text = "V2.6"
	ver.position = Vector2(w - 40, 4)
	add.call(ver)
	var rule := ColorRect.new()
	rule.color = dim
	rule.position = Vector2(6, 22)
	rule.size = Vector2(w - 12, 1)
	add.call(rule)
	for spec: Array in [["梗档案馆  夜班监控", 58, dim], ["正在开机", 84, Color.WHITE]]:
		var l := _label(spec[2])
		l.text = spec[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, spec[1])
		l.size = Vector2(w, 16)
		add.call(l)
	_boot_bar = Control.new()
	_boot_bar.position = Vector2(24, 110)
	_boot_bar.size = Vector2(w - 48, 14)
	_boot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_bar.draw.connect(func() -> void:
		var s := _boot_bar.size
		_boot_bar.draw_rect(Rect2(Vector2.ZERO, s), light, false, 1.0)
		var n := int((s.x - 4.0) / 6.0)                     # 一格 4 像素宽，空 2 像素
		for i in int(n * _boot_p):
			_boot_bar.draw_rect(Rect2(3 + i * 6, 3, 4, s.y - 6), Color.WHITE))
	add.call(_boot_bar)
	_boot_pct = _label(light)
	_boot_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boot_pct.position = Vector2(0, 128)
	_boot_pct.size = Vector2(w, 16)
	add.call(_boot_pct)
	_boot_status = _label(dim)
	_boot_status.position = Vector2(8, h - 40)
	add.call(_boot_status)
	var foot := _label(Color(dim, 0.7))
	foot.text = "请勿关闭电源"
	foot.position = Vector2(8, h - 22)
	add.call(foot)


# 点画面 / 按住说话键弹问题列表。都放在第一页里（第二页时跟着藏起来），压暗对它们无效。
func _build_input(g: Dictionary) -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var screen_hit := Control.new()
	screen_hit.position = _screen.position
	screen_hit.size = _screen.size
	screen_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	screen_hit.gui_input.connect(_click_toggle)
	_page.add_child(screen_hit)
	var ptt: Array = g.cctv.ptt
	var ptt_hit := Control.new()
	ptt_hit.position = Vector2(ptt[0], ptt[1])
	ptt_hit.size = Vector2(ptt[2] - ptt[0] + 1, ptt[3] - ptt[1] + 1)
	ptt_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ptt_hit.gui_input.connect(_click_toggle)
	_page.add_child(ptt_hit)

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
	_menu.material = unshaded
	_page.add_child(_menu)
	_menu_list = VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation", 3)
	_menu_list.use_parent_material = true
	_menu.add_child(_menu_list)


func _click_toggle(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		toggle_menu()


## 填问题列表；给了 choices 就填这几个回答（prompt 用），点了发 chosen 而不是去问话。
func _fill_menu(choices: Array = []) -> void:
	for c in _menu_list.get_children():
		_menu_list.remove_child(c)
		c.queue_free()
	var items: Array = choices if not choices.is_empty() else visitor.get("answers", {}).keys()
	for q: String in items:
		var b := Button.new()
		b.text = q
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 15)
		b.use_parent_material = true
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.75, 0.73, 0.7))
		for st in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
			b.add_theme_color_override(st, Color.WHITE)
		for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		if choices.is_empty():
			b.pressed.connect(ask.bind(q))
		else:
			b.pressed.connect(func() -> void: chosen.emit(q))
		_menu_list.add_child(b)


func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
