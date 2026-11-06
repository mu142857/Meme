class_name FollowCard
extends Control

## 关注卡：盖在档案电脑屏幕上（190×194），和开始菜单一个样子。第二晚木木请你关注时，没关注的玩家才弹出来。
## 「去关注」打开作者主页；「我已关注」去查（Game.check_follow），查到了 → closed(true)，卡片自己收起。
## 「先不关注」→ closed(false)，卡片也收起（作者 2026-11-06：不再强制关注）。键不锁，这张卡只是问一句。
## 「先不关注」不做成大按钮（作者）：大按钮只有「去关注」「我已关注」，它是下面一行淡字（_link），悬停变亮，点的范围比字大。
## 网页上每 2 秒自己查一次（像《不散》的关注卡），玩家去关注完回来，不用再点「我已关注」也会自动收起。
## 关注了却一直查不到（玩家反馈 2026-10-13：关注、三连了还是「还没查到关注哦」，Toy 那边可能有延迟）：
## 点过「去关注」、过了 ESCAPE_AFTER 秒、「我已关注」又查不到 ESCAPE_MISSES 次，才在最下面出一行淡字
## 「关注了还是查不到？点这里」，点了就信他，算关注了。没点过「去关注」的看不到这行：不想关注的按「先不关注」。

signal closed(is_following: bool)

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
const ESCAPE_AFTER := 20.0      # 秒：点「去关注」以后多久
const ESCAPE_MISSES := 2        # 「我已关注」查不到几次
const LINK_PAD := 40.0          # 淡字按钮：点的范围比字宽多少
const LINK_H := 24.0            # 淡字按钮：点的范围多高

var _hint: Label
var _went_at := -1.0            # 点「去关注」的时刻（秒）；-1 = 还没点过
var _misses := 0
var _escape: Control
var _asking := false            # 自动查的那一次还没回来
var _closed := false            # 已经选好了，淡出途中再来的结果都不算


func _ready() -> void:
	size = Vector2(W, H)
	clip_contents = true
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = size
	bg.use_parent_material = true
	add_child(bg)
	var bar := ColorRect.new()
	bar.color = BAR
	bar.size = Vector2(W, 15)
	bar.use_parent_material = true
	add_child(bar)
	_text("木木的小请求", 30, WHITE)
	_text("关注一下作者吧，", 52, WHITE)
	_text("不关注也能接着玩。", 70, WHITE)
	_button("去关注", Rect2(20, 96, (W - 46) * 0.5, 20), _go)
	_button("我已关注", Rect2(26 + (W - 46) * 0.5, 96, (W - 46) * 0.5, 20), _check)
	_link("先不关注", 124, _close.bind(false))
	_hint = _text("", 150, DIM)
	if OS.has_feature("web"):
		_watch()
	Game.dev_changed.connect(_on_dev)


## 开了开发者模式就算关注了，卡片直接收起。
func _on_dev() -> void:
	if Game.following and is_inside_tree() and not is_queued_for_deletion():
		Game.dev_changed.disconnect(_on_dev)
		_close(true)


func _watch() -> void:
	while is_inside_tree() and not _closed and not Game.following:
		await get_tree().create_timer(2.0).timeout
		if not is_inside_tree() or _closed or _asking:
			continue
		_asking = true
		Game.check_follow(func(ok: bool) -> void:
			_asking = false
			if ok and is_inside_tree():
				_close(true))


func _close(is_following: bool) -> void:
	if _closed:
		return
	_closed = true
	closed.emit(is_following)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _go() -> void:
	Game.open_author_page()          # 要在这次点击里直接调（toy.navigate 必须由点击触发）
	if _went_at < 0.0:
		_went_at = _now()


func _check() -> void:
	_hint.text = "查询中……"
	Game.check_follow(func(ok: bool) -> void:
		if ok:
			_close(true)
			return
		if not is_inside_tree() or _closed:
			return
		_misses += 1
		if _went_at < 0.0:
			_hint.text = "还没查到关注哦"
			return
		_hint.text = "刚关注要等一会儿才查得到"
		if _escape == null and _misses >= ESCAPE_MISSES and _now() - _went_at >= ESCAPE_AFTER:
			_show_escape())


## 最下面一行淡字：关注了还查不到的人点这里，信他。
func _show_escape() -> void:
	_escape = _link("关注了还是查不到？点这里", 174, func() -> void:
		Game.following = true
		_close(true))


## 淡字按钮：平时只是一行淡字，悬停变亮。点的范围比字宽 LINK_PAD、高 LINK_H，手机上手指点得到。
func _link(s: String, y: float, action: Callable) -> Control:
	var l := _text(s, y, DIM)
	var w := minf(W, FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + LINK_PAD)
	var hit := Control.new()
	hit.position = Vector2((W - w) * 0.5, y + 6 - LINK_H * 0.5)
	hit.size = Vector2(w, LINK_H)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.mouse_entered.connect(func() -> void: l.add_theme_color_override("font_color", WHITE))
	hit.mouse_exited.connect(func() -> void: l.add_theme_color_override("font_color", DIM))
	hit.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit.accept_event()
			Sfx.play(self, &"click")
			action.call())
	add_child(hit)
	return hit


func _text(s: String, y: float, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.position = Vector2(0, y - 2)
	l.size = Vector2(W, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.use_parent_material = true
	add_child(l)
	return l


func _button(s: String, r: Rect2, action: Callable) -> void:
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
			Sfx.play(self, &"click")
			action.call())
	add_child(b)
