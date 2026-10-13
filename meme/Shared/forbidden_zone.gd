class_name ForbiddenZone
extends Node2D

## F 区（禁区，任何东西不得出入）在监控画面上会动的部分，照《不散》周一那尊流泪胸像（WeepingBust）的做法：
##   - 地上那摊黑色液体底下透出一层暗红的光，像心跳一样两下一拍（BEAT），越到后半夜越亮；
##   - 墙上、天花板缝里一直往下滴黑色的液体；
##   - 顶上仅剩的那盏灯隔几秒闪灭一阵（STUTTER_EVERY），灭的时候只剩那点暗红；
##   - 有东西站进来：它背后的墙上投出一个比它大得多、慢慢晃的黑影，身上也开始往下淌黑色的液体；
##   - 它走了（归档、封存都算），站过的地方留下一摊黑色的液体；背后墙上那个大黑影也留了下来，
##     变成墙上一块它形状的黑色液渍，底下还在往下滴。都一直留着（最多 MAX_STAINS 处，旧的先没）。
## 走廊本身（墙上的黑色流痕、地上那一摊、封门的警示胶带）是静态图 Art/feed/feed_corridor_F.png，
## 由 美术/_工具/监控画面.py 画。坐标都是监控画面里的（242×212）。
## 用法：CctvFeed 把它放在走廊背景上面、来访者下面，setup(来访者, 来访者的父节点)，换单元时 set_active。

const BEAT := 1.5                       # 一拍几秒（两下）
const GLOW_AT := Vector2(121, 170)      # 地上那摊液体的中间
const GLOW := Color(0.55, 0.03, 0.05)
const STUTTER_EVERY := Vector2(4.0, 9.0)
const LOOMING := 1.45                   # 背后黑影比它大多少
const MAX_STAINS := 10
const STAIN_Y := 192.0                  # 留下的那摊最低画在这里（再往下就是画面底边）
const INK := Color(0.05, 0.04, 0.07)
## 天花板和墙交界的缝、尽头墙顶上：黑色的液体从这些地方滴下来（和走廊图上的流痕对得上）
const DRIP_POINTS := [
	Vector2(79, 49), Vector2(64, 37), Vector2(49, 25), Vector2(34, 13),
	Vector2(163, 49), Vector2(178, 37), Vector2(193, 25), Vector2(208, 13),
	Vector2(91, 56), Vector2(98, 56), Vector2(144, 56), Vector2(151, 56),
]

var active := false
var _t := 0.0
var _flare := 0.0
var _next_stutter := 3.0
var _stuttering := false
var _body: Sprite2D
var _glow: Sprite2D
var _dark: ColorRect
var _drips: CPUParticles2D
var _looming: Sprite2D
var _ooze: CPUParticles2D               # 站进来的东西身上往下淌的
var _stains: Node2D


func _ready() -> void:
	use_parent_material = true
	_stains = Node2D.new()
	_stains.use_parent_material = true
	add_child(_stains)

	_looming = Sprite2D.new()
	_looming.centered = false
	_looming.modulate = Color(0, 0, 0, 0.55)
	_looming.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_looming.use_parent_material = true
	_looming.visible = false
	add_child(_looming)

	_glow = Sprite2D.new()
	_glow.texture = _radial(128, [Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	_glow.position = GLOW_AT
	_glow.scale = Vector2(1.5, 0.45)
	_glow.modulate = GLOW
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow.material = add
	add_child(_glow)

	_drips = _make_drips(PackedVector2Array(DRIP_POINTS), 14, 2.6, 46.0)
	add_child(_drips)

	_dark = ColorRect.new()
	_dark.color = Color(0, 0, 0, 0)
	_dark.size = Vector2(242, 212)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.use_parent_material = true
	add_child(_dark)
	set_active(false)


## body：来访者的 Sprite2D；front：它的父节点（身上淌下来的液体挂在那里，盖在来访者前面）。
func setup(body: Sprite2D, front: Node2D) -> void:
	_body = body
	_ooze = _make_drips(PackedVector2Array([Vector2.ZERO]), 18, 1.4, 34.0, Vector2i(2, 7))
	_ooze.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	front.add_child(_ooze)


func set_active(on: bool) -> void:
	active = on
	visible = on
	_drips.emitting = on
	if _ooze != null and not on:
		_ooze.emitting = false
	for c in _stains.get_children():                 # 离开 F 区：墙上留下的滴落别在暗处一直算
		if c is CPUParticles2D:
			c.emitting = on
	if not on:
		_dark.color.a = 0.0


## 站在 F 区里的东西走了：它脚下留一摊黑色的液体。
func leave_stain() -> void:
	if not active or _body == null or not _body.visible or _body.texture == null:
		return
	var w := _body.texture.get_width() * absf(_body.scale.x)
	var s := Sprite2D.new()
	s.texture = _radial(64, [INK, INK, Color(INK, 0.9), Color(INK, 0)])
	var feet: Vector2 = _body.get_parent().position
	s.position = Vector2(feet.x + randf_range(-6, 6), minf(feet.y, STAIN_Y) + 1)   # 胸像贴着画面底边：那就留在地上能看见的地方
	s.scale = Vector2(maxf(w, 30.0) / 64.0 * 1.15, maxf(w, 30.0) / 64.0 * 0.22)
	s.use_parent_material = true
	_stains.add_child(s)
	if _looming.visible and _looming.texture != null:   # 墙上那个大黑影印在了墙上
		var mark := Sprite2D.new()
		mark.texture = _looming.texture
		mark.centered = false
		mark.offset = _looming.offset
		mark.flip_h = _looming.flip_h
		mark.position = _looming.position
		mark.scale = _looming.scale
		mark.rotation = _looming.rotation
		mark.modulate = Color(INK, 0.42)
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mark.use_parent_material = true
		_stains.add_child(mark)
		var h := _looming.texture.get_height() * _looming.scale.y
		var w2 := _looming.texture.get_width() * _looming.scale.x * 0.3
		var drip := _make_drips(PackedVector2Array([Vector2(-w2, -h * 0.25), Vector2(0, -h * 0.15), Vector2(w2, -h * 0.3)]),
				5, 2.0, 30.0, Vector2i(1, 4))
		drip.position = _looming.position
		_stains.add_child(drip)
	while _stains.get_child_count() > MAX_STAINS * 3:
		_stains.get_child(0).free()


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_flare = maxf(0.0, _flare - delta * 1.5)
	var phase := fmod(_t, BEAT) / BEAT
	var beat := exp(-pow((phase - 0.06) / 0.05, 2.0)) + 0.6 * exp(-pow((phase - 0.24) / 0.05, 2.0))
	var night := clampf((Game.night - 1) / 6.0, 0.0, 1.0)
	_glow.modulate = GLOW * (lerpf(0.5, 1.0, night) * (0.55 + 0.45 * beat) + _flare)
	_glow.modulate.a = 1.0

	var here := _body != null and _body.visible and _body.texture != null
	_looming.visible = here
	if _ooze != null:
		_ooze.emitting = here
	if here:
		_looming.texture = _body.texture
		_looming.offset = _body.offset
		_looming.flip_h = _body.flip_h
		var feet: Vector2 = _body.get_parent().position
		_looming.position = feet + Vector2(8, -10)
		_looming.scale = _body.scale * LOOMING * (1.0 + 0.03 * beat + 0.08 * _flare)
		_looming.rotation = sin(_t * 0.6) * 0.03
		var w := _body.texture.get_width() * absf(_body.scale.x)
		var h := _body.texture.get_height() * absf(_body.scale.y)
		_ooze.position = _body.position + Vector2(0, -h * 0.35)
		_ooze.emission_rect_extents = Vector2(w * 0.3, h * 0.3)

	if not _stuttering:
		_next_stutter -= delta
		if _next_stutter <= 0.0:
			_stutter(randi_range(1, 3))


# 顶上那盏灯连闪 times 下：灭的时候整条走廊压暗，只剩地上那点暗红（它这时反而亮一下）。
func _stutter(times: int) -> void:
	_stuttering = true
	var tw := create_tween()
	for i in times:
		tw.tween_callback(func() -> void:
			_dark.color.a = 0.62
			_flare = maxf(_flare, 0.8))
		tw.tween_interval(randf_range(0.05, 0.14))
		tw.tween_callback(func() -> void: _dark.color.a = 0.0)
		tw.tween_interval(randf_range(0.04, 0.1))
	tw.tween_callback(func() -> void:
		_stuttering = false
		_next_stutter = randf_range(STUTTER_EVERY.x, STUTTER_EVERY.y))


# 黑色的液滴（默认 1×3 像素，size 可以更大，上面拖一截淡下去的尾巴），从 points 往下落，快到底时淡掉。
func _make_drips(points: PackedVector2Array, amount: int, life: float, fall: float, size := Vector2i(1, 3)) -> CPUParticles2D:
	var drop := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			drop.set_pixel(x, y, Color(1, 1, 1, clampf(float(y + 1) / size.y * 1.6, 0.0, 1.0)))
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(drop)
	p.amount = maxi(1, int(amount * 0.4)) if Settings.smooth else amount   # 流畅模式：粒子减到 40%（Toy 手册）
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	p.emission_points = points
	p.direction = Vector2.DOWN
	p.spread = 0.0
	p.gravity = Vector2(0, fall)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 5.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	fade.colors = PackedColorArray([INK, INK, Color(INK, 0.0)])
	p.color_ramp = fade
	p.local_coords = true
	p.use_parent_material = true
	return p


static func _radial(size: int, colors: Array) -> GradientTexture2D:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / float(colors.size() - 1))
	g.offsets = offsets
	g.colors = PackedColorArray(colors)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex
