extends Node2D

## 第二页：仪器页。软木板、洞洞板（测温枪、放大镜）、夹子条、搁板（情绪扫描仪、拍立得、硬币罐）、
## 传送抽屉、电话、接线盒和线。图层由 美术/_工具/同步到工程.py 生成在 page_instruments.tscn 里。
##
## 传送抽屉：有东西送到时到件灯亮（set_delivery），点抽屉 → drawer_clicked。
## 软木板：点一下 → cork_clicked（Main 打开馆规，Data/rules.json）。
## 夹子条最右边那张分区对照表：点一下 → units_clicked（Main 打开大图，Data/units.json）。
##
## 深夜的光（Main 里的 CanvasModulate 把整个场景压暗）：
## - 上面的显示器漏下来一片冷光，越往上越亮（TopSpill）。
## - 解锁了的装备再多吃一盏铺满整页的柔光（Fill），能看清；没解锁的不受任何灯光照（light_mask 换掉），就在暗处躺着。
##   哪晚解锁哪样见 Game.UNLOCK_NIGHT；换晚上时（Game.night_changed）重新排一次。

signal drawer_clicked
signal cork_clicked      # 点了软木板：看馆规
signal units_clicked     # 点了分区对照表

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
	_light("Fill", Vector2(240, 150), Vector2(900, 700), Color(0.8, 0.8, 0.95), 0.5, 4)
	Game.night_changed.connect(_apply_unlocks)
	_apply_unlocks()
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
	var cork: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page2.json")).board_cork_big
	var ch := Control.new()
	ch.position = Vector2(cork[0], cork[1])
	ch.size = Vector2(cork[2], cork[3])
	ch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ch.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			ch.accept_event()
			cork_clicked.emit())
	add_child(ch)
	var chart: Sprite2D = $Rail/UnitChart
	var uh := Control.new()
	uh.position = chart.position
	uh.size = chart.texture.get_size()
	uh.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	uh.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			uh.accept_event()
			units_clicked.emit())
	add_child(uh)


## 抽屉里有东西：到件灯亮（不受压暗，像真的在发光）。
func set_delivery(on: bool) -> void:
	var lamp: Sprite2D = $Drawer/LampOn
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


func _apply_unlocks() -> void:
	for tool: StringName in ITEMS:
		var on := Game.unlocked(tool)
		for path: String in ITEMS[tool]:
			_set_mask(get_node(path), LIT_MASK if on else DARK_MASK)


func _set_mask(node: Node, mask: int) -> void:
	if node is CanvasItem:
		(node as CanvasItem).light_mask = mask
	for c in node.get_children():
		_set_mask(c, mask)
