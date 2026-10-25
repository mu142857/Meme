class_name LightBake
extends RefCounted

## 流畅模式的灯：2D 灯（PointLight2D）在网页的兼容渲染器里很贵（实测第二页两盏灯占了将近一半的帧时间），
## 流畅模式下把灯关掉，改成「烘焙」：每样东西按它在灯里的位置算出被照亮多少，写进它的 self_modulate。
## 灯照到的程度 L = 灯色 × 能量 × 灯贴图在那一点的透明度（白色、往外渐淡），几盏灯加起来。
## 真灯是加在房间暗度（CanvasModulate）上的：成色 = 原色 ×（暗度 + L），所以烘焙的倍数是 1 + L / 暗度。
## 一样东西整块用一个亮度（它看得见的部分平均下来；看不出灯在它身上的渐变，换来几乎零开销）。
## 用法：bake(页面, 灯) 算一遍，记下每样东西对每盏灯的系数；之后灯的能量变了（闪烁、开关）只要 apply(能量)。
## self_modulate 只有这里用（悬停变亮用的是 modulate），关掉流畅模式时 clear 把它们还原成白色。

## 房间平时的暗度（main.tscn 里 Night 的颜色，Main.NIGHT_COLOR）。关灯、开灯的过渡里两页的灯都是关着的，不用跟着变。
const AMBIENT := Color(0.3, 0.31, 0.38)

var _items: Array = []        # [CanvasItem, PackedFloat32Array 每盏灯的系数]
var _lights: Array = []
var _images := {}             # 只留灯的贴图（小，下次烘还要用）；别的贴图烘完就放掉
static var _grids = null       # Data/alpha_grid.json：像素图 8×8 的不透明格子（美术/_工具/预算图.gd 预先算的）


## 烘过、结果还在（切回流畅时直接 apply，不用整页再算一遍）。
func is_baked() -> bool:
	return not _items.is_empty()


## 算一遍：page 下面每样会被灯照的东西（不发光的、light_mask 对得上的），对每盏灯记一个系数。
func bake(page: Node, lights: Array) -> void:
	_lights = lights
	_items.clear()
	for n in page.find_children("*", "CanvasItem", true, false):
		var ci := n as CanvasItem
		if ci is PointLight2D or _unshaded(ci):
			continue
		var pts := _samples(ci)
		var k := PackedFloat32Array()
		var any := false
		for l: PointLight2D in lights:
			var v := 0.0
			if l.range_item_cull_mask & ci.light_mask != 0 and not pts.is_empty():
				for at: Vector2 in pts:
					v += _alpha(l, at)
				v /= pts.size()
			k.append(v)
			any = any or v > 0.0
		if any:
			_items.append([ci, k])
		else:
			ci.self_modulate = Color.WHITE
	var keep := {}                                       # 读回来的物件贴图放掉（以前一直抓着，约 8MB）
	for l: PointLight2D in lights:
		if l.texture != null and _images.has(l.texture):
			keep[l.texture] = _images[l.texture]
	_images = keep


## 灯的能量（和颜色）现在是多少，写进每样东西的 self_modulate。energies 不传就用灯自己的 energy。
func apply(energies := PackedFloat32Array()) -> void:
	for it: Array in _items:
		if not is_instance_valid(it[0]):              # 烘过以后被释放的（学生卡换页重建的链接字……）：先查再赋值，赋给带类型的变量就报错（机器人第 23 天每帧报）
			continue
		var ci: CanvasItem = it[0]
		var k: PackedFloat32Array = it[1]
		var c := Color(1, 1, 1)
		for i in _lights.size():
			if k[i] <= 0.0:
				continue
			var l: PointLight2D = _lights[i]
			var e := energies[i] if i < energies.size() else l.energy
			c.r += l.color.r * e * k[i] / AMBIENT.r
			c.g += l.color.g * e * k[i] / AMBIENT.g
			c.b += l.color.b * e * k[i] / AMBIENT.b
		ci.self_modulate = c


## 关掉流畅模式：都还原，灯自己照。算好的系数留着：切回流畅时直接 apply（网页上整页重算要几十毫秒，会卡断背景音乐）。
func clear() -> void:
	for it: Array in _items:
		if is_instance_valid(it[0]):
			(it[0] as CanvasItem).self_modulate = Color.WHITE


static func _unshaded(ci: CanvasItem) -> bool:
	var n := ci
	while n.use_parent_material and n.get_parent() is CanvasItem:    # 用爸爸的材质（屏幕里的东西跟着屏幕发光）
		n = n.get_parent()
	var m := n.material
	if m is CanvasItemMaterial:
		return (m as CanvasItemMaterial).light_mode != CanvasItemMaterial.LIGHT_MODE_NORMAL
	return m is ShaderMaterial                     # 自己写的着色器（监控滤镜这些）都是不吃灯的


## 在这样东西身上取一格一格的点（世界坐标），只取它看得见的像素（贴图不透明的地方）：
## 大块的东西（显示器边框）中间是空的，用中心一点会算得太亮，所以按看得见的部分平均。
const GRID := 8


func _samples(ci: CanvasItem) -> Array:
	var out := []
	if ci is Sprite2D:
		var s := ci as Sprite2D
		if s.texture == null:
			return out
		var r := s.get_rect()
		if _grids == null:
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://Data/alpha_grid.json")) if FileAccess.file_exists("res://Data/alpha_grid.json") else {}
			_grids = d if d is Dictionary else {}
		var bits := str(_grids.get(s.texture.resource_path, "")) if not s.region_enabled and s.hframes * s.vframes == 1 else ""
		var img: Image = null
		if bits.length() != GRID * GRID:                 # 没预先算过的（截了一块、分帧的）才从显卡读回来
			img = _image(s.texture)
		var region := s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, s.texture.get_size())
		for y in GRID:
			for x in GRID:
				var f := Vector2((x + 0.5) / GRID, (y + 0.5) / GRID)
				if img == null:
					if bits[y * GRID + x] == "0":
						continue
				else:
					var px := Vector2i(region.position + region.size * f)
					if px.x < img.get_width() and px.y < img.get_height() and img.get_pixelv(px).a < 0.5:
						continue
				out.append(s.to_global(r.position + r.size * f))
		return out
	var rect := Rect2()
	if ci is Control:
		rect = (ci as Control).get_global_rect()
	elif ci is Node2D:
		return [(ci as Node2D).global_position]
	for y in GRID:
		for x in GRID:
			out.append(rect.position + rect.size * Vector2((x + 0.5) / GRID, (y + 0.5) / GRID))
	return out


func _image(tex: Texture2D) -> Image:
	if _images.has(tex):
		return _images[tex]
	var img := tex.get_image()
	if img != null and img.is_compressed():
		img.decompress()
	_images[tex] = img
	return img


## 灯贴图在世界坐标 at 这一点的透明度（灯贴图是白的，往外渐淡）。
func _alpha(l: PointLight2D, at: Vector2) -> float:
	var tex := l.texture
	if tex == null:
		return 0.0
	var img := _image(tex)
	if img == null:
		return 0.0
	var p := l.to_local(at) / l.texture_scale - l.offset + tex.get_size() * 0.5
	if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
		return 0.0
	return img.get_pixelv(Vector2i(p)).a
