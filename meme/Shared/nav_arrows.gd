class_name NavArrows
extends CanvasLayer

## 切页箭头，照搬《不散》的 Shared/nav_arrows.gd：每个出口一个像素小箭头，平时半透明，
## 悬停变亮，旁边写出要去的那一页的名字，同时把画面压暗一点，让白字看得清。
## 点击区域比箭头本身大得多，手机上也好点；手机没有悬停，点一下就走。
## 方向键和 WASD 也能按，但只按得动正在显示的箭头，切页途中和菜单打开时不响应。
## 发出 `pressed(direction)`，去哪一页由 Main 决定。
## 和《不散》不同的地方：这里只有两页，箭头的位置可以每页单独给（set_exits 的 at），
## 因为第一页底边正中是监控屏的封存键，箭头要挪到主机上。

signal pressed(direction: StringName)

const DIRECTIONS: Array[StringName] = [&"left", &"right", &"up", &"down"]
const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const FONT_SIZE := 14
const IDLE_ALPHA := 0.55
const HOVER_ALPHA := 1.0
const COLOR := Color(0.9, 0.88, 0.85)
const ARM := 6           # 箭头一边的长度（像素）
const THICK := 2         # 笔画粗细
const HIT_LONG := 64.0   # 点击区域沿边的长度
const HIT_SHORT := 26.0  # 点击区域往画面里的深度
const EDGE_INSET := 13.0  # 箭头中心离画面边缘的距离
const LABEL_GAP := 2.0
const LABEL_MARGIN := 4.0
const LABEL_FADE := 0.12
const DIM := 0.35        # 悬停时画面压暗多少
const ARROW_KEYS := {KEY_LEFT: &"left", KEY_RIGHT: &"right", KEY_UP: &"up", KEY_DOWN: &"down"}
const WASD_KEYS := {KEY_A: &"left", KEY_D: &"right", KEY_W: &"up", KEY_S: &"down"}

## 为 false 时箭头不响应（切页途中）。
var enabled := true

var _size := Vector2(480, 270)
var _arrows := {}   # direction -> Arrow
var _labels := {}   # direction -> Label
var _hovered: StringName = &""
var _dim: ColorRect
var _dim_tween: Tween


class Arrow extends Control:
	signal hover_changed(direction: StringName, hovering: bool)

	var direction: StringName
	var alpha := IDLE_ALPHA
	var _tween: Tween

	func _init(dir: StringName) -> void:
		direction = dir
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))

	func _on_hover(hovering: bool) -> void:
		_fade_to(HOVER_ALPHA if hovering else IDLE_ALPHA)
		hover_changed.emit(direction, hovering)

	func _fade_to(target: float) -> void:
		if _tween != null and _tween.is_running():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_method(func(v: float) -> void:
			alpha = v
			queue_redraw(), alpha, target, LABEL_FADE)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			var nav := get_parent() as NavArrows
			if nav.enabled:
				nav.pressed.emit(direction)

	# 指向 direction 的箭头，画在控件正中，由 THICK 大小的方块拼成；带 1 像素投影，亮的地方也看得清。
	func _draw() -> void:
		var c := (size * 0.5).floor()
		for pass_color: Color in [Color(0, 0, 0, 0.5 * alpha), Color(COLOR, alpha)]:
			var shift := Vector2.ONE if pass_color.r == 0.0 else Vector2.ZERO
			for i in ARM:
				var a := Vector2(i, -(i + 1.0))
				var b := Vector2(i, i)
				match direction:
					&"right":
						a.x = -a.x
						b.x = -b.x
					&"up":
						a = Vector2(a.y, a.x)
						b = Vector2(b.y, b.x)
					&"down":
						a = Vector2(a.y, -a.x)
						b = Vector2(b.y, -b.x)
				var origin := c - Vector2(ARM * 0.5, 0.0) if direction == &"left" \
					else c + Vector2(ARM * 0.5, 0.0) if direction == &"right" \
					else c - Vector2(0.0, ARM * 0.5) if direction == &"up" \
					else c + Vector2(0.0, ARM * 0.5)
				draw_rect(Rect2(origin + a + shift, Vector2(THICK, THICK)), pass_color)
				draw_rect(Rect2(origin + b + shift, Vector2(THICK, THICK)), pass_color)


func _ready() -> void:
	layer = 110
	_size = Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width", 480),
		ProjectSettings.get_setting("display/window/size/viewport_height", 270))
	_dim = ColorRect.new()
	_dim.color = Color(0.06, 0.05, 0.09, DIM)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.modulate.a = 0.0
	add_child(_dim)
	for dir in DIRECTIONS:
		var arrow := Arrow.new(dir)
		arrow.visible = false
		arrow.hover_changed.connect(_on_hover)
		add_child(arrow)
		_arrows[dir] = arrow

		var label := Label.new()
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_labels[dir] = label


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not enabled:
		return
	var dir: StringName = ARROW_KEYS.get(key.keycode, WASD_KEYS.get(key.physical_keycode, &""))
	if dir == &"" or not _arrows[dir].visible:
		return
	get_viewport().set_input_as_handled()
	pressed.emit(dir)


## 只显示给出的出口：direction -> 那一页的名字。
## at：direction -> 箭头中心的位置（可选），没给的就放在屏幕那条边的正中。
func set_exits(exits: Dictionary, at := {}) -> void:
	if _hovered != &"":
		_on_hover(_hovered, false)   # 箭头马上要在光标底下消失
	for dir in DIRECTIONS:
		var arrow: Arrow = _arrows[dir]
		arrow.visible = exits.has(dir)
		arrow.alpha = IDLE_ALPHA
		var c: Vector2 = at.get(dir, _default_centre(dir))
		if dir == &"left" or dir == &"right":
			arrow.size = Vector2(HIT_SHORT, HIT_LONG)
		else:
			arrow.size = Vector2(HIT_LONG, HIT_SHORT)
		arrow.position = (c - arrow.size * 0.5).floor()
		arrow.queue_redraw()
		_labels[dir].text = str(exits.get(dir, ""))
		_place_label(dir)


func _default_centre(dir: StringName) -> Vector2:
	var mid := (_size * 0.5).floor()
	match dir:
		&"left":
			return Vector2(EDGE_INSET, mid.y)
		&"right":
			return Vector2(_size.x - EDGE_INSET, mid.y)
		&"up":
			return Vector2(mid.x, EDGE_INSET)
	return Vector2(mid.x, _size.y - EDGE_INSET)


func _on_hover(dir: StringName, hovering: bool) -> void:
	var label: Label = _labels[dir]
	if hovering:
		_hovered = dir
		_place_label(dir)
		label.visible = true
		label.modulate.a = 0.0
		label.create_tween().tween_property(label, "modulate:a", 1.0, LABEL_FADE)
		_set_dim(1.0)
	elif _hovered == dir:
		_hovered = &""
		label.visible = false
		_set_dim(0.0)


func _set_dim(to: float) -> void:
	if _dim_tween != null and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_tween = create_tween()
	_dim_tween.tween_property(_dim, "modulate:a", to, LABEL_FADE)


# 名字写在箭头靠画面里的一侧：左右箭头写在旁边，上箭头写在下面，下箭头写在上面；整像素，不出屏幕。
func _place_label(dir: StringName) -> void:
	var label: Label = _labels[dir]
	label.reset_size()
	var s := label.size
	var a: Rect2 = _arrows[dir].get_rect()
	var pos: Vector2
	match dir:
		&"left":
			pos = Vector2(a.end.x + LABEL_GAP, a.position.y + (a.size.y - s.y) * 0.5)
		&"right":
			pos = Vector2(a.position.x - LABEL_GAP - s.x, a.position.y + (a.size.y - s.y) * 0.5)
		&"up":
			pos = Vector2(a.position.x + (a.size.x - s.x) * 0.5, a.end.y + LABEL_GAP)
		&"down":
			pos = Vector2(a.position.x + (a.size.x - s.x) * 0.5, a.position.y - LABEL_GAP - s.y)
	pos.x = clampf(pos.x, LABEL_MARGIN, _size.x - LABEL_MARGIN - s.x)
	pos.y = clampf(pos.y, LABEL_MARGIN, _size.y - LABEL_MARGIN - s.y)
	label.position = pos.floor()
