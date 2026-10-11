extends Node2D

## 第一页：两台显示器。左边监控屏（下边框里是对讲机、人脸识别读数、两个旋钮、归档键、封存键），
## 右边档案电脑和主机。图层由 美术/_工具/同步到工程.py 生成在 page_monitors.tscn 里。
##
## 深夜的光（Main 里的 CanvasModulate 把整个场景压暗）：
## - 两块屏幕、读数窗、指示灯、主机的数码管是自己发光的：不受压暗（unshaded）。
## - 屏幕外一圈微光（halo，叠加），再往外一盏 PointLight2D 照亮边框和墙，冷色，轻轻闪。
## - 档案电脑的界面（archive_ui.gd）也是屏幕上的东西，同样不受压暗。
##
## 下边框的两个判定键：
## - 归档键（绿）：按下去 → archive_pressed。键会陷下去一下再弹起。
## - 封存键（红蘑菇，扣着黄黑翻盖）：第一下掀盖（seal_opened），第二下按下去（seal_pressed）；
##   按完盖子自己合上。点键以外的地方，掀开的盖子不会自己合。
## keys_enabled = false 时两个键都点不动（开机、过场时）。
##
## 屏幕电源（set_power）：关着时两块屏幕是黑的，屏幕的光晕、照墙的灯、读数窗、指示灯、主机灯全灭，
## 房间只剩压暗后的样子。开机时 Main 让它忽开忽关闪几下再亮稳：闪的是显示器，不是整个画面。

const ArchiveUI := preload("res://Scenes/archive_ui.gd")
const GLOW: Texture2D = preload("res://Art/light/light_glow.png")
const FLICKER := 0.04

signal archive_pressed
signal seal_opened
signal seal_pressed

var archive: Control
var keys_enabled := true
var seal_open := false
var _lights: Array[PointLight2D] = []
var _halos: Array[Sprite2D] = []
var _power := 1.0
var _covers: Array[ColorRect] = []
var _g: Dictionary
var _t := 0.0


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

	_key_hit(g.cctv.archive_key, _press_archive)
	_key_hit(g.cctv.seal, _press_seal)

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for spec in [["cctv", g.cctv.screen, Color(0.55, 0.78, 0.82), 0.22],
			["archive", g.archive.screen, Color(0.62, 0.66, 1.0), 0.18]]:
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


func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		var f := sin(_t * 9.0 + i * 2.1) * 0.5 + sin(_t * 23.0 + i) * 0.3 + randf_range(-0.2, 0.2)
		_lights[i].energy = 0.75 * (1.0 + FLICKER * f) * _power


## 屏幕开关。关：两块屏幕盖上一层近黑（在外壳下面，圆角照旧由外壳盖住），所有自发光的东西都灭。
func set_power(on: bool) -> void:
	_power = 1.0 if on else 0.0
	if _covers.is_empty():
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for spec in [[$CCTV, _g.cctv.screen], [$Archive, _g.archive.screen]]:
			var c := ColorRect.new()
			var r: Array = spec[1]
			c.position = Vector2(r[0], r[1])
			c.size = Vector2(r[2], r[3])
			c.color = Color8(10, 10, 16)
			c.material = unshaded
			c.mouse_filter = Control.MOUSE_FILTER_STOP     # 屏幕黑着的时候点不了上面的东西
			spec[0].add_child(c)
			_covers.append(c)
	# 监控屏的黑幕放在外壳下面、画面上面；档案电脑的放在最上面（盖住档案界面和开始菜单）
	$CCTV.move_child(_covers[0], $CCTV/Frame.get_index())
	$Archive.move_child(_covers[1], -1)
	for c in _covers:
		c.visible = not on
	for h in _halos:
		h.visible = on
	for path in ["CCTV/Readout", "CCTV/DisplayOn", "CCTV/LampsOn", "Archive/LedPower", "PC/Leds", "PC/Display"]:
		(get_node(path) as CanvasItem).visible = on
	for l in _lights:
		l.energy = 0.75 * _power


## 人脸识别读数窗里的字，14 号字最多放 7 个。
func set_readout(text: String) -> void:
	$CCTV/Readout.text = text


func _key_hit(r: Array, action: Callable) -> void:
	var c := Control.new()
	c.position = Vector2(r[0], r[1])
	c.size = Vector2(r[2] - r[0] + 1, r[3] - r[1] + 1)
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and keys_enabled:
			c.accept_event()
			action.call())
	add_child(c)


func _press_archive() -> void:
	$CCTV/ArchiveDown.visible = true
	await get_tree().create_timer(0.18).timeout
	$CCTV/ArchiveDown.visible = false
	archive_pressed.emit()


func _press_seal() -> void:
	if not seal_open:
		seal_open = true
		$CCTV/SealOpen.visible = true
		seal_opened.emit()
		return
	$CCTV/SealOpen.visible = false
	$CCTV/SealDown.visible = true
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
