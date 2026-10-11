class_name TitleMenu
extends Control

## 开始页面：开机以后，右边档案电脑的屏幕上出一个菜单（这时还进不了第二页）。
##   开始游戏  点开分成左右两半：右半「开始教学」，左半「直接开始」（暗的，要先关注作者）
##   排行榜    Toy 上线以后接 SDK 的榜单（Settings.toy_* 现在还没接，先写「上线后开放」）
## 「直接开始」没关注时弹关注卡：去关注 / 我已关注（网页上会去查；不在网页上直接放行，方便测试）。
## 盖在档案界面上面（190×194，画面上从 (280, 10) 开始），配色跟档案电脑一样：深蓝底、浅灰条、14 号像素字。

signal start_tutorial
signal start_game

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const BG := Color8(52, 48, 92)
const BAR := Color8(74, 70, 124)
const ROW := Color8(204, 209, 212)
const ROW_HI := Color8(78, 88, 152)
const NAVY := Color8(64, 60, 110)
const WHITE := Color8(238, 240, 242)
const DIM := Color8(140, 144, 166)
const W := 190.0
const H := 194.0

var _page: Control
var following := false


func _ready() -> void:
	size = Vector2(W, H)
	clip_contents = true
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	_show_main()


func _show_main() -> void:
	_clear()
	_text("2026 梗档案馆", Vector2(0, 30), WHITE, true)
	_text("夜班监控系统", Vector2(0, 48), DIM, true)
	_button("开始游戏", Rect2(20, 92, W - 40, 20), _show_split)
	_button("排行榜", Rect2(20, 120, W - 40, 20), _show_rank)
	var v := Settings.version()
	_text(v if v != "" else "v0.1", Vector2(0, H - 22), Color(DIM, 0.6), true)


func _show_split() -> void:
	_clear()
	_text("开始游戏", Vector2(0, 40), WHITE, true)
	var half := (W - 46) * 0.5
	var direct := _button("直接开始", Rect2(20, 92, half, 34), _direct)
	if not following:
		direct.modulate = Color(1, 1, 1, 0.45)
	_button("开始教学", Rect2(26 + half, 92, half, 34), func() -> void: start_tutorial.emit())
	_text("（推荐先教学）", Vector2(26 + half, 130), DIM, false, half)
	_button("返回", Rect2(20, 160, 60, 18), _show_main)


func _direct() -> void:
	if following:
		start_game.emit()
		return
	_clear()
	_text("关注一下作者，", Vector2(0, 46), WHITE, true)
	_text("就能直接开始！", Vector2(0, 64), WHITE, true)
	_button("去关注", Rect2(20, 104, (W - 46) * 0.5, 20), _open_author)
	_button("我已关注", Rect2(26 + (W - 46) * 0.5, 104, (W - 46) * 0.5, 20), _check_follow)
	_button("返回", Rect2(20, 160, 60, 18), _show_split)


func _open_author() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('https://space.bilibili.com/', '_blank')", true)


# 网页上以后接 Toy SDK 的 getAuthorRelation（见 Bilibili Toy 使用手册第三节）；不在网页上直接算关注了。
func _check_follow() -> void:
	following = true
	_show_split()


func _show_rank() -> void:
	_clear()
	_text("排行榜", Vector2(0, 40), WHITE, true)
	_text("上线后开放", Vector2(0, 90), DIM, true)
	_button("返回", Rect2(20, 160, 60, 18), _show_main)


# ---------------------------------------------------------------------------

func _clear() -> void:
	if _page != null:
		_page.queue_free()
	_page = Control.new()
	_page.size = size
	_page.use_parent_material = true
	add_child(_page)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.use_parent_material = true
	_page.add_child(bg)
	var bar := ColorRect.new()
	bar.color = BAR
	bar.size = Vector2(W, 15)
	bar.use_parent_material = true
	_page.add_child(bar)


func _text(s: String, at: Vector2, color: Color, center := false, width := W) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	l.size = Vector2(width, 16)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.use_parent_material = true
	_page.add_child(l)
	return l


# 浅灰条做的按钮，悬停变深蓝白字（和档案列表选中一样）。
func _button(s: String, r: Rect2, action: Callable) -> Control:
	var b := ColorRect.new()
	b.color = ROW
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.use_parent_material = true
	var l := Label.new()
	l.text = s
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", NAVY)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.use_parent_material = true
	b.add_child(l)
	b.mouse_entered.connect(func() -> void:
		b.color = ROW_HI
		l.add_theme_color_override("font_color", WHITE))
	b.mouse_exited.connect(func() -> void:
		b.color = ROW
		l.add_theme_color_override("font_color", NAVY))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			b.accept_event()
			action.call())
	_page.add_child(b)
	return b
