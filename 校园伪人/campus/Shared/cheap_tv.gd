class_name CheapTV
extends Control

## 极简画质的监控滤镜（作者 2026-10-24：「性能一定要压到最好」）。
## 原来的老电视滤镜（Shared/cctv.gdshader）要读屏幕（hint_screen_texture：每帧把画面拷一份）、一个像素采三次做色散，
## 再算噪点、抖动、褪色。极简画质换成这个：不读屏幕，只用几块小贴图「相乘」叠在画面上——
##   扫描线（1×2 平铺，两像素一条）、四角压暗带一点冷绿（32×32 拉伸）、一条往下滚的暗带；
## 花屏（burst）换成一层平铺的雪花，每帧随机挪位置。看起来还是监控，色散、噪点、抖动、褪色没有了。
## 用法：CheapTV.cover(tv)，tv 是挂着 cctv.gdshader 的那块 ColorRect；之后极简画质时藏起 tv、显示这层，切画质时跟着换。
## 花屏：cheap.burst(v)（0～1），和 cctv.gdshader 的 burst 参数一起设。

const LINE_DARK := 0.84             # 扫描线暗的那一行（cctv.gdshader 的 line_strength 0.16）
const TINT := Color(0.9, 1.0, 0.95) # 偏冷绿（代替褪色）
const ROLL := 0.09                  # 暗带往下滚的速度（cctv.gdshader 的 roll_speed）

static var _lines: Texture2D
static var _vignette: Texture2D
static var _band_tex: Texture2D
static var _snow_tex: Texture2D

var _tv: CanvasItem
var _band: TextureRect
var _snow: TextureRect
var _t := 0.0


static func cover(tv: Control) -> CheapTV:
	_make_textures()
	var c := CheapTV.new()
	c._tv = tv
	c.size = tv.size
	c.position = tv.position
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	mul.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	c.material = mul
	c._layer(_vignette, TextureRect.STRETCH_SCALE, CanvasItem.TEXTURE_FILTER_LINEAR)
	c._layer(_lines, TextureRect.STRETCH_TILE, CanvasItem.TEXTURE_FILTER_NEAREST)
	c._band = c._layer(_band_tex, TextureRect.STRETCH_SCALE, CanvasItem.TEXTURE_FILTER_LINEAR)
	c._band.size = Vector2(tv.size.x, tv.size.y * 0.2)
	c._snow = c._layer(_snow_tex, TextureRect.STRETCH_TILE, CanvasItem.TEXTURE_FILTER_NEAREST)
	c._snow.use_parent_material = false              # 雪花是正常叠上去的，不是相乘
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	c._snow.material = plain
	c._snow.size = tv.size + Vector2(64, 64)
	c._snow.visible = false
	tv.add_sibling(c)
	Settings.smooth_changed.connect(c._apply)
	c._apply()
	return c


## 花屏：0～1。
func burst(v: float) -> void:
	_snow.visible = v > 0.0
	_snow.modulate.a = v * 0.6


func _apply() -> void:
	visible = Settings.lite
	_tv.visible = not Settings.lite
	set_process(visible)


func _process(delta: float) -> void:
	_t += delta
	_band.position.y = fmod(_t * ROLL, 1.2) * size.y - _band.size.y
	if _snow.visible:
		_snow.position = -Vector2(randi() % 64, randi() % 64)


func _layer(tex: Texture2D, mode: TextureRect.StretchMode, filter: CanvasItem.TextureFilter) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = mode
	r.texture_filter = filter
	r.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED if mode == TextureRect.STRETCH_TILE else CanvasItem.TEXTURE_REPEAT_DISABLED
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.use_parent_material = true
	add_child(r)
	return r


## 几块贴图只在第一次用到时生成一次，几个画面共用。
static func _make_textures() -> void:
	if _lines != null:
		return
	var l := Image.create(1, 2, false, Image.FORMAT_RGB8)
	l.set_pixel(0, 0, Color.WHITE)
	l.set_pixel(0, 1, Color(LINE_DARK, LINE_DARK, LINE_DARK))
	_lines = ImageTexture.create_from_image(l)
	var n := 32
	var v := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var d := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5)
			var k := 1.0 - d.length_squared() * 0.85    # 四角压暗（cctv.gdshader 最后一步）
			v.set_pixel(x, y, Color(TINT.r * k, TINT.g * k, TINT.b * k))
	_vignette = ImageTexture.create_from_image(v)
	var b := Image.create(1, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		var k := 1.0 - 0.06 * (1.0 - absf(y - 7.5) / 7.5)   # 中间暗 6%，两头不暗（cctv.gdshader 的滚动亮带）
		b.set_pixel(0, y, Color(k, k, k))
	_band_tex = ImageTexture.create_from_image(b)
	var s := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var g := randf()
			s.set_pixel(x, y, Color(g, g, g))
	_snow_tex = ImageTexture.create_from_image(s)
