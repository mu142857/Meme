class_name ShopPage
extends CanvasLayer

## 一晚结束「去小卖部」：校门口的小卖部，掀开塑料门帘进去。（前作是黑屋里一台屏幕上的网购页面，校园版整个换掉）
## 顶上：塑料门帘的帘头、蓝底白字的灯箱招牌（木城一中 校门口小卖部、余额、校长警告）、一张手写纸板（值班专供……）。
## 中间：靠墙的铁货架，一层一格（商品图摆在搁板上，搁板下面卡着手写价目牌：名字、红马克笔写的价钱、「拿一个」）。
## 点一格 → 商品详情（大图、说明、「大家说」：老板娘和同学的话、「就要这个」）。
## 货架能往下拖（鼠标拖、触屏拖、滚轮都行），右边一条细滚动条：上面一层道具，下面一行「收藏品」小标题，
## 再一层收藏品（冰红茶、嘉豪签名照、角色特批，Game.SHOP 里 keep 的）。小标题刚好露在可见区的下沿，提示下面还有。
## 最底下是小卖部隔壁的公告栏「光荣榜」（Game.SHOP 里 board 的，三好门卫评选）：不是货架上的东西，是一块钉着申请表的软木板，
## 值满 min_night 天才能「交申请表」，评上了两个排行榜上名字变金色（前作白班调令的效果，作者 2026-10-23：金色名字别删，换个卖法）。
## 拖动超过几像素就算拖，松手时不触发格子和按键（_dragged）。
## 买到了弹一行「买好了」；买过的格子右上角贴「×N」（收藏品数手里有几个）。
## 角色特批（mumu_pass）一辈子只能买一次：买下弹特批函（Scenes/pass_letter.gd）；买过以后（哪一局都算）按键写「已特批」，点了再打开。
## 商品和规则在 Game.SHOP / Game.buy，这里只管样子。
## 最下面是冰柜（白柜身、推拉玻璃盖）：「返回」（回字卡；详情页里是回货架）和「下一天」摆在冰柜上。
## run() 等玩家点完，返回 "返回" 或 "下一天"。
## 图标：校园伪人/美术/_工具/小卖部图标.py → Art/shop/（冰红茶、签名照、检讨书……，店标；特批函是 特批函图标.py）。第 155 层，盖在一晚结束的字卡上。

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const ART := "res://Art/shop/"
const PASS_LETTER: GDScript = preload("res://Scenes/pass_letter.gd")

# 颜色：瓷砖墙、铁货架（灰蓝）、蓝灯箱、牛皮纸板、白冰柜。最深只到蓝灰，不用黑。
const WALL := Color8(232, 228, 214)            # 墙上的白瓷砖
const WALL_LINE := Color8(214, 210, 196)       # 瓷砖缝
const SIGN := Color8(46, 92, 156)              # 灯箱招牌
const SIGN_LIT := Color8(70, 120, 184)
const SIGN_DARK := Color8(36, 72, 128)
const STEEL := Color8(150, 166, 178)           # 货架搁板、立柱
const STEEL_LIT := Color8(184, 198, 206)
const STEEL_DARK := Color8(112, 126, 142)
const KRAFT := Color8(214, 186, 140)           # 手写纸板
const KRAFT_DARK := Color8(186, 156, 112)
const TAG := Color8(250, 246, 226)             # 价目牌
const TAG_HOVER := Color8(255, 252, 238)
const CURTAIN := Color(0.78, 0.9, 0.88, 0.32)  # 塑料门帘：半透明、偏薄荷
const FREEZER := Color8(236, 240, 240)
const FREEZER_GLASS := Color8(184, 218, 226)
const INK := Color8(62, 66, 84)
const DIM := Color8(124, 128, 146)
const PRICE := Color8(206, 58, 58)             # 红马克笔
const WHITE := Color8(250, 250, 244)
const BADGE := Color8(206, 58, 58)

## 按键颜色：键面、右下暗切面、受光边、键身、字
const KEY_BUY := [Color8(56, 108, 176), Color8(46, 92, 156), Color8(92, 144, 206), Color8(34, 66, 116), Color8(250, 250, 244)]
const KEY_BUY_HOVER := [Color8(70, 124, 192), Color8(58, 106, 170), Color8(110, 162, 220), Color8(40, 74, 126), Color8(255, 255, 250)]
const KEY_PLAIN := [Color8(236, 230, 214), Color8(222, 214, 196), Color8(250, 246, 234), Color8(170, 160, 140), Color8(62, 66, 84)]
const KEY_PLAIN_HOVER := [Color8(246, 242, 228), Color8(232, 226, 208), Color8(255, 252, 242), Color8(180, 170, 150), Color8(40, 44, 62)]
const KEY_OFF := [Color8(204, 206, 206), Color8(194, 196, 198), Color8(216, 218, 218), Color8(156, 160, 168), Color8(124, 128, 146)]
const KEY_DEPTH := 3

const SCREEN := Rect2(10, 8, 460, 254)        # 店里摆东西的那块（左右是货架立柱）
const LIST := Rect2(10, 55, 460, 171)          # 货架的可见区（招牌下面到冰柜），超出的往下拖
const ROW_GAP := 8.0
const DRAG_START := 4.0                        # 按下以后挪超过这么多像素才算拖
const CARD_W := 84.0
const CARD_H := 144.0
const CARD_GAP := 6.0
const PER_ROW := 5

## 每样商品在店里的样子：短名（价目牌上放得下）、大家说（每条不超过一行，前面写谁说的）。
const INFO := {
	"fake_id": {"short": "检讨书",
		"reviews": ["老板娘：三千字的，校长看哭过。", "高二同学：只管一个，第二个被逮了。"]},
	"pardon": {"short": "道歉信",
		"reviews": ["老板娘：信纸带香味，不加钱。", "保安大叔：手一抖拦了班长，靠它救回来的。"]},
	"liedetector": {"short": "心理热线",
		"reviews": ["心理老师：问一句标一句，别往外说。", "高三同学：准是准，老师说我也在说谎。"]},
	"lookscan": {"short": "读卡器升级",
		"reviews": ["老板娘：比你眼睛好使。", "宿管阿姨：半夜一直滴滴响，有点吓人。"]},
	"unwarn": {"short": "消处分",
		"reviews": ["老板娘：贵是贵，饭碗保住了。", "校长：？"]},
	"icetea": {"short": "冰红茶",
		"reviews": ["老板娘：中了别声张，就这一箱。", "高一同学：我买了五瓶，全是谢谢惠顾。"], "toast": "瓶盖：奖 20 枚硬币！"},
	"jiahao_photo": {"short": "签名照",
		"reviews": ["嘉豪：酷就完事了。", "嘉欣：口罩都没摘，谁知道是不是他本人。"], "toast": "买好了！已经挂到仪器页墙上了。"},
	"dayshift": {"short": "三好门卫",
		"reviews": ["老板娘：光荣榜就贴在我店门口，天天看得见。", "老员工：我值了三年，照片那一栏还空着。"], "toast": "交上去了！你上了光荣榜。"},
	"mumu_pass": {"short": "角色特批",
		"reviews": ["木木：说到做到。别设计得太难画。", "老板娘：还没人买到。第一个会是你吗？"], "toast": "特批下来了！截图私信木木。"},
}

var _root: Control
var _page: Control                 # 列表 / 详情：每次整个重搭
var _coins: Label
var _warns: Label
var _toast: Label
var _note: Label
var _back: Control
var _list: Control                 # 列表的可见区（剪裁）；_content 在里面上下挪
var _content: Control
var _bar: Control                  # 右边的细滚动条
var _scroll := 0.0                 # 往下拖了多少；从详情回来接着在原处
var _content_h := 0.0
var _holding := false              # 在列表里按住了
var _dragged := false              # 这一按已经算拖了：松手时卡片和按键都不认
var _press_y := 0.0
var _press_scroll := 0.0
var _detail := ""                  # 正在看哪样的详情；空的是列表
var _pick := ""
var _toast_tw: Tween
var _letter: CanvasLayer          # 开着的特批函（Scenes/pass_letter.gd）：开着的时候列表别跟着拖


func run() -> String:
	layer = 155
	_build()
	_show_grid()
	for arg in OS.get_cmdline_user_args():          # 调试：--shop-item=lookscan 直接打开详情；--shop-buy 再买一次；--shop-scroll=N 往下拖 N
		if arg.begins_with("--pass-stats="):          # 调试：特批函上「判了、判对」的数，例：--night=47 --pass-stats=560,512 --shop-item=mumu_pass --shop-buy
			Game.judged = int(arg.get_slice("=", 1).get_slice(",", 0))
			Game.correct = int(arg.get_slice("=", 1).get_slice(",", 1))
		if arg.begins_with("--shop-scroll="):
			_set_scroll(float(arg.get_slice("=", 1)))
		if arg.begins_with("--shop-item="):
			var id := arg.get_slice("=", 1)
			_show_detail(id)
			for b in OS.get_cmdline_user_args():           # --shop-buy 买一次，--shop-buy=N 买 N 次
				if b == "--shop-buy" or b.begins_with("--shop-buy="):
					for n in (int(b.get_slice("=", 1)) if "=" in b else 1):
						for it: Dictionary in Game.SHOP:
							if it.id == _detail:
								_buy(it)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.3)
	while _pick == "":
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.25)
	await tw.finished
	queue_free()
	return _pick


# ---------------------------------------------------------------------------
# 外壳：瓷砖墙、货架立柱、门帘、灯箱招牌、手写纸板、冰柜
# ---------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shell := Control.new()
	shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.draw.connect(func() -> void: _draw_shell(shell))
	_root.add_child(shell)

	# 灯箱招牌
	_icon("kiosk_logo", Vector2(20, 5))
	_label("木城一中  校门口小卖部", Vector2(42, 10), WHITE)
	_icon("shop_coin", Vector2(330, 13))                   # 余额往左让一点：三好门卫、角色特批要攒到三位数
	_coins = _label("", Vector2(343, 10), WHITE)
	_icon("shop_warn", Vector2(404, 13))
	_warns = _label("", Vector2(417, 10), WHITE)
	_refresh_header()
	# 招牌下面钉的手写纸板
	_label("值班专供  明晚上班前送到门卫室", Vector2(124, 36), Color8(150, 52, 44))

	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_page)
	_note = _label("买的东西管下一晚", Vector2(SCREEN.position.x, 236), DIM, 14, SCREEN.size.x, true, _root)
	_toast = _label("", Vector2(SCREEN.position.x, 236), PRICE, 14, SCREEN.size.x, true, _root)   # 买好了：暂时顶替上面那句
	_back = _key("← 返回", Rect2(18, 233, 84, 22), KEY_PLAIN, KEY_PLAIN_HOVER, _on_back)
	_key("下一天 →", Rect2(378, 233, 84, 22), KEY_PLAIN, KEY_PLAIN_HOVER, func() -> void: _pick = "下一天")
	var curtain := Control.new()                     # 塑料门帘的帘头：盖在最上面、半透明，不挡点击
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.draw.connect(func() -> void: _draw_curtain(curtain))
	_root.add_child(curtain)


func _draw_shell(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, 480, 270), WALL)                                       # 白瓷砖墙
	for y in range(30, 230, 16):
		c.draw_rect(Rect2(0, y, 480, 1), WALL_LINE)
	for y in range(30, 230, 16):
		for x in range(8 if (y / 16) % 2 == 0 else 0, 480, 16):
			c.draw_rect(Rect2(x, y, 1, 16), WALL_LINE)
	for x in [4.0, 470.0]:                                                          # 货架立柱：面 + 左受光
		c.draw_rect(Rect2(x, 28, 6, 200), STEEL)
		c.draw_rect(Rect2(x, 28, 1, 200), STEEL_LIT)
		c.draw_rect(Rect2(x + 5, 28, 1, 200), STEEL_DARK)
		for y in range(34, 226, 6):                                                  # 立柱上一排挂孔
			c.draw_rect(Rect2(x + 2, y, 2, 2), STEEL_DARK)
	c.draw_rect(Rect2(0, 0, 480, 28), SIGN)                                         # 灯箱：面、上沿受光、下沿背光
	c.draw_rect(Rect2(0, 0, 480, 2), SIGN_LIT)
	c.draw_rect(Rect2(0, 26, 480, 2), SIGN_DARK)
	c.draw_colored_polygon(PackedVector2Array([                                     # 灯箱右边一块暗切面
		Vector2(300, 26), Vector2(480, 4), Vector2(480, 26)]), Color8(42, 84, 146))
	c.draw_rect(Rect2(116, 32, 248, 18), KRAFT)                                     # 手写纸板：一角翘着、底边背光
	c.draw_rect(Rect2(116, 48, 248, 2), KRAFT_DARK)
	c.draw_colored_polygon(PackedVector2Array([Vector2(358, 32), Vector2(364, 32), Vector2(364, 38)]), WALL)
	c.draw_rect(Rect2(119, 33, 3, 3), Color8(196, 70, 70))                          # 图钉
	c.draw_rect(Rect2(0, 228, 480, 42), FREEZER)                                    # 冰柜：白柜身、推拉玻璃盖、一道蓝边
	c.draw_rect(Rect2(0, 226, 480, 4), FREEZER_GLASS)
	c.draw_rect(Rect2(0, 226, 480, 1), Color8(214, 236, 240))
	for x in [120.0, 300.0]:
		c.draw_rect(Rect2(x, 227, 1, 3), Color8(150, 186, 198))
	c.draw_rect(Rect2(0, 258, 480, 3), Color8(90, 144, 196))
	c.draw_rect(Rect2(0, 266, 480, 4), Color8(208, 214, 218))


## 塑料门帘的帘头：招牌下沿挂一排半透明的帘条，长短不齐，左右两边垂得长一点（门口在两边）。
func _draw_curtain(c: Control) -> void:
	for i in 40:
		var x := i * 12.0
		var edge := i == 0 or i == 39             # 最左、最右一条垂到底，挡在货架立柱前面
		var h := (12.0 + float((i * 7) % 5) * 2.0) if not edge else 198.0
		c.draw_rect(Rect2(x + 1, 28, 9, h), CURTAIN)
		c.draw_rect(Rect2(x + 1, 28, 1, h), Color(1, 1, 1, 0.25))


func _refresh_header() -> void:
	_coins.text = "余额 %d" % Game.coins
	_warns.text = "%d/%d" % [Game.warnings, Game.MAX_WARNINGS]


# ---------------------------------------------------------------------------
# 列表
# ---------------------------------------------------------------------------

func _show_grid() -> void:
	_detail = ""
	_clear_page()
	_list = Control.new()
	_list.position = LIST.position
	_list.size = LIST.size
	_list.clip_contents = true
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_list)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(_content)
	var tools: Array = Game.SHOP.filter(func(it: Dictionary) -> bool: return not it.get("keep", false))
	var keeps: Array = Game.SHOP.filter(func(it: Dictionary) -> bool: return it.get("keep", false) and not it.get("board", false))
	var boards: Array = Game.SHOP.filter(func(it: Dictionary) -> bool: return it.get("board", false))
	var y := _row(tools, 4.0)
	_label("收藏品：买了一直留着", Vector2(8, y + 2), INK, 14, 0, false, _content)
	var rule := ColorRect.new()                                         # 小标题右边一道分隔线
	rule.color = Color8(184, 178, 182)
	rule.position = Vector2(150, y + 8)
	rule.size = Vector2(LIST.size.x - 166, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(rule)
	y = _row(keeps, y + 20.0)
	for it: Dictionary in boards:
		y = _board(it, y)
	_content_h = y + 4.0
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size = LIST.size
	_bar.draw.connect(_draw_bar)
	_list.add_child(_bar)
	_set_scroll(_scroll)


## 一排排卡片（每排 PER_ROW 个，居中），从 y 开始；返回排完以后的 y。
func _row(items: Array, y: float) -> float:
	for r in range(0, items.size(), PER_ROW):
		var line := items.slice(r, r + PER_ROW)
		var total := line.size() * CARD_W + (line.size() - 1) * CARD_GAP
		var x0 := floorf((LIST.size.x - total) * 0.5)
		for i in line.size():
			_card(line[i], Vector2(x0 + i * (CARD_W + CARD_GAP), y))
		y += CARD_H + ROW_GAP
	return y


func _max_scroll() -> float:
	return maxf(0.0, _content_h - LIST.size.y)


func _set_scroll(v: float) -> void:
	_scroll = clampf(v, 0.0, _max_scroll())
	if _content != null and is_instance_valid(_content):
		_content.position.y = -roundf(_scroll)
		_bar.queue_redraw()


## 右边一条细滚动条：浅槽 + 深一档的滑块。
func _draw_bar() -> void:
	if _max_scroll() <= 0.0:
		return
	var track := Rect2(LIST.size.x - 5, 3, 3, LIST.size.y - 6)
	_bar.draw_rect(track, Color8(190, 184, 188))
	var h := maxf(16.0, track.size.y * LIST.size.y / _content_h)
	var y := track.position.y + (track.size.y - h) * _scroll / _max_scroll()
	_bar.draw_rect(Rect2(track.position.x, roundf(y), 3, roundf(h)), DIM)


## 列表的拖动和滚轮（在 GUI 之前收到，所以卡片、按键照样能悬停）。
func _input(e: InputEvent) -> void:
	if _detail != "" or _list == null or not is_instance_valid(_list) or is_instance_valid(_letter):
		return
	var m := _list.get_local_mouse_position()
	var inside := Rect2(Vector2.ZERO, LIST.size).has_point(m)
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.pressed and inside and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP):
			_set_scroll(_scroll + (24.0 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -24.0))
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and inside:
				_holding = true
				_dragged = false
				_press_y = m.y
				_press_scroll = _scroll
			elif not mb.pressed:
				_holding = false
				if _dragged:                                  # 等这次松手传完再清，卡片和按键看到的还是「拖过」
					(func() -> void: _dragged = false).call_deferred()
	elif e is InputEventMouseMotion and _holding:
		if absf(m.y - _press_y) > DRAG_START:
			_dragged = true
		if _dragged:
			_set_scroll(_press_scroll - (m.y - _press_y))


func _card(it: Dictionary, at: Vector2) -> void:
	var info: Dictionary = INFO.get(it.id, {})
	var card := Control.new()
	card.position = at
	card.size = Vector2(CARD_W, CARD_H)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := [false]
	var down := [false]
	card.draw.connect(func() -> void:
		card.draw_rect(Rect2(0, 0, CARD_W, 54), Color8(222, 218, 204))                      # 这一格的背板
		card.draw_rect(Rect2(-2, 54, CARD_W + 4, 4), STEEL)                                  # 铁搁板：上沿受光、下沿背光
		card.draw_rect(Rect2(-2, 54, CARD_W + 4, 1), STEEL_LIT)
		card.draw_rect(Rect2(-2, 57, CARD_W + 4, 1), STEEL_DARK)
		card.draw_rect(Rect2(6, 60, CARD_W - 12, 52), TAG_HOVER if hover[0] else TAG)       # 卡在搁板下面的手写价目牌
		card.draw_rect(Rect2(6, 110, CARD_W - 12, 2), Color8(222, 214, 188))
		card.draw_rect(Rect2(CARD_W * 0.5 - 8, 57, 16, 5), Color(0.96, 0.94, 0.8, 0.7)))     # 一截透明胶
	card.mouse_entered.connect(func() -> void:
		hover[0] = true
		card.queue_redraw())
	card.mouse_exited.connect(func() -> void:
		hover[0] = false
		card.queue_redraw())
	card.gui_input.connect(func(e: InputEvent) -> void:            # 松手才开详情：按下去拖动的不算点
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				down[0] = true
			elif down[0]:
				down[0] = false
				if not _dragged:
					Sfx.play(self, &"click")
					_show_detail(str(it.id)))
	_content.add_child(card)
	_icon(_art_of(str(it.id)), Vector2(22, 9), card)
	_badge(it, card, Vector2(CARD_W - 26, 6))
	_label(str(info.get("short", it.name)), Vector2(0, 64), INK, 14, CARD_W, true, card)
	_price(Game.price_of(it), Vector2(0, 80), card, CARD_W)
	_buy_key(it, Rect2(8, 120, CARD_W - 16, 20), "拿一个", card)


## 小卖部隔壁的公告栏：木框软木板，顶上红底黄字「光荣榜」横幅；左边钉一张三好门卫评选申请表（要求、评选费），
## 中间一排往届的照片（剪影）和一个金框空位，右边「上榜后名字是金色的」和「交申请表」。点板子（不是按键）看详情。
const BOARD_H := 110.0


func _board(it: Dictionary, y: float) -> float:
	_label("隔壁公告栏：光荣榜", Vector2(8, y + 2), INK, 14, 0, false, _content)
	var rule := ColorRect.new()
	rule.color = Color8(184, 178, 182)
	rule.position = Vector2(150, y + 8)
	rule.size = Vector2(LIST.size.x - 166, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(rule)
	var w := LIST.size.x - 24
	var b := Control.new()
	b.position = Vector2(8, y + 20)
	b.size = Vector2(w, BOARD_H)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var got := Game.sold_out(it)
	b.draw.connect(func() -> void:
		b.draw_rect(Rect2(0, 0, w, BOARD_H), Color8(150, 112, 78))                          # 木框：面、上左受光、下右背光
		b.draw_rect(Rect2(0, 0, w, 1), Color8(176, 136, 98))
		b.draw_rect(Rect2(0, BOARD_H - 2, w, 2), Color8(118, 84, 58))
		b.draw_rect(Rect2(4, 4, w - 8, BOARD_H - 8), Color8(96, 68, 48))                    # 软木
		for i in 40:
			b.draw_rect(Rect2(6 + (i * 37) % int(w - 12), 6 + (i * 23) % int(BOARD_H - 12), 1, 1), Color8(120, 88, 60))
		b.draw_rect(Rect2(8, 6, w - 16, 18), Color8(196, 52, 52))                          # 红横幅
		b.draw_rect(Rect2(8, 6, w - 16, 1), Color8(224, 92, 84))
		b.draw_rect(Rect2(8, 23, w - 16, 1), Color8(160, 40, 44))
		b.draw_rect(Rect2(10, 30, 150, 72), Color8(250, 248, 238))                          # 申请表
		b.draw_rect(Rect2(10, 100, 150, 2), Color8(222, 218, 204))
		b.draw_rect(Rect2(83, 28, 4, 4), Color8(86, 160, 104))                              # 图钉
		for k in 4:                                                                          # 往届三好门卫的照片 + 留给你的金框
			var px := 172.0 + k * 34.0
			var gold := k == 3
			b.draw_rect(Rect2(px, 36, 28, 34), Color8(246, 206, 96) if gold else Color8(240, 238, 230))
			b.draw_rect(Rect2(px + 2, 38, 24, 26), Color8(70, 60, 54) if gold else Color8(150, 166, 178))
			if not gold:
				b.draw_rect(Rect2(px + 9, 42, 10, 10), Color8(110, 124, 140))                  # 剪影：头、肩
				b.draw_rect(Rect2(px + 5, 54, 18, 10), Color8(110, 124, 140))
			b.draw_rect(Rect2(px + 4, 72, 20, 2), Color8(246, 206, 96) if gold else Color8(200, 190, 170)))   # 名字条
	var down := [false]
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				down[0] = true
			elif down[0]:
				down[0] = false
				if not _dragged:
					Sfx.play(self, &"click")
					_show_detail(str(it.id)))
	_content.add_child(b)
	_label("光  荣  榜", Vector2(0, 8), Color8(250, 214, 90), 14, w, true, b)
	_label("三好门卫评选申请表", Vector2(14, 34), INK, 14, 0, false, b)
	_label("要求：值满 %d 天" % int(it.get("min_night", 0)), Vector2(14, 52), DIM, 14, 0, false, b)
	_label("你已经值了 %d 天" % Game.night, Vector2(14, 68), DIM, 14, 0, false, b)
	_label("评选费 %d 枚" % Game.price_of(it), Vector2(14, 84), PRICE, 14, 0, false, b)
	_label("?" if not got else "你", Vector2(274, 46), Color8(246, 206, 96), 14, 28, true, b)
	_label("上了光荣榜，", Vector2(w - 116, 32), Color8(250, 214, 90), 14, 0, false, b)
	_label("排行榜上的", Vector2(w - 116, 46), Color8(250, 214, 90), 14, 0, false, b)
	_label("名字是金色的", Vector2(w - 116, 60), Color8(250, 214, 90), 14, 0, false, b)
	_buy_key(it, Rect2(w - 116, 78, 104, 22), "交申请表", b)
	return y + 20.0 + BOARD_H + ROW_GAP


## 买过几次：卡片右上角贴一个红「×N」（收藏品数手里有几个）。
func _badge(it: Dictionary, parent: Control, at: Vector2) -> void:
	var have := int((Game.owned if it.get("keep", false) else Game.bought).get(it.id, 0))
	if have <= 0:
		return
	var r := ColorRect.new()
	r.color = BADGE
	r.position = at
	r.size = Vector2(22, 15)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	_label("×%d" % have, at + Vector2(0, 0), WHITE, 14, 22, true, parent)


## 价格：一枚硬币 + 两倍大的数字，整组居中。
func _price(n: int, at: Vector2, parent: Control, width: float, center := true, scale := 1) -> void:
	var s := str(n)
	var tw := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var coin_w := 10.0 * scale
	var x := at.x + (floorf((width - coin_w - 3 - tw) * 0.5) if center else 0.0)
	var coin := _icon("shop_coin", Vector2(x, at.y + 11 - 5 * scale), parent)
	coin.scale = Vector2(scale, scale)
	_label(s, Vector2(x + coin_w + 3, at.y - 2), PRICE, 28, 0, false, parent)


func _buy_key(it: Dictionary, r: Rect2, text: String, parent: Control) -> void:
	if it.id == "mumu_pass" and not Achievements.special_pass.is_empty():       # 批过了（哪一局都算）：点了再看一遍特批函
		_key("查看特批函" if parent == _page else "已特批", r, KEY_PLAIN, KEY_PLAIN_HOVER, _open_letter, parent)
		return
	var why := _why_not(it)
	if why != "":
		_key(why, r, KEY_OFF, KEY_OFF, func() -> void: Sfx.play(self, &"buy_fail"), parent)
	else:
		_key(text, r, KEY_BUY, KEY_BUY_HOVER, func() -> void: _buy(it), parent)


## 买不了的原因（按键上直接写）：已经有了 / 钱不够 / 没有警告可撤。空 = 能买。
func _why_not(it: Dictionary) -> String:
	if Game.sold_out(it):
		return "已上榜" if it.get("board", false) else "已拥有"
	if Game.night < int(it.get("min_night", 0)):
		return "第 %d 天起" % int(it.min_night)
	if Game.ordered(str(it.id)):
		return "买过了"
	if it.id == "unwarn" and Game.warnings <= 0:
		return "没有警告"
	if Game.coins < Game.price_of(it):
		return "硬币不够"
	return ""


func _buy(it: Dictionary) -> void:
	var raw: bool = it.id == "icetea" and Game.owned.has("icetea")   # 第二瓶起的冰红茶：谢谢惠顾，不返硬币
	var pass_item: bool = it.id == "mumu_pass"
	if (pass_item and not Achievements.special_pass.is_empty()) or not Game.buy(str(it.id)):   # 特批一辈子一张
		Sfx.play(self, &"buy_fail")
		return
	Sfx.play(self, &"buy")
	if pass_item:
		Achievements.grant_pass()                 # 先记下特批，下面成就解锁时的云存档就带上它
	Achievements.note_bought("icetea_blank" if raw else str(it.id))
	var toast := "校长警告 -1，马上生效。" if it.id == "unwarn" else "买好了！明晚上班前送到门卫室。"
	if raw:
		toast = "瓶盖：谢谢惠顾。"
	_say(str(INFO.get(it.id, {}).get("toast", toast)) if not raw else toast)
	_refresh_header()
	if _detail != "":
		_show_detail(_detail)
	else:
		_show_grid()
	if pass_item:
		_open_letter()


func _open_letter() -> void:
	if is_instance_valid(_letter):
		return
	_letter = PASS_LETTER.new()
	add_child(_letter)


# ---------------------------------------------------------------------------
# 详情
# ---------------------------------------------------------------------------

func _show_detail(id: String) -> void:
	_detail = id
	_clear_page()
	var it := {}
	for x: Dictionary in Game.SHOP:
		if x.id == id:
			it = x
	var info: Dictionary = INFO.get(id, {})
	var box := ColorRect.new()                                         # 商品大图：摆在一格货架上
	box.color = Color8(222, 218, 204)
	box.position = Vector2(20, 62)
	box.size = Vector2(108, 108)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(box)
	for r: Array in [[Rect2(16, 166, 116, 4), STEEL], [Rect2(16, 166, 116, 1), STEEL_LIT], [Rect2(16, 169, 116, 1), STEEL_DARK]]:
		var plank := ColorRect.new()
		plank.color = r[1]
		plank.position = r[0].position
		plank.size = r[0].size
		plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_page.add_child(plank)
	var big := _icon(_art_of(id), Vector2(34, 76))
	big.scale = Vector2(2, 2)
	_badge(it, _page, Vector2(102, 66))
	_buy_key(it, Rect2(20, 178, 108, 24), "交申请表" if it.get("board", false) else "就要这个", _page)

	var x := 144.0
	var w := SCREEN.end.x - x - 10
	_label(str(it.name), Vector2(x, 60), INK, 28)
	_price(Game.price_of(it), Vector2(x, 92), _page, 0, false)
	var desc := _label(str(it.desc), Vector2(x, 124), INK, 14, w)
	desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_label("大家说", Vector2(x, 160), INK)
	var y := 178.0
	for line: String in info.get("reviews", []):
		_label(line, Vector2(x, y), DIM, 14, w)
		y += 18.0


func _on_back() -> void:
	if _detail != "":
		_show_grid()
	else:
		_pick = "返回"


func _clear_page() -> void:
	for c in _page.get_children():
		c.queue_free()
	_back_label("← 返回列表" if _detail != "" else "← 返回")
	_list = null
	_content = null


func _back_label(s: String) -> void:
	if _back != null:
		(_back.get_child(0) as Label).text = s


func _say(s: String) -> void:
	_toast.text = s
	_toast.modulate.a = 1.0
	_note.modulate.a = 0.0
	if _toast_tw != null:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.5)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tw.tween_property(_note, "modulate:a", 1.0, 0.4)


# ---------------------------------------------------------------------------
# 小零件
# ---------------------------------------------------------------------------

func _label(s: String, at: Vector2, color: Color, size := 14, width := 0.0, center := false, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	if width > 0.0:
		l.custom_minimum_size.x = width
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else (_page if _page != null else _root)).add_child(l)
	return l


## 商品图：校园版新画的叫 kiosk_<id>（小卖部图标.py）；角色特批是 特批函图标.py 画的 shop_mumu_pass。
func _art_of(id: String) -> String:
	return "shop_mumu_pass" if id == "mumu_pass" else "kiosk_" + id


func _icon(name: String, at: Vector2, parent: Control = null) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ART + name + ".png")
	t.position = at
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(parent if parent != null else (_page if _page != null else _root)).add_child(t)
	return t


## 一个按键（照开始菜单的键）：键面 + 右下暗切面 + 受光边，按下去沉一下。
func _key(s: String, r: Rect2, colors: Array, hover_colors: Array, action: Callable, parent: Control = null) -> Control:
	var b := Control.new()
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := {"hover": false, "down": false}
	var l := Label.new()
	l.text = s
	l.size = Vector2(r.size.x, r.size.y - KEY_DEPTH)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	var refresh := func() -> void:
		var c: Array = hover_colors if st.hover else colors
		l.add_theme_color_override("font_color", c[4])
		l.position.y = KEY_DEPTH - 1 if st.down else 0
		b.queue_redraw()
	b.draw.connect(func() -> void:
		var c: Array = hover_colors if st.hover else colors
		var w := b.size.x
		var top := float(KEY_DEPTH - 1 if st.down else 0)
		var bottom := b.size.y - KEY_DEPTH + top
		b.draw_rect(Rect2(0, top, w, b.size.y - top), c[3])
		b.draw_rect(Rect2(0, top, w, bottom - top), c[0])
		b.draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.3, bottom), Vector2(w, top + (bottom - top) * 0.35), Vector2(w, bottom)]), c[1])
		b.draw_rect(Rect2(0, top, w, 1), c[2])
		b.draw_rect(Rect2(0, top, 1, bottom - top), c[2]))
	b.mouse_entered.connect(func() -> void:
		st.hover = true
		refresh.call())
	b.mouse_exited.connect(func() -> void:
		st.hover = false
		st.down = false
		refresh.call())
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			b.accept_event()
			if e.pressed:
				st.down = true
				refresh.call()
			elif st.down:
				st.down = false
				refresh.call()
				if _dragged:                              # 在列表里拖过：松手不算按
					return
				if colors == KEY_PLAIN:
					Sfx.play(self, &"click")
				action.call())
	refresh.call()
	(parent if parent != null else _root).add_child(b)
	return b
