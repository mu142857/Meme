extends Node2D

## 第二页：仪器页。软木板、洞洞板（测温枪、放大镜）、夹子条、搁板（情绪扫描仪、拍立得、硬币罐）、
## 传送抽屉、电话、接线盒和线。图层由 美术/_工具/同步到工程.py 生成在 page_instruments.tscn 里。
##
## 传送抽屉：有东西送到时到件灯亮（set_delivery），点抽屉 → drawer_clicked。
## 软木板：上面钉的 8 样东西各点各的 → cork_clicked(节点名)（Main 按 Data/rules.json 的 items 打开）：
##   5 张便利贴是分好类的馆规，3 张拍立得是老员工拍的真梗照片。板子本身只悬停、不点。
## 夹子条最右边那张分区对照表：点一下 → units_clicked（Main 打开大图，Data/units.json）。
## 夹子条第一张纸是今夜快讯：点一下 → bulletin_clicked（Main 打开，Shared/night_rules.gd）。
## 嘉豪签名照（小卖部的收藏品）：买了以后一张拍立得贴在接线盒下面的墙上，点一下 → pinup_clicked（Main 打开大图）。
## 老员工留下的箱子（2.0）：挂在洞洞板右边、放大镜旁边，点一下 → box_clicked（Night._on_box：每天开一次）。开过的换成掀开的图。
## 解锁了的仪器点一下 → tool_clicked(tool)（Main 打开它的检测页：测温枪 → temp_view.gd，情绪扫描仪 → scanner_view.gd，
## 电话 → phone_view.gd，原图透镜 → lens_view.gd）。硬币罐不开页面：点一下罐子上冒出「N 枚」（_count_coins）。
## 悬停预览：鼠标停在软木板、分区对照表、抽屉、电话、各样仪器上时，那样东西亮一点，旁边浮出一张小卡片：
## 名字 + 一句说明（还没解锁的写「第几晚解锁」）。卡片不受压暗，跟着这一页一起藏。
##
## 深夜的光（Main 里的 CanvasModulate 把整个场景压暗）：
## - 上面的显示器漏下来一片冷光，越往上越亮（TopSpill）。
## - 解锁了的装备再多吃一盏铺满整页的柔光（Fill），能看清；没解锁的不受任何灯光照（light_mask 换掉），就在暗处躺着。
##   哪晚解锁哪样见 Game.UNLOCK_NIGHT；换晚上时（Game.night_changed）重新排一次。

signal drawer_clicked
signal cork_clicked(item: String)   # 点了软木板上的一样东西（Note1…Note8）
signal units_clicked     # 点了分区对照表
signal bulletin_clicked  # 点了夹子条上的今夜快讯
signal pinup_clicked     # 点了墙上的嘉豪签名照
signal tool_clicked(tool: StringName)   # 点了一样已经解锁的仪器（测温枪……）
signal box_clicked       # 点了洞洞板上老员工留下的箱子

const SOFT: Texture2D = preload("res://Art/light/light_soft.png")
const WALL_MASK := 1          # 墙和所有东西：顶上漏下来的冷光照它们
const LIT_MASK := 1 | 4       # 解锁了的装备：顶光 + 补光都照
const DARK_MASK := 2          # 没解锁的装备：哪盏灯都照不到，就在暗处躺着
## 装备 -> 节点（同一样东西可能好几层）
const ITEMS := {
	&"thermometer": ["Pegboard/Thermometer"],
	&"lens": ["Pegboard/Magnifier"],
	&"scanner": ["Shelf/Scanner", "Shelf/ScannerCable"],
	&"camera": ["Shelf/Camera"],
	&"coin_jar": ["Shelf/CoinJar"],
	&"drawer": ["Drawer/Closed", "Drawer/LampOn"],
	&"phone": ["Phone"],
	&"boards": ["Cork", "Rail"],
}


func _ready() -> void:
	# 上面显示器漏下来的冷光：越往上越亮，墙和东西都照
	_light("TopSpill", Vector2(240, -40), Vector2(620, 330), Color(0.55, 0.7, 0.85), 0.6, WALL_MASK)
	# 补光：铺满整页、很柔，只照解锁了的装备（item_cull_mask = 4），所以它们比暗处的亮一截
	_light("Fill", Vector2(240, 150), Vector2(900, 700), Color(0.86, 0.88, 0.92), 0.5, 4)
	Game.night_changed.connect(_apply_unlocks)
	_apply_unlocks()
	Settings.smooth_changed.connect(_queue_relight)
	get_tree().node_added.connect(_on_node_added)
	var dp: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page2.json")).drawer.pos
	var hit := Control.new()
	hit.position = Vector2(dp[0], dp[1])
	hit.size = Vector2(196, 84)
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit.accept_event()
			drawer_clicked.emit())
	add_child(hit)
	_hover(hit, "传送抽屉", func() -> String:
		return "到件了，点开看请假条。" if $Drawer/LampOn.visible else "空的。来访者的请假条会从这里送来。", [$Drawer])
	var cork: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page2.json")).board_cork_big
	var ch := Control.new()                       # 板子：垫在纸条下面，只悬停
	ch.position = Vector2(cork[0], cork[1])
	ch.size = Vector2(cork[2], cork[3])
	add_child(ch)
	_hover(ch, "校规（老员工手抄）", func() -> String: return "纸条和照片一张一张点开看。", [$Cork/Board])
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Data/rules.json")).items
	for key: String in items:
		var it: Dictionary = items[key]
		var node: Sprite2D = get_node("Cork/" + key)
		var area := Control.new()
		area.position = node.position
		area.size = node.texture.get_size()
		area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		area.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				area.accept_event()
				cork_clicked.emit(key))
		add_child(area)
		var title := "校规：" + str(it.title) if it.type == "note" else "老员工拍的照片"
		var hint := "点开看。"
		_hover(area, title, func() -> String: return hint, [node])
	var chart: Sprite2D = $Rail/UnitChart
	var uh := Control.new()                         # 校园版：这张纸是「今晚安排表」（Closeup.show_timetable）
	uh.position = chart.position
	uh.size = chart.texture.get_size()
	uh.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	uh.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			uh.accept_event()
			units_clicked.emit())
	add_child(uh)
	_hover(uh, "今晚安排表", func() -> String: return "点开看：今晚各班在干什么。说的进校理由要对得上。", [chart])
	# 夹子条第一张纸：今夜快讯（Shared/night_rules.gd）
	var slip: Sprite2D = $Rail/Slip1
	var bh := Control.new()
	bh.position = slip.position
	bh.size = slip.texture.get_size()
	bh.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bh.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			bh.accept_event()
			bulletin_clicked.emit())
	add_child(bh)
	_hover(bh, "今晚快讯", func() -> String:
		var n := Game.tonight.size() + (1 if Game.special_day != "" else 0)   # 特殊日也算一条
		return ("今晚 %d 条，只在今晚有效。点开看。" % n) if n > 0 else "今晚没有快讯。", [slip])
	# 只看不点的东西：仪器、电话（还没解锁的写哪晚解锁）
	for spec in [["Phone", "电话", &"phone", "打给同桌、班主任、宿管，问问本人在哪。"],
			["Pegboard/Thermometer", "测温枪", &"thermometer", "点开，对准它测体温，和卡上体温对照。"],
			["Pegboard/Magnifier", "原图透镜", &"lens", "照出它的真身。每晚只能照一位。"],
			["Shelf/Scanner", "情绪扫描仪", &"scanner", "读它的情绪，和学生卡数值页的情绪对照。"],
			["Shelf/Camera", "拍立得", &"camera", "老员工留下的。好像坏了。"],
			["Shelf/CoinJar", "硬币罐", &"coin_jar", "罐里有 %d 枚硬币。点一下数一数。"]]:
		var node: Sprite2D = get_node(spec[0])
		var area := Control.new()
		area.position = node.position
		area.size = node.texture.get_size()
		area.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(area)
		var tool: StringName = spec[2]
		area.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Game.unlocked(tool):
				area.accept_event()
				area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				if tool == &"coin_jar":
					_count_coins(node)
				else:
					tool_clicked.emit(tool))
		area.mouse_entered.connect(func() -> void:
			area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if Game.unlocked(tool) else Control.CURSOR_ARROW)
		var text: String = spec[3]
		_hover(area, spec[1], func() -> String:
			if not Game.unlocked(tool):
				return "第 %d 晚解锁。" % int(Game.UNLOCK_NIGHT.get(tool, 1))
			return text % Game.coins if tool == &"coin_jar" else text, [node])
	_build_pinup()
	_build_box()
	_build_tip()


## 点硬币罐：罐子上方冒出「N 枚」，往上飘一点再淡掉；卡片开着的话也跟着刷新。
func _count_coins(jar: Sprite2D) -> void:
	Sfx.play(self, &"coin_jar")
	if _tip.visible:
		_tip_hint.text = "罐里有 %d 枚硬币。点一下数一数。" % Game.coins
	var l := _tip_label(Color8(244, 206, 110))
	l.text = "%d 枚" % Game.coins
	l.add_theme_color_override("font_outline_color", Color8(46, 34, 56))
	l.add_theme_constant_override("outline_size", 4)
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED       # 房间是暗的，字不跟着暗
	l.use_parent_material = false
	l.material = m
	add_child(l)
	l.reset_size()
	var size := jar.texture.get_size()
	l.position = jar.global_position - global_position + Vector2((size.x - l.size.x) * 0.5, 10)
	var tw := l.create_tween()
	tw.set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 14, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


# ---------------------------------------------------------------------------
# 悬停预览
# ---------------------------------------------------------------------------

var _tip: PanelContainer
var _tip_title: Label
var _tip_hint: Label


func _hover(area: Control, title: String, hint: Callable, glow: Array) -> void:
	area.mouse_entered.connect(func() -> void:
		for n: CanvasItem in glow:
			n.modulate = Color(1.3, 1.3, 1.3)
		_show_tip(area.get_rect(), title, hint.call()))
	area.mouse_exited.connect(func() -> void:
		for n: CanvasItem in glow:
			n.modulate = Color.WHITE
		_tip.visible = false)


func _build_tip() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_tip = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(CampusBg.PANEL, 0.9)
	style.border_color = Color(0.9, 0.88, 0.85, 0.35)
	style.set_border_width_all(1)
	style.set_content_margin_all(5)
	style.anti_aliasing = false
	_tip.add_theme_stylebox_override("panel", style)
	_tip.material = m
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.use_parent_material = true
	_tip.add_child(box)
	_tip_title = _tip_label(Color(0.95, 0.93, 0.88))
	_tip_hint = _tip_label(Color(0.68, 0.66, 0.64))
	box.add_child(_tip_title)
	box.add_child(_tip_hint)
	add_child(_tip)


func _tip_label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", preload("res://Shared/PixelFont.ttf"))
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.use_parent_material = true
	return l


## 卡片放在东西的正上方；上面放不下就放下面；左右不出画面。
func _show_tip(r: Rect2, title: String, hint: String) -> void:
	_tip_title.text = title
	_tip_hint.text = hint
	_tip.visible = true
	move_child(_tip, -1)
	_tip.reset_size()
	var s := _tip.get_combined_minimum_size()
	var p := Vector2(r.get_center().x - s.x * 0.5, r.position.y - s.y - 3.0)
	if p.y < 4.0:
		p.y = r.end.y + 3.0
	p.x = clampf(p.x, 4.0, 476.0 - s.x)
	p.y = clampf(p.y, 4.0, 266.0 - s.y)
	_tip.position = p.floor()


## 抽屉里有东西：到件灯亮（不受压暗，像真的在发光）。
## 到件时咚一声、小铃一响（在第一页也听得见：抽屉是从管道里弹出来的）。
func set_delivery(on: bool) -> void:
	var lamp: Sprite2D = $Drawer/LampOn
	if on and not lamp.visible:
		Sfx.play(self, &"delivery")
	lamp.visible = on
	if lamp.material == null:
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		lamp.material = m


func _light(n: String, at: Vector2, span: Vector2, color: Color, energy: float, cull: int) -> void:
	var l := PointLight2D.new()
	l.name = n
	l.texture = SOFT
	l.position = at
	l.scale = span / 128.0
	l.color = color
	l.energy = energy
	l.range_item_cull_mask = cull
	add_child(l)


## 墙上的嘉豪签名照：一张拍立得（校园伪人/美术/_工具/小卖部图标.py），买了才贴出来（Game.owned）。
func _build_pinup() -> void:
	var pin := Sprite2D.new()
	pin.name = "Pinup"
	pin.texture = preload("res://Art/shop/prop_jiahao_polaroid.png")
	pin.centered = false
	pin.position = Vector2(250, 212)
	pin.light_mask = LIT_MASK
	add_child(pin)
	var area := Control.new()
	area.position = pin.position
	area.size = pin.texture.get_size()
	area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	area.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			area.accept_event()
			pinup_clicked.emit())
	add_child(area)
	_hover(area, "嘉豪签名照", func() -> String: return "在校门口小卖部买的。点开看。", [pin])
	_pinup = [pin, area]
	Game.owned_changed.connect(_refresh_pinup)     # 连方法不连 lambda：被辞退重载场景后，旧页面的连接跟着自动断开
	Game.night_changed.connect(_refresh_pinup)
	_refresh_pinup()


var _pinup: Array = []


## 老员工的箱子：图是 校园伪人/美术/_工具/老员工箱子.py 画的（40×44），提手挂在洞洞板 (203, 129) 那个孔上，
## 箱子占 x 186～220、y 141～167：不碰放大镜、洞洞板右沿和下面的抽屉。「老员工」三个字写在胶带上。
const BOX_POS := Vector2(184, 127)
const BOX_SHUT: Texture2D = preload("res://Art/room/old_box.png")
const BOX_OPEN: Texture2D = preload("res://Art/room/old_box_open.png")
var _box: Sprite2D


func _build_box() -> void:
	_box = Sprite2D.new()
	_box.name = "OldBox"
	_box.centered = false
	_box.position = BOX_POS
	_box.light_mask = LIT_MASK
	$Pegboard.add_child(_box)
	var tag := Label.new()
	tag.text = "老员工"
	tag.position = Vector2(11, 26.5)                # 箱子图里胶带的位置
	tag.add_theme_font_override("font", preload("res://Shared/PixelFont.ttf"))
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", Color8(92, 70, 64))
	tag.scale = Vector2(0.5, 0.5)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.light_mask = LIT_MASK
	_box.add_child(tag)
	var area := Control.new()
	area.position = BOX_POS + Vector2(2, 0)
	area.size = Vector2(36, 42)
	area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	area.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			area.accept_event()
			box_clicked.emit())
	add_child(area)
	_hover(area, "老员工的箱子", func() -> String:
		return "今天翻过了。明天再来。" if Game.box_night == Game.night else "他留下的。每天能打开一次，看看今天有什么。", [_box])
	Game.night_changed.connect(refresh_box)
	refresh_box()


func refresh_box() -> void:
	_box.texture = BOX_OPEN if Game.box_night == Game.night else BOX_SHUT
	if Game.box_night == Game.night and _tip != null and _tip.visible and _tip_title.text == "老员工的箱子":   # 刚打开：鼠标还停在上面
		_tip_hint.text = "今天翻过了。明天再来。"


func _refresh_pinup() -> void:
	var have := Game.owned.has("jiahao_photo")
	for n: CanvasItem in _pinup:
		n.visible = have


func _apply_unlocks() -> void:
	for tool: StringName in ITEMS:
		var on := Game.unlocked(tool)
		for path: String in ITEMS[tool]:
			_set_mask(get_node(path), LIT_MASK if on else DARK_MASK)
	_bake_dirty = true                  # 照不照补光变了
	_queue_relight()


# ---------------------------------------------------------------------------
# 流畅模式的灯（Settings.smooth）：两盏灯藏起来，亮度按位置烘焙到每样东西上（Shared/light_bake.gd）。
# 灯是死的（不闪），烘一遍就行；解锁变了（照不照补光）、加了新东西（嘉豪签名照……）再烘一遍。
# ---------------------------------------------------------------------------

var _bake := LightBake.new()
var _relight_queued := false
var _bake_dirty := true             # 解锁变了、加了新东西：要整页重烘


func _relight() -> void:
	_relight_queued = false
	var lights := [get_node("TopSpill"), get_node("Fill")]
	for l: PointLight2D in lights:
		l.visible = not Settings.smooth
	if Settings.smooth:
		if _bake_dirty or not _bake.is_baked():
			_bake.bake(self, lights)
			_bake_dirty = false
		_bake.apply()
	else:
		_bake.clear()


func _queue_relight() -> void:
	if not _relight_queued:
		_relight_queued = true
		_relight.call_deferred()


func _on_node_added(n: Node) -> void:
	if n is CanvasItem and is_ancestor_of(n) and not LightBake._unshaded(n):   # 自己发光的（提示卡片这些）不吃灯，不用重烘
		_bake_dirty = true
		if Settings.smooth:
			_queue_relight()


func _set_mask(node: Node, mask: int) -> void:
	if node is CanvasItem:
		(node as CanvasItem).light_mask = mask
	for c in node.get_children():
		_set_mask(c, mask)
