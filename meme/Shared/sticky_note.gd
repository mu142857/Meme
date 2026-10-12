class_name StickyNote
extends CanvasLayer

## 老员工的便利贴：贴在监控屏左上角（第二页时贴在同一个位置），一张一张换，教你怎么查。
## say(文字)：旧的一张撕掉往上飘走，新的一张从左边滑进来。nag(文字)：临时插一句，几秒后换回原来那句。
## point(区域)：在那块地方套一个一闪一闪的框，告诉你点哪里；point(Rect2()) 收起。
## 黄纸、深棕字、14 号像素字，没有描边，下沿深一档（无边缘画风）。第 130 层。

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const PAPER := Color8(232, 214, 124)
const PAPER_DARK := Color8(214, 192, 104)
const INK := Color8(92, 70, 64)
const AT := Vector2(8, 6)
const WIDTH := 170.0
const PAD := Vector2(7, 5)
const FRAME := Color8(255, 226, 120)

var _note: PanelContainer
var _label: Label
var _text := ""
var _nag_id := 0
var _ring: Control
var _ring_rect := Rect2()
var _t := 0.0


func _ready() -> void:
	layer = 130
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)


func _process(delta: float) -> void:
	_t += delta
	if _ring_rect.size != Vector2.ZERO:
		_ring.queue_redraw()


func say(text: String) -> void:
	_text = text
	_show(text)


func nag(text: String, seconds := 3.0) -> void:
	_nag_id += 1
	var id := _nag_id
	_show(text)
	await get_tree().create_timer(seconds).timeout
	if id == _nag_id:
		_show(_text)


func hide_note() -> void:
	_text = ""
	_show("")


func point(r: Rect2) -> void:
	_ring_rect = r
	_ring.queue_redraw()


func _show(text: String) -> void:
	if _note != null:                      # 旧的往上飘走
		var old := _note
		var tw := old.create_tween().set_parallel()
		tw.tween_property(old, "position:y", old.position.y - 10, 0.2)
		tw.tween_property(old, "modulate:a", 0.0, 0.2)
		tw.chain().tween_callback(old.queue_free)
		_note = null
	if text.is_empty():
		return
	Sfx.play(self, &"note")
	_note = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = PAPER_DARK
	style.border_width_bottom = 3
	style.content_margin_left = PAD.x
	style.content_margin_right = PAD.x
	style.content_margin_top = PAD.y
	style.content_margin_bottom = PAD.y + 2
	style.shadow_color = Color(0.1, 0.07, 0.12, 0.35)
	style.shadow_offset = Vector2(2, 2)
	style.anti_aliasing = false
	_note.add_theme_stylebox_override("panel", style)
	_note.custom_minimum_size.x = WIDTH
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.text = text
	_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_label.custom_minimum_size.x = WIDTH - PAD.x * 2
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", INK)
	_label.add_theme_constant_override("line_spacing", -2)
	_note.add_child(_label)
	add_child(_note)
	_note.position = AT - Vector2(14, 0)
	_note.modulate.a = 0.0
	var tw := _note.create_tween().set_parallel()
	tw.tween_property(_note, "position:x", AT.x, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_note, "modulate:a", 1.0, 0.25)


func _draw_ring() -> void:
	if _ring_rect.size == Vector2.ZERO:
		return
	var a := 0.45 + 0.55 * (0.5 + 0.5 * sin(_t * 6.0))
	var r := _ring_rect.grow(2.0)
	var c := Color(FRAME, a)
	for i in 2:                                # 两像素粗，四条边逐条画（整像素）
		var g := r.grow(-i)
		_ring.draw_rect(Rect2(g.position, Vector2(g.size.x, 1)), c)
		_ring.draw_rect(Rect2(g.position + Vector2(0, g.size.y - 1), Vector2(g.size.x, 1)), c)
		_ring.draw_rect(Rect2(g.position, Vector2(1, g.size.y)), c)
		_ring.draw_rect(Rect2(g.position + Vector2(g.size.x - 1, 0), Vector2(1, g.size.y)), c)
