extends Node2D

## 第一页：两台显示器。左边监控屏（下边框从左到右：对讲机、归档键、人脸识别读数、两个旋钮、封存键；
## 校园版把归档键挪到了读数窗左边，和封存键分开，免得按错），
## 右边档案电脑和主机。图层由 美术/_工具/同步到工程.py 生成在 page_monitors.tscn 里。
##
## 深夜的光（Main 里的 CanvasModulate 把整个场景压暗）：
## - 两块屏幕、读数窗、指示灯、主机的数码管是自己发光的：不受压暗（unshaded）。
## - 屏幕外一圈微光（halo，叠加），再往外一盏 PointLight2D 照亮边框和墙，冷色，轻轻闪。
## - 档案电脑的界面（archive_ui.gd）也是屏幕上的东西，同样不受压暗。
## - 档案屏最上面盖一层显示器玻璃（Shared/screen_glass.gdshader，和商店页同一个）：扫描线、噪点、滚动亮带、
##   四角压暗、反光。高清的同学照片贴在像素界面上太干净，有了这层才像在老电脑屏幕上。
##   后来挂到档案屏上的东西（关注卡这些）也压在玻璃下面，只有黑幕在玻璃上面（_glass_on_top）。
##
## 下边框的两个判定键：
## - 归档键（绿）：按下去 → archive_pressed。键会陷下去一下再弹起。
## - 封存键（红蘑菇，扣着黄黑翻盖）：第一下掀盖（seal_opened），第二下按下去（seal_pressed）；
##   按完盖子自己合上。点键以外的地方，掀开的盖子不会自己合。
## keys_enabled = false 时两个键都点不动（开机、过场时）。
##
## 屏幕电源：关着时屏幕是黑的，它的光晕、照墙的灯、指示灯也灭，房间只剩压暗后的样子。
## - set_power：两台一起开关。set_screen_power(0 监控屏 / 1 档案电脑和主机, on, fade)：单开一台，fade 秒淡入。
## - show_screen：只掀开 / 盖上屏幕上的黑幕，灯不动。开机时监控屏忽亮忽灭就用它：闪的只是那一小块屏，
##   不是整个画面，也不是整间屋的光。

const ArchiveUI := preload("res://Scenes/archive_ui.gd")
const GLOW: Texture2D = preload("res://Art/light/light_glow.png")
const GLASS: Shader = preload("res://Shared/screen_glass.gdshader")
const FLICKER := 0.04

signal archive_pressed
signal seal_opened
signal seal_pressed
signal cover_clicked     # 点了扣在键上的关注罩

var archive: Control
var keys_enabled := true
var seal_open := false
var _lights: Array[PointLight2D] = []
var _halos: Array[Sprite2D] = []
var _power := [1.0, 1.0]     # 两盏照墙灯各自的亮度系数（监控屏、档案电脑）
var _halo_alpha: Array[float] = []
var _covers: Array[ColorRect] = []
var _g: Dictionary
var _t := 0.0
var _bake := LightBake.new()      # 流畅模式：灯关掉，亮度烘焙到东西身上（Shared/light_bake.gd）
var _baked := false
var _relight_queued := false
var _bake_dirty := true             # 加了新东西、要整页重烘
var _glass: Array[CanvasItem] = []   # 档案屏的玻璃：[先复制一遍屏幕, 玻璃]


func _ready() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json"))
	_g = g
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for path in ["CCTV/ScreenOff", "CCTV/DisplayOn", "CCTV/LampsOn", "CCTV/Readout", "Archive/Screen",
			"Archive/LedPower", "Archive/LedDisk", "PC/Leds", "PC/Display"]:
		(get_node(path) as CanvasItem).material = unshaded

	archive = ArchiveUI.new()
	archive.position = Vector2(g.archive.screen[0], g.archive.screen[1])
	archive.material = unshaded
	$Archive.add_child(archive)
	_unshade_children(archive)
	var sr: Array = g.archive.screen
	# 监控滤镜也读屏幕，一帧只自动复制一次（在画档案界面之前）：不强制再复制，玻璃读到的是没有界面的旧画面。
	# 只复制档案屏那一块（COPY_MODE_RECT）实测不行（兼容渲染器里还是旧画面），只能整屏复制；
	# 流畅 960×540、极简 480×270，整屏复制一次很便宜。
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	var glass := ColorRect.new()
	glass.position = Vector2(sr[0], sr[1])
	glass.size = Vector2(sr[2], sr[3])
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.material = ShaderMaterial.new()
	(glass.material as ShaderMaterial).shader = GLASS
	(glass.material as ShaderMaterial).set_shader_parameter("lines", sr[3] * 0.5)   # 两像素一条
	_glass = [copy, glass]
	for n in _glass:
		$Archive.add_child(n)
	$Archive.child_entered_tree.connect(func(_n: Node) -> void: _glass_on_top.call_deferred())

	_key_hit(g.cctv.archive_key, _press_archive)
	_key_hit(g.cctv.seal, _press_seal)

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for spec in [["cctv", g.cctv.screen, Color(0.7, 0.82, 0.86), 0.22],
			["archive", g.archive.screen, Color(0.72, 0.86, 0.8), 0.18]]:
		var r: Array = spec[1]
		var halo := Sprite2D.new()
		halo.texture = load("res://Art/light/halo_%s.png" % spec[0])
		halo.centered = false
		halo.position = Vector2(r[0] - 10, r[1] - 10)
		halo.material = add
		halo.modulate = Color(spec[2], spec[3])
		add_child(halo)
		_halos.append(halo)
		var light := PointLight2D.new()
		light.texture = GLOW
		light.position = Vector2(r[0] + r[2] * 0.5, r[1] + r[3] * 0.5)
		light.scale = Vector2(r[2], r[3]) * 1.9 / 128.0
		light.color = spec[2]
		light.energy = 0.75
		add_child(light)
		_lights.append(light)
	Settings.smooth_changed.connect(_queue_relight)
	get_tree().node_added.connect(_on_node_added)
	_queue_relight()


func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		var f := sin(_t * 9.0 + i * 2.1) * 0.5 + sin(_t * 23.0 + i) * 0.3 + randf_range(-0.2, 0.2)
		_lights[i].energy = 0.75 * (1.0 + FLICKER * f) * _power[i]
	if _baked and visible:
		_bake.apply()                  # 烘焙的亮度跟着灯一起闪


## 流畅模式（Settings.smooth）：灯藏起来，按灯的位置把亮度烘焙到每样东西上；标准模式：还原，真灯照。
## 页面重新露出来、加了新东西（关注罩、盖板……）时再烘一遍，免得新东西不亮。
func _relight() -> void:
	_relight_queued = false
	_baked = Settings.smooth and not _lights.is_empty()
	for l in _lights:
		l.visible = not _baked
	if _baked:
		if _bake_dirty or not _bake.is_baked():
			_bake.bake(self, _lights)
			_bake_dirty = false
		_bake.apply()
	else:
		_bake.clear()


func _queue_relight() -> void:
	if not _relight_queued:
		_relight_queued = true
		_relight.call_deferred()


func _on_node_added(n: Node) -> void:
	if n is CanvasItem and is_ancestor_of(n) and not LightBake._unshaded(n):   # 自己发光的（问话按钮、屏幕里的字）不吃灯，不用重烘
		_bake_dirty = true
		if _baked:
			_queue_relight()


## 屏幕开关。关：两块屏幕盖上一层近黑（在外壳下面，圆角照旧由外壳盖住），所有自发光的东西都灭。
func set_power(on: bool) -> void:
	set_screen_power(0, on)
	set_screen_power(1, on)


## 单开 / 单关一台：0 监控屏（连读数窗、下边框的灯），1 档案电脑（连主机的灯和数码管）。fade > 0 时屏幕和光淡入。
func set_screen_power(i: int, on: bool, fade := 0.0) -> void:
	_make_covers()
	for path in [["CCTV/Readout", "CCTV/DisplayOn", "CCTV/LampsOn"], ["Archive/LedPower", "PC/Leds", "PC/Display"]][i]:
		(get_node(path) as CanvasItem).visible = on
	var c := _covers[i]
	var h := _halos[i]
	if not on or fade <= 0.0:
		c.visible = not on
		c.modulate.a = 1.0
		h.visible = on
		h.modulate.a = _halo_alpha[i]
		_power[i] = 1.0 if on else 0.0
		_lights[i].energy = 0.75 * _power[i]
		return
	h.visible = true
	h.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 0.0, fade)       # 黑幕已经掀开了（show_screen）就只是光起来
	tw.tween_property(h, "modulate:a", _halo_alpha[i], fade)
	tw.tween_method(func(v: float) -> void: _power[i] = v, 0.0, 1.0, fade)
	tw.chain().tween_callback(func() -> void:
		c.visible = false
		c.modulate.a = 1.0)


## 只掀开 / 盖上屏幕上的黑幕（屏幕忽亮忽灭用），灯和光晕不动。
func show_screen(i: int, on: bool) -> void:
	_make_covers()
	_covers[i].visible = not on


func _make_covers() -> void:
	if not _covers.is_empty():
		return
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for spec in [[$CCTV, _g.cctv.screen], [$Archive, _g.archive.screen]]:
		var c := ColorRect.new()
		var r: Array = spec[1]
		c.position = Vector2(r[0], r[1])
		c.size = Vector2(r[2], r[3])
		c.color = Color8(0, 0, 0)
		c.material = unshaded
		c.mouse_filter = Control.MOUSE_FILTER_STOP     # 屏幕黑着的时候点不了上面的东西
		c.visible = false
		spec[0].add_child(c)
		_covers.append(c)
	# 监控屏的黑幕放在外壳下面、画面上面；档案电脑的放在最上面（盖住档案界面和开始菜单）
	$CCTV.move_child(_covers[0], $CCTV/Frame.get_index())
	_glass_on_top()
	for h in _halos:
		_halo_alpha.append(h.modulate.a)


## 档案屏从上往下：黑幕、玻璃、其余（档案界面、后来挂上的卡片）。有东西新挂上来就重排一次。
func _glass_on_top() -> void:
	for n in _glass:
		$Archive.move_child(n, -1)
	if _covers.size() > 1:
		$Archive.move_child(_covers[1], -1)


## 关注罩（第二晚木木扣上来的）：透明亚克力罩住归档键和封存键，扣着的时候两个键都按不了，点罩子 → cover_clicked。
## 扣上、掀开都有一小段动画（从上面落下 / 往上抬走）。
var _cover: Node2D


func set_cover(on: bool) -> void:
	if _cover == null:
		_cover = Node2D.new()
		var spr := Sprite2D.new()
		spr.texture = load("res://Art/cctv/monitor_follow_cover.png")
		spr.centered = false
		_cover.add_child(spr)
		var plate := Label.new()
		plate.text = "关注"
		plate.position = Vector2(22, 26)
		plate.size = Vector2(18, 8)
		plate.add_theme_font_override("font", preload("res://Shared/PixelFont.ttf"))
		plate.add_theme_font_size_override("font_size", 14)
		plate.add_theme_color_override("font_color", Color8(92, 70, 64))
		plate.scale = Vector2(0.5, 0.5)       # 铭牌很小：半号字只当装饰
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cover.add_child(plate)
		var hit := Control.new()
		hit.size = spr.texture.get_size()
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				hit.accept_event()
				Sfx.play(self, &"cover_tap")
				cover_clicked.emit())
		_cover.add_child(hit)
		_cover.visible = false
		add_child(_cover)
	move_child(_cover, -1)
	var down := Vector2(201, 228)
	var up := down - Vector2(0, 40)
	var tw := create_tween()
	if on:
		keys_enabled = false
		close_seal()
		_cover.position = up
		_cover.modulate.a = 0.0
		_cover.visible = true
		Sfx.play(self, &"cover_drop")
		tw.set_parallel()
		tw.tween_property(_cover, "position", down, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cover, "modulate:a", 1.0, 0.15)
	else:
		Sfx.play(self, &"cover_lift")
		tw.set_parallel()
		tw.tween_property(_cover, "position", up, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(_cover, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(func() -> void:
			_cover.visible = false
			keys_enabled = true)


## 老电视关机（约 0.9 秒，可以 await）：两块屏幕的画面上下往中间压成一条亮线，亮线再往中间缩成一个点，
## 点闪一下灭掉；最后 set_power(false)。只动这两块屏幕。
func crt_off() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var parts := []
	for spec in [[$CCTV, _g.cctv.screen], [$Archive, _g.archive.screen]]:
		var r: Array = spec[1]
		var rect := Rect2(r[0], r[1], r[2], r[3])
		var host := Control.new()                 # 两块黑板从上下合拢，中间留一条白线
		host.position = rect.position
		host.size = rect.size
		host.clip_contents = true
		host.material = unshaded
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spec[0].add_child(host)
		var top := ColorRect.new()
		var bot := ColorRect.new()
		var line := ColorRect.new()
		for c in [top, bot, line]:
			c.use_parent_material = true
			host.add_child(c)
		top.color = Color8(0, 0, 0)
		bot.color = Color8(0, 0, 0)
		line.color = Color8(236, 240, 250)
		top.size = Vector2(rect.size.x, 0)
		bot.size = Vector2(rect.size.x, 0)
		bot.position.y = rect.size.y
		line.size = Vector2(rect.size.x, 2)
		line.position = Vector2(0, rect.size.y * 0.5 - 1)
		line.modulate.a = 0.0
		parts.append([host, top, bot, line, rect.size])
	var tw := create_tween().set_parallel()
	for p in parts:
		var s: Vector2 = p[4]
		tw.tween_property(p[1], "size:y", s.y * 0.5 - 1, 0.28).set_ease(Tween.EASE_IN)
		tw.tween_property(p[2], "size:y", s.y * 0.5 - 1, 0.28).set_ease(Tween.EASE_IN)
		tw.tween_property(p[2], "position:y", s.y * 0.5 + 1, 0.28).set_ease(Tween.EASE_IN)
		tw.tween_property(p[3], "modulate:a", 1.0, 0.2)
	await tw.finished
	for p in parts:                                # 亮线下面整块变黑，亮线往中间缩成点
		p[1].size.y = p[4].y
	var tw2 := create_tween().set_parallel()
	for p in parts:
		var s: Vector2 = p[4]
		tw2.tween_property(p[3], "size:x", 4.0, 0.25).set_ease(Tween.EASE_IN)
		tw2.tween_property(p[3], "position:x", s.x * 0.5 - 2, 0.25).set_ease(Tween.EASE_IN)
	await tw2.finished
	var tw3 := create_tween().set_parallel()
	for p in parts:
		tw3.tween_property(p[3], "modulate:a", 0.0, 0.25)
	await tw3.finished
	set_power(false)
	for p in parts:
		p[0].queue_free()


## 人脸识别读数窗里的字，14 号字最多放 7 个。
func set_readout(text: String) -> void:
	_readout_latest = text
	if not _readout_hold:
		$CCTV/Readout.text = text


## 返回主菜单时按住读数窗：一直写 shown（「待机中」）；这期间识别还在后台走（计时器不受暂停影响），
## 写进来的字先记着，放开时显示最新的那句。
var _readout_hold := false
var _readout_latest := ""


func hold_readout(on: bool, shown := "") -> void:
	if on and not _readout_hold:
		_readout_latest = $CCTV/Readout.text
	_readout_hold = on
	$CCTV/Readout.text = shown if on else _readout_latest


## 键的点击范围比画出来的键大一圈（KEY_PAD），手机上好按。校园版两个键已经拉开（绿键在读数窗左边，
## 美术/_工具/拉开判定键.py），放大一圈也碰不到对讲键和屏幕。
const KEY_PAD := 3


func _key_hit(r: Array, action: Callable) -> void:
	var c := Control.new()
	c.position = Vector2(r[0] - KEY_PAD, r[1] - KEY_PAD)
	c.size = Vector2(r[2] - r[0] + 1 + KEY_PAD * 2, r[3] - r[1] + 1 + KEY_PAD * 2)
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and keys_enabled:
			c.accept_event()
			action.call())
	add_child(c)


func _press_archive() -> void:
	Sfx.play(self, &"key")
	$CCTV/ArchiveDown.visible = true
	await get_tree().create_timer(0.18).timeout
	$CCTV/ArchiveDown.visible = false
	archive_pressed.emit()


func _press_seal() -> void:
	if not seal_open:
		seal_open = true
		Sfx.play(self, &"cover_open")
		$CCTV/SealOpen.visible = true
		seal_opened.emit()
		return
	$CCTV/SealOpen.visible = false
	$CCTV/SealDown.visible = true
	Sfx.play(self, &"seal_key")
	seal_pressed.emit()
	await get_tree().create_timer(0.4).timeout
	$CCTV/SealDown.visible = false
	seal_open = false


## 把掀开的封存盖合上（比如教学关里还不让封存的时候）。
func close_seal() -> void:
	seal_open = false
	$CCTV/SealOpen.visible = false


func _unshade_children(node: Node) -> void:
	for c in node.get_children():
		if c is CanvasItem:
			(c as CanvasItem).use_parent_material = true
		_unshade_children(c)
