extends CanvasLayer

## 自动加载「Settings」：音量、画质，以及改它们的菜单。照搬《不散》的 Shared/settings.gd，去掉了语言（这个游戏只有中文）。
## 右上角一个齿轮（或按 Esc）打开：
##   音乐、音效   各十格（0 = 关）：点或拖这条格子，亮着时也可以按左右键
##   画质         极简 / 流畅 / 清晰（清晰原来叫标准）。**手机默认极简，电脑默认流畅**（作者 2026-10-13：视频火了涌进来很多人，
##                评论里说卡，再来一档更低的当默认，音乐不要也行）。存在 settings.cfg 的 quality 里；
##                以前只有 smooth 一个开关：选过清晰的还是清晰，其余的按新的默认。
##                极简：在流畅的基础上，只按游戏原尺寸渲染（16:9 屏上 480×270，像素是流畅的四分之一），
##                不下载、不装背景音乐包（Shared/packs.gd 的 music.pck，9MB；音效照常），设置里写着「没有背景音乐」。
##                Settings.smooth 在极简和流畅时都是 true（烘焙灯光、30 帧、粒子减少都照旧），Settings.lite 只在极简时是 true。
##                流畅：网页外壳（bilibili/shell.html）只按游戏尺寸的 2 倍渲染（16:9 屏上 960×540），
##                不按手机的满分辨率（约 2400×1080，像素多 5 倍）；像素字 14 号放大 2 倍还是清楚的。
##                清晰：按屏幕的真实分辨率，网页上还要下载高清梗图（Shared/packs.gd，第一次选时下载）。切换马上生效（Godot 每帧都读 devicePixelRatio）。
##                流畅模式还把两页的 2D 灯关掉，换成烘焙好的亮度（Shared/light_bake.gd，实测第二页帧时间少一半，样子几乎一样）；
##                这一条不在网页上也生效。帧数也锁在 30（SMOOTH_FPS），标准是 60。
##   继续         关掉菜单
##   返回主菜单   游戏里才有（can_return_to_title）：关掉菜单，发 to_title，Main 把开始菜单叫回来
##   作者主页     只在网页上有（以后接 Toy SDK）
##   版本号       只在网页上有，淡淡地写在最下面
## 菜单打开时整个游戏暂停（get_tree().paused）：监控画面、来访者、计时都停住；关掉时回到打开前的样子
## （在开始菜单上打开设置，关掉以后游戏还是停着的）。
## 切页途中、开场黑屏这些时候齿轮不出现（在 HIDE_GROUP 里的节点会把它藏起来），免得停在一半。
## 存在 user://settings.cfg，和存档分开，重开一局不会重置。
## 第 160 层：盖在画面、切页箭头、黑幕之上。

const PATH := "user://settings.cfg"
const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const FONT_SIZE := 14
const TEXT_COLOR := Color(0.72, 0.7, 0.68)
const LIT_COLOR := Color.WHITE
const ICON_COLOR := Color(0.9, 0.88, 0.85)      # 和切页箭头一样的米白
const SHADOW := Color(0, 0, 0, 0.6)
const BOX_COLOR := Color(0.094, 0.173, 0.141, 0.94)   # 黑板绿，和 CampusBg.PANEL 一套（原来是前作的深紫）
const BORDER_COLOR := Color(0.9, 0.88, 0.85, 0.4)
const DIM := 0.6
const FADE := 0.12
const ROW := 18.0
const PAD := Vector2(14, 8)
const BOX_WIDTH := 200.0
const LABEL_WIDTH := 48.0
const STEPS := 10
const DEFAULT_VOLUME := 8
const BUSES := {"music": &"Music", "sound": &"Sound"}
const NAMES := {"music": "音乐", "sound": "音效"}
const GEAR := [
	"....#....",
	".#.###.#.",
	"..#####..",
	".##...##.",
	"###...###",
	".##...##.",
	"..#####..",
	".#.###.#.",
	"....#....",
]
## 齿轮离右上角的距离。第一页它正好落在档案电脑标题栏的右端（那里原来是关闭键，已经去掉了）。
const GEAR_MARGIN := Vector2(10, 7)
const GEAR_HIT := 24.0                # 够手指点
const GEAR_IDLE := 0.55               # 平时半透明，悬停变亮，和切页箭头一样
const MAX_FPS := 60
const SMOOTH_FPS := 30          # 流畅模式：一秒 30 帧（作者 2026-10-12：手机上稳定 30 比忽高忽低的 60 顺，也省电）
                                # 背景音乐断音和帧数无关（网页版混音是音频线程发消息叫主线程做的），是主线程上某一下卡得比音频缓冲还久：
                                # 缓冲加大到 200ms 档（project.godot 的 audio/driver/output_latency.web，8192 帧 ≈ 171ms），
                                # 再把会卡的几处拆开（动画帧一帧载一张、切画质不整页重烘灯光、高清包下完不在流畅模式装）
const HIDE_GROUP: StringName = &"hides_settings"

signal to_title
signal smooth_changed   # 画质切了：两页的灯换成烘焙的 / 换回真灯（Shared/light_bake.gd）

var is_open := false
## 安全启动（shell.html：连着两次没进到开始菜单）：这次画质用极简、不装分包（Shared/packs.gd），坏数据不会把人永远卡死。
var safe := false
var can_return_to_title := false    # 一局开始以后 Main 设成 true，在开始菜单上时是 false
var _was_paused := false
var volume := {"music": DEFAULT_VOLUME, "sound": DEFAULT_VOLUME}
var smooth := true                  # 画质：极简、流畅时 true / 清晰 false
var lite := false                   # 画质：极简

var _screen := Vector2(480, 270)
var _gear: Control
var _gear_lit := false
var _root: Control
var _box: PanelContainer
var _content: VBoxContainer
var _tween: Tween


## 十格音量条：点或拖动来设，亮着时按左右键。
class VolumeBar extends Control:
	signal changed(step: int)

	const CELL := Vector2(7, 7)
	const GAP := 2.0

	var step := 0

	func _init(value: int) -> void:
		step = value
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(STEPS * (CELL.x + GAP) - GAP, ROW)
		mouse_entered.connect(grab_focus)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		var mm := event as InputEventMouseMotion
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_set_step(_step_at(mb.position.x))
		elif mm != null and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_set_step(_step_at(mm.position.x))
		elif event.is_action_pressed(&"ui_left", true):
			_set_step(step - 1)
		elif event.is_action_pressed(&"ui_right", true):
			_set_step(step + 1)
		else:
			return
		accept_event()

	# 每格过一半才变，所以最左边是 0。
	func _step_at(x: float) -> int:
		return clampi(floori((x + CELL.x * 0.5) / (CELL.x + GAP)), 0, STEPS)

	func _set_step(value: int) -> void:
		value = clampi(value, 0, STEPS)
		if value == step:
			return
		step = value
		queue_redraw()
		changed.emit(step)

	func _draw() -> void:
		var on := LIT_COLOR if has_focus() else TEXT_COLOR
		var y := floorf((size.y - CELL.y) * 0.5)
		for i in STEPS:
			draw_rect(Rect2(Vector2(i * (CELL.x + GAP), y), CELL),
				on if i < step else Color(TEXT_COLOR, 0.22))


func _ready() -> void:
	layer = 160
	process_mode = Node.PROCESS_MODE_ALWAYS   # 别的都暂停时，菜单还要能动
	SaveMigrate.run()                          # 1.0 存在旧目录 meme_bilibili 的存档并进来（第一个自动加载，在读设置、成就、存档之前）
	Diag.start(self)                           # 网页上每秒把「在干什么」推给网页壳的诊断记录（Shared/diag.gd）
	_screen = Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width", 480),
		ProjectSettings.get_setting("display/window/size/viewport_height", 270))
	Engine.max_fps = MAX_FPS
	safe = OS.has_feature("web") and str(JavaScriptBridge.eval("window.memeSafe ? 'y' : 'n'", true)) == "y"
	_load()
	for key in BUSES:
		_apply_volume(key)
	_apply_smooth()
	_build_gear()
	_build_panel()


func _process(_delta: float) -> void:
	var show := not is_open and can_open()
	if _gear.visible != show:
		_gear.visible = show
		_gear_lit = false
		_gear.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if is_open:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif is_open and get_viewport().gui_get_focus_owner() == null \
			and (event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up")):
		var first := _first_focusable(_content)
		if first != null:
			first.grab_focus()
		get_viewport().set_input_as_handled()


func can_open() -> bool:
	return not get_tree().has_group(HIDE_GROUP)


func open() -> void:
	if is_open or not can_open():
		return
	is_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	get_viewport().gui_release_focus()
	_show_main()
	_root.visible = true
	_fade(1.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	get_viewport().gui_release_focus()
	get_tree().paused = _was_paused
	_fade(0.0)


## 网页上的版本号（以后由 shell.html 写进 window.memeVersion）。
func version() -> String:
	if not OS.has_feature("web"):
		return ""
	var v := str(JavaScriptBridge.eval("window.memeVersion || ''", true))
	return "" if v.begins_with("__") else v


# ---------------------------------------------------------------------------
# 菜单
# ---------------------------------------------------------------------------

func _show_main() -> void:
	_clear()
	var title := _label("设置")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(title)
	_content.add_child(_gap(2.0))
	for key: String in BUSES:
		_add_row(NAMES[key], _volume_bar(key))
	_add_row("画质", _quality_toggle())
	if _phone():                               # 手机上的清晰只提高分辨率、不装高清包（Shared/packs.gd 的 hd_wanted）
		var hd_tip := _label("清晰：手机上不加载高清图，省内存")
		hd_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hd_tip.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.7))
		_content.add_child(hd_tip)
	if lite or _music_note != "":
		var note := _label(_music_note if _music_note != "" else "极简模式没有背景音乐")
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.7))
		_content.add_child(note)
	_hd_label = null
	if not smooth and not Packs.hd_ok() or _hd_note != "":       # 清晰模式的高清图：下载进度 / 下好了 / 失败
		_hd_label = _label(_hd_text())
		_hd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hd_label.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.7))
		_content.add_child(_hd_label)
		if not Packs.hd_progress.is_connected(_on_hd_progress):
			Packs.hd_progress.connect(_on_hd_progress)
			Packs.hd_ready.connect(_on_hd_ready)
	_content.add_child(_gap(6.0))
	_content.add_child(_button("继续", close))
	_content.add_child(_button("排行榜", func() -> void:      # 盖在设置上面（Scenes/leaderboard_page.gd），关掉回到设置
		var page := LeaderboardPage.new()
		get_tree().root.add_child(page)
		page.open()))
	if can_return_to_title:
		_content.add_child(_button("返回主菜单", func() -> void:
			close()
			to_title.emit()))
	var build := version()
	if not build.is_empty():
		var line := _label(build)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.45))
		_content.add_child(line)
	_fit()


func _volume_bar(key: String) -> VolumeBar:
	var bar := VolumeBar.new(volume[key])
	bar.changed.connect(_on_volume.bind(key))
	return bar


func _on_volume(step: int, key: String) -> void:
	volume[key] = step
	_apply_volume(key)
	if BUSES[key] == Sfx.BUS:
		Sfx.play(self, &"click")   # 听一下现在音效多大
	_save()


var _hd_label: Label
var _music_note := ""     # 切极简 / 切出极简时背景音乐那一句
var _hd_note := ""        # 高清图下好了 / 失败了的那一句（下一次打开设置还显示一次）


func _hd_text() -> String:
	if Packs.hd_downloading:
		var b := Packs.hd_bytes()
		return "正在下载高清图 %.1f / %.1f MB" % [b.x / 1048576.0, b.y / 1048576.0]
	if _hd_note != "":
		return _hd_note
	return "清晰模式要下载高清图（%.1f MB）" % Packs.hd_mb()


func _on_hd_progress(_done: int, _total: int) -> void:
	if _hd_label != null and is_instance_valid(_hd_label):
		_hd_label.text = _hd_text()


func _on_hd_ready() -> void:
	if Packs.hd_loaded:
		_hd_note = "高清图下好了，下一张图起变清晰。"
	elif Packs.hd_downloaded:
		_hd_note = "高清图下好了，换成「清晰」时用上。"
	else:
		_hd_note = "高清图没下载成功，再点一次「清晰」重试。"
	if is_open:
		_show_main()


## 画质：两个字按钮「极简」「流畅」「清晰」，选中的亮着。选「清晰」时，网页上要先下载高清梗图（Shared/packs.gd）。
## 从极简换出去：背景音乐包开始下载（下好了才响）；换成极简：已经装上的音乐这次还在，下次打开游戏才没有。
func _quality_toggle() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for opt: Array in [["极简", "lite"], ["流畅", "smooth"], ["清晰", "hd"]]:
		var b := Button.new()
		b.text = opt[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", FONT_SIZE)
		var on: bool = quality() == opt[1]
		b.add_theme_color_override("font_color", LIT_COLOR if on else Color(TEXT_COLOR, 0.45))
		b.add_theme_color_override("font_hover_color", LIT_COLOR)
		b.add_theme_color_override("font_focus_color", LIT_COLOR)
		for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var q: String = opt[1]
		b.pressed.connect(func() -> void:
			Sfx.play(self, &"click")
			if q == quality():
				return
			if q == "hd":
				_hd_note = ""
				Packs.want_hd()                    # 已经有了就什么都不做；没有就开始下（失败了再点一次就重试）
			elif not smooth and Packs.hd_loaded:
				_hd_note = "高清图已经装上了，下次打开游戏才换回小图。"
			if q == "lite":
				_music_note = "下次打开游戏才关音乐" if Packs.music_loaded and Packs.music_split() else ""
			elif lite:
				_music_note = "" if Packs.want_music() else "正在下载背景音乐……"
			_set_quality(q)
			_apply_smooth()
			_save()
			_show_main())
		row.add_child(b)
	return row


## "lite" 极简 / "smooth" 流畅 / "hd" 清晰
func quality() -> String:
	return "lite" if lite else ("smooth" if smooth else "hd")


func _set_quality(q: String) -> void:
	lite = q == "lite"
	smooth = q != "hd"


func _apply_smooth() -> void:
	Engine.max_fps = SMOOTH_FPS if smooth else MAX_FPS
	smooth_changed.emit()
	if OS.has_feature("web"):     # 引擎每帧都读 devicePixelRatio，马上生效（bilibili/shell.html）
		# 网页上 Engine.max_fps 是在主线程上空转等（emscripten 单线程的 sleep 是忙等），改成网页壳隔帧调 requestAnimationFrame
		Engine.max_fps = 0
		JavaScriptBridge.eval("window.memeSmooth = %s; window.memeLite = %s; window.memeFps = %d;"
				% ["true" if smooth else "false", "true" if lite else "false", SMOOTH_FPS if smooth else MAX_FPS], true)


## 网页上、内存小的设备（navigator.deviceMemory ≤ 4，bilibili/shell.html 的 window.memeLowMem）：第一次打开默认极简（1.7）。
func _low_mem() -> bool:
	return OS.has_feature("web") and str(JavaScriptBridge.eval("window.memeLowMem ? 'y' : 'n'", true)) == "y"


## 网页上、在手机里（bilibili/shell.html 按 UA 判断的 window.memePhone）。
func _phone() -> bool:
	return OS.has_feature("web") and str(JavaScriptBridge.eval("window.memePhone ? 'y' : 'n'", true)) == "y"


func _apply_volume(key: String) -> void:
	var bus := AudioServer.get_bus_index(BUSES[key])
	if bus < 0:
		return
	var step: int = volume[key]
	AudioServer.set_bus_mute(bus, step == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(step / float(STEPS)))


# ---------------------------------------------------------------------------
# 搭界面
# ---------------------------------------------------------------------------

func _build_gear() -> void:
	_gear = Control.new()
	_gear.size = Vector2(GEAR_HIT, GEAR_HIT)
	var icon := Vector2(GEAR[0].length(), GEAR.size())
	var centre := Vector2(_screen.x - GEAR_MARGIN.x - icon.x * 0.5, GEAR_MARGIN.y + icon.y * 0.5)
	_gear.position = (centre - _gear.size * 0.5).floor().max(Vector2.ZERO)
	_gear.mouse_filter = Control.MOUSE_FILTER_STOP
	_gear.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_gear.mouse_entered.connect(func() -> void:
		_gear_lit = true
		_gear.queue_redraw())
	_gear.mouse_exited.connect(func() -> void:
		_gear_lit = false
		_gear.queue_redraw())
	_gear.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_gear.accept_event()
			Sfx.play(self, &"click")
			open())
	# 逐像素画，带 1 像素投影，亮的背景上也看得清。
	_gear.draw.connect(func() -> void:
		var at := ((_gear.size - icon) * 0.5).floor()
		var color := Color(ICON_COLOR, 1.0 if _gear_lit else GEAR_IDLE)
		for pass_color: Color in [SHADOW, color]:
			var shift := Vector2.ONE if pass_color == SHADOW else Vector2.ZERO
			for y in GEAR.size():
				for x in GEAR[y].length():
					if GEAR[y][x] == "#":
						_gear.draw_rect(Rect2(at + shift + Vector2(x, y), Vector2.ONE), pass_color))
	add_child(_gear)


func _build_panel() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	_root.modulate.a = 0.0
	add_child(_root)

	# 压暗画面，并接住框外的每一次点击：点框外就关掉菜单。
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.03, DIM)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			dim.accept_event()
			close())
	_root.add_child(dim)

	var style := StyleBoxFlat.new()
	style.bg_color = BOX_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(1)
	style.content_margin_left = PAD.x
	style.content_margin_right = PAD.x
	style.content_margin_top = PAD.y
	style.content_margin_bottom = PAD.y
	style.anti_aliasing = false   # 1 像素的边落在整像素上
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", style)
	_box.custom_minimum_size.x = BOX_WIDTH
	_box.mouse_filter = Control.MOUSE_FILTER_STOP   # 点框里面不会关
	_root.add_child(_box)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 0)
	_box.add_child(_content)


func _clear() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


# 框按内容收缩，放在屏幕正中。
func _fit() -> void:
	_box.reset_size()
	_box.position = ((_screen - _box.get_combined_minimum_size()) * 0.5).floor()


func _add_row(setting: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var label := _label(setting)
	label.custom_minimum_size = Vector2(LABEL_WIDTH, ROW)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	_content.add_child(row)


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# 平的文字按钮，悬停或聚焦时变亮。
func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(0, ROW)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.add_theme_color_override(&"font_color", TEXT_COLOR)
	for state in [&"font_focus_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color"]:
		button.add_theme_color_override(state, LIT_COLOR)
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	button.pressed.connect(func() -> void: Sfx.play(self, &"click"))
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	return button


func _first_focusable(node: Node) -> Control:
	for child in node.get_children():
		var control := child as Control
		if control != null and control.focus_mode != Control.FOCUS_NONE and control.visible:
			return control
		var inner := _first_focusable(child)
		if inner != null:
			return inner
	return null


func _fade(to: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_root.visible = true
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", to, FADE)
	if to <= 0.0:
		_tween.tween_callback(func() -> void: _root.visible = false)


# ---------------------------------------------------------------------------
# 跨局保存
# ---------------------------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)   # 第一次还没有文件：下面全用默认值
	for key: String in BUSES:
		volume[key] = clampi(int(cfg.get_value("settings", key, DEFAULT_VOLUME)), 0, STEPS)
	var q := str(cfg.get_value("settings", "quality", ""))
	if not q in ["lite", "smooth", "hd"]:      # 2.7 以前只存了 smooth：选过清晰的留着，其余的用新的默认
		q = "hd" if not bool(cfg.get_value("settings", "smooth", true)) else ("lite" if _phone() or _low_mem() else "smooth")
	if safe:                                   # 安全启动：这次用极简（不存，下次正常启动还是玩家选的）
		q = "lite"
	elif OS.has_feature("web") and q != "lite" and str(JavaScriptBridge.eval("window.memeGlLost ? 'y' : 'n'", true)) == "y":
		# 上次画面（WebGL）丢了（bilibili/shell.html 的诊断记录）：降一档并存下来。玩家 v1.4 的记录里丢画面的都是清晰画质，
		# 模拟手机上清晰比极简多占约 225MB（Toy 手册第八节「玩着玩着黑屏」）。设置里能改回来。
		var down := "smooth" if q == "hd" else "lite"
		JavaScriptBridge.eval("window.memeDiag && memeDiag.downgraded(%s)" % JSON.stringify("这次自动换成了低一档的画质（%s → %s），设置里能改回来。" % [
				{"hd": "清晰", "smooth": "流畅"}[q], {"smooth": "流畅", "lite": "极简"}[down]]), true)
		q = down
		cfg.set_value("settings", "quality", q)
		cfg.save(PATH)
	_set_quality(q)


func _save() -> void:
	var cfg := ConfigFile.new()
	for key: String in BUSES:
		cfg.set_value("settings", key, volume[key])
	cfg.set_value("settings", "smooth", smooth)
	cfg.set_value("settings", "quality", quality())
	var err := cfg.save(PATH)
	if err != OK:
		push_warning("Settings: 存不了 (%s)" % error_string(err))
