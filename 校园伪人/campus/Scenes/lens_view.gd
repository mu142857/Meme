class_name LensView
extends ToolPage

## 原图透镜的检测页（第 10 天解锁，第二页点洞洞板上的放大镜打开）：照出来访者的真身。每晚只能照一位（Game.lens_used）。
## 左边：放大的监控画面，鼠标是一圈透镜。点它身上 → 照（用掉今晚这一次）；照过以后圆里一直显出真身：
##   真身：圆里是原图，和档案一样；假货：圆里是一团噪点（AI 仿冒）——不管它身上是哪种怪异。
## 今晚已经照过别人了：圆是暗的，点了也不照。照出假货拿成就 lens。

const VIEW := Rect2(18, 22, 264, 231)
const LENS_R := 30.0                        # 透镜半径（屏幕上的像素）
const LENS: Shader = preload("res://Shared/lens.gdshader")

var _truth: Sprite2D
var _ring: Control
var _note: Label
var _result: Label
var _lit := false                            # 这一位照过了：圆里显出真身
var debug_point := Vector2(-1, -1)           # 调试截图：透镜对准这里（不看鼠标）


func _build() -> void:
	var v := visitor()
	var view := _mirror_view(VIEW)
	view.mouse_default_cursor_shape = Control.CURSOR_CROSS
	view.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			view.accept_event()
			_shine())
	_truth = Sprite2D.new()
	_truth.centered = false
	var m := ShaderMaterial.new()
	m.shader = LENS
	m.set_shader_parameter("fake", v.get("fake", false))
	_truth.material = m
	_mirror.holder.add_child(_truth)
	view.move_child(_mirror.tv, -1)                  # 老电视滤镜盖在真身上面
	_ring = Control.new()
	_ring.size = VIEW.size
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	view.add_child(_ring)

	_label("原图透镜", Vector2(PANEL_X, 22), INK)
	_lit = v.get("used", {}).has("lens")
	var spent := Game.lens_used and not _lit
	_note = _label("", Vector2(PANEL_X, 46), DIM, 14, 170)
	_result = _label("", Vector2(PANEL_X, 110), INK, 14, 170)
	if v.is_empty():
		_note.text = "校门口没人。"
	elif spent:
		_note.text = "透镜今晚已经照过一位了，要充一天电。明晚再用。"
	elif _lit:
		_show_result()
	else:
		_note.text = "点它身上，照出它的真身。\n每晚只能照一位。"
	_label("照出来的和学生卡一样，就是真的。", Vector2(VIEW.position.x, VIEW.end.y + 3), DIM)
	_put_down()


func _shine() -> void:
	var v := visitor()
	if v.is_empty() or _lit:
		return
	(_truth.material as ShaderMaterial).set_shader_parameter("fake", v.get("fake", false))   # 开着透镜时换了人：按现在这位照
	if Game.lens_used:
		_note.text = "透镜今晚已经照过一位了，要充一天电。明晚再用。"
		return
	var body: Sprite2D = _mirror.body
	if body.texture == null or not body.is_pixel_opaque(body.to_local(_point())):
		_note.text = "没照到它。对准它身上再点。"
		return
	Game.lens_used = true
	mark_used("lens")
	_lit = true
	Sfx.play(self, &"lens")
	_show_result()
	if v.get("fake", false):
		Achievements.unlock("lens")


func _show_result() -> void:
	var v := visitor()
	_note.text = "今晚的一次用在它身上了。挪动透镜看它全身。"
	if v.get("fake", false):
		_result.text = "真身：一团噪点。\n它不是%s。" % str(v.get("label", "它"))
		_result.add_theme_color_override("font_color", Color8(240, 130, 130))
	else:
		_result.text = "照出来和学生卡一样。"
		_result.add_theme_color_override("font_color", LCD)


func _synced() -> void:
	var body: Sprite2D = _mirror.body
	_truth.visible = _lit and body.visible
	_truth.texture = body.texture
	_truth.offset = body.offset
	_truth.flip_h = body.flip_h
	_truth.rotation = body.rotation
	_truth.scale = body.scale
	_truth.position = body.position
	if _truth.visible and _truth.texture != null:
		var p := _truth.to_local(_point()) - _truth.offset
		if _truth.flip_h:
			p.x = _truth.texture.get_width() - p.x
		var m: ShaderMaterial = _truth.material
		m.set_shader_parameter("center", p)
		m.set_shader_parameter("radius", LENS_R / maxf(0.001, absf(_truth.global_scale.x)))
		m.set_shader_parameter("time_s", Time.get_ticks_msec() / 1000.0)
	_ring.queue_redraw()


## 透镜在哪（全局坐标）：鼠标；调试时是 debug_point。
func _point() -> Vector2:
	return debug_point if debug_point.x >= 0.0 else _ring.get_global_mouse_position()


func _draw_ring() -> void:
	var p := _point() - _ring.global_position
	if not Rect2(Vector2.ZERO, VIEW.size).has_point(p):
		return
	var c := Color(0.95, 0.9, 0.7, 0.85) if not (Game.lens_used and not _lit) else Color(0.6, 0.58, 0.6, 0.5)
	_ring.draw_arc(p.floor(), LENS_R, 0.0, TAU, 48, c, 1.0)
	_ring.draw_arc(p.floor(), LENS_R + 2.0, 0.0, TAU, 48, Color(c, c.a * 0.4), 1.0)
