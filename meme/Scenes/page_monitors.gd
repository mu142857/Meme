extends Node2D

## 第一页：两台显示器。左边监控屏（下边框里是对讲机、人脸识别读数、两个旋钮、归档键、封存键），
## 右边档案电脑和主机。图层由 美术/_工具/同步到工程.py 生成在 page_monitors.tscn 里。
##
## 深夜的光（Main 里的 CanvasModulate 把整个场景压暗）：
## - 两块屏幕、读数窗、指示灯、主机的数码管是自己发光的：不受压暗（unshaded）。
## - 屏幕外一圈微光（halo，叠加），再往外一盏 PointLight2D 照亮边框和墙，冷色，轻轻闪。
## - 档案电脑的界面（archive_ui.gd）也是屏幕上的东西，同样不受压暗。

const ArchiveUI := preload("res://Scenes/archive_ui.gd")
const GLOW: Texture2D = preload("res://Art/light/light_glow.png")
const FLICKER := 0.04

var archive: Control
var _lights: Array[PointLight2D] = []
var _t := 0.0


func _ready() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json"))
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
		_lights[i].energy = 0.75 * (1.0 + FLICKER * f)


## 人脸识别读数窗里的字，14 号字最多放 7 个。
func set_readout(text: String) -> void:
	$CCTV/Readout.text = text


func _unshade_children(node: Node) -> void:
	for c in node.get_children():
		if c is CanvasItem:
			(c as CanvasItem).use_parent_material = true
		_unshade_children(c)
