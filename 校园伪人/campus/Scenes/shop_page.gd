class_name ShopPage
extends CanvasLayer

## 一晚结束「去商店」：关了灯的屋里，一台屏幕亮着一个网购页面——老员工开的「老员工小铺」。
## 顶上：浏览器地址栏；橙色店铺抬头（标志、店名、口号、余额、馆长警告）。
## 列表：五样一排的卡片（商品图、名字、价格、已售、「立即抢购」）。点卡片 → 商品详情（大图、说明、买家评价、「立即购买」）。
## 列表能往下拖（鼠标拖、触屏拖、滚轮都行），右边一条细滚动条：上面一排道具，下面一行「收藏品」小标题，
## 再一排收藏品（瓜、奶龙写真、白班调令，Game.SHOP 里 keep 的）。小标题刚好露在可见区的下沿，提示下面还有。
## 拖动超过几像素就算拖，松手时不触发卡片和按键（_dragged）。
## 买到了弹一行「下单成功」；买过的卡片右上角贴「×N」（收藏品数手里有几个，只有一份的买过就写「已拥有」）。
## 角色特批（mumu_pass）一辈子只能买一次：买下弹特批函（Scenes/pass_letter.gd）；买过以后（哪一局都算）按键写「已特批」，点了再打开。
## 商品和规则在 Game.SHOP / Game.buy，这里只管样子。
## 底下「返回」（回字卡；详情页里是回列表）和「下一天」。run() 等玩家点完，返回 "返回" 或 "下一天"。
## 屏幕上盖一层显示器玻璃（Shared/screen_glass.gdshader）：细扫描线、滚动亮带、四角压暗、左上反光。
## 图标：美术/_工具/商店图标.py → Art/shop/。第 155 层，盖在一晚结束的字卡上。

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const ART := "res://Art/shop/"
const GLASS: Shader = preload("res://Shared/screen_glass.gdshader")
const PASS_LETTER: GDScript = preload("res://Scenes/pass_letter.gd")

const ROOM := preload("res://Art/bg/bg_desk.png")            # 小卖部的柜台：教室木桌那张底（原来是前作的深紫）
const BEZEL := [Color8(80, 76, 106), Color8(100, 96, 128), Color8(62, 58, 86)]   # 面、受光边、背光边
const BAR := Color8(54, 52, 76)
const ADDR := Color8(40, 48, 44)
const ORANGE := Color8(222, 112, 70)
const ORANGE_LIT := Color8(236, 136, 92)
const PAGE := Color8(204, 198, 198)
const CARD := Color8(230, 226, 222)
const CARD_HOVER := Color8(242, 238, 234)
const INK := Color8(70, 60, 80)
const DIM := Color8(132, 124, 138)
const PRICE := Color8(214, 84, 56)
const WHITE := Color8(252, 246, 238)
const BADGE := Color8(206, 70, 86)

## 按键颜色：键面、右下暗切面、受光边、键身、字
const KEY_BUY := [Color8(226, 118, 74), Color8(208, 100, 62), Color8(244, 152, 110), Color8(168, 80, 58), Color8(255, 246, 236)]
const KEY_BUY_HOVER := [Color8(240, 136, 90), Color8(222, 116, 76), Color8(252, 172, 130), Color8(178, 88, 62), Color8(255, 250, 244)]
const KEY_PLAIN := [Color8(224, 220, 226), Color8(208, 204, 212), Color8(240, 238, 242), Color8(150, 144, 160), Color8(70, 60, 80)]
const KEY_PLAIN_HOVER := [Color8(238, 234, 240), Color8(222, 218, 226), Color8(250, 248, 252), Color8(160, 154, 170), Color8(50, 42, 60)]
const KEY_OFF := [Color8(188, 182, 186), Color8(178, 172, 178), Color8(200, 194, 198), Color8(146, 140, 150), Color8(132, 124, 138)]
const KEY_DEPTH := 3

const SCREEN := Rect2(10, 8, 460, 254)        # 屏幕里面（外面一圈是显示器边框）
const LIST := Rect2(10, 55, 460, 171)          # 列表的可见区（抬头下面到底栏分隔线），超出的往下拖
const ROW_GAP := 8.0
const DRAG_START := 4.0                        # 按下以后挪超过这么多像素才算拖
const CARD_W := 84.0
const CARD_H := 144.0
const CARD_GAP := 6.0
const PER_ROW := 5

## 每样商品在店里的样子：短名（卡片上放得下）、商品图底色、已售、买家评价（每条不超过一行）。
const INFO := {
	"fake_id": {"short": "检讨书", "tint": Color8(204, 220, 224), "sold": "3.1万",
		"reviews": ["★★★★★ 三千字，校长看哭了。", "★★★☆☆ 只管一个，第二个被逮了。"]},
	"pardon": {"short": "道歉信", "tint": Color8(232, 220, 200), "sold": "1.8万",
		"reviews": ["★★★★★ 手一抖拦了班长，救回来了。", "★★★★☆ 信纸挺香的。"]},
	"liedetector": {"short": "心理热线", "tint": Color8(222, 214, 236), "sold": "9999+",
		"reviews": ["★★★★★ 问一句标一句，不用复查。", "★★★★☆ 准是准，老师说我也在说谎。"]},
	"lookscan": {"short": "读卡器升级", "tint": Color8(206, 226, 214), "sold": "5240",
		"reviews": ["★★★★★ 比我眼睛好使。", "★★★☆☆ 半夜一直滴滴响，有点吓人。"]},
	"unwarn": {"short": "消处分", "tint": Color8(238, 226, 196), "sold": "666",
		"reviews": ["★★★★★ 贵，但是饭碗保住了。", "★★★★★ 校长：？"]},
	"melon": {"short": "保熟的瓜", "tint": Color8(214, 232, 200), "sold": "2.5万",
		"reviews": ["★☆☆☆☆ 华强：吸铁石。", "★☆☆☆☆ 华强：你这瓜不保熟啊！"], "toast": "瓜粒子真是金子做的！硬币 +20。"},
	"nailong_photo": {"short": "奶龙写真", "tint": Color8(222, 214, 198), "sold": "520",
		"reviews": ["★☆☆☆☆ 糊成一片黄，23 块就这？", "★★★★★ 别听楼上的，点开看。"], "toast": "下单成功！已经挂到仪器页墙上了。"},
	"dayshift": {"short": "转正通知", "tint": Color8(248, 232, 196), "sold": "1",
		"reviews": ["★★★★★ 名字金闪闪的，值。", "★☆☆☆☆ 等了三个月，编制还没下来。"], "toast": "转正通知到手！排行榜上，你的名字镀金了。"},
	"mumu_pass": {"short": "角色特批", "tint": Color8(244, 214, 206), "sold": "0",
		"reviews": ["★★★★★ 木木：说到做到。别设计得太难画。", "☆☆☆☆☆ 还没人买到。第一个会是你吗？"], "toast": "特批下来了！截图私信木木。"},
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
# 外壳：屋子、显示器边框、浏览器地址栏、店铺抬头、底栏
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

	# 地址栏
	_label("木城一中 · 校门口小卖部", Vector2(48, 10), Color8(150, 146, 172))
	# 店铺抬头
	_icon("shop_logo", Vector2(18, 31))
	_label("小卖部", Vector2(40, 32), WHITE)
	_label("值班专供，明晚上班前送到门卫室", Vector2(118, 32), Color8(252, 218, 196))
	_icon("shop_coin", Vector2(330, 35))                   # 余额往左让一点：白班调令要攒到三位数
	_coins = _label("", Vector2(343, 32), WHITE)
	_icon("shop_warn", Vector2(404, 35))
	_warns = _label("", Vector2(417, 32), WHITE)
	_refresh_header()

	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_page)
	_note = _label("买的东西管下一晚", Vector2(SCREEN.position.x, 233), DIM, 14, SCREEN.size.x, true, _root)
	_toast = _label("", Vector2(SCREEN.position.x, 233), PRICE, 14, SCREEN.size.x, true, _root)   # 下单成功：暂时顶替上面那句
	_back = _key("← 返回", Rect2(18, 230, 84, 22), KEY_PLAIN, KEY_PLAIN_HOVER, _on_back)
	_key("下一天 →", Rect2(378, 230, 84, 22), KEY_PLAIN, KEY_PLAIN_HOVER, func() -> void: _pick = "下一天")
	var glass := ColorRect.new()                     # 屏幕玻璃：扫描线、滚动亮带、反光（Shared/screen_glass.gdshader），盖在网页最上面
	glass.position = SCREEN.position
	glass.size = SCREEN.size
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.material = ShaderMaterial.new()
	(glass.material as ShaderMaterial).shader = GLASS
	_root.add_child(glass)


func _draw_shell(c: Control) -> void:
	c.draw_texture_rect(ROOM, Rect2(0, 0, 480, 270), false)
	var b := Rect2(4, 2, 472, 266)                                   # 显示器边框：面 + 倒角受光 / 背光
	c.draw_rect(b, BEZEL[0])
	c.draw_rect(Rect2(b.position, Vector2(b.size.x, 2)), BEZEL[1])
	c.draw_rect(Rect2(b.position, Vector2(2, b.size.y)), BEZEL[1])
	c.draw_rect(Rect2(b.position.x, b.end.y - 2, b.size.x, 2), BEZEL[2])
	c.draw_rect(Rect2(b.end.x - 2, b.position.y, 2, b.size.y), BEZEL[2])
	c.draw_rect(SCREEN, PAGE)
	c.draw_rect(Rect2(SCREEN.position, Vector2(SCREEN.size.x, 18)), BAR)                       # 浏览器栏
	for i in 3:
		c.draw_rect(Rect2(16 + i * 8, 14, 5, 5), [Color8(196, 96, 106), Color8(214, 186, 106), Color8(120, 176, 136)][i])
	c.draw_rect(Rect2(42, 11, 270, 13), ADDR)
	c.draw_rect(Rect2(SCREEN.position.x, 26, SCREEN.size.x, 28), ORANGE)                      # 店铺抬头
	c.draw_rect(Rect2(SCREEN.position.x, 26, SCREEN.size.x, 2), ORANGE_LIT)
	c.draw_colored_polygon(PackedVector2Array([                                              # 抬头右边一块暗切面
		Vector2(300, 54), Vector2(SCREEN.end.x, 30), Vector2(SCREEN.end.x, 54)]), Color8(210, 102, 64))
	c.draw_rect(Rect2(SCREEN.position.x, 226, SCREEN.size.x, 1), Color8(184, 178, 182))       # 底栏分隔
	c.draw_rect(Rect2(SCREEN.position.x, 227, SCREEN.size.x, SCREEN.end.y - 227), Color8(194, 188, 190))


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
	var keeps: Array = Game.SHOP.filter(func(it: Dictionary) -> bool: return it.get("keep", false))
	var y := _row(tools, 4.0)
	_label("收藏品：买了一直留着", Vector2(8, y + 2), INK, 14, 0, false, _content)
	var rule := ColorRect.new()                                         # 小标题右边一道分隔线
	rule.color = Color8(184, 178, 182)
	rule.position = Vector2(150, y + 8)
	rule.size = Vector2(LIST.size.x - 166, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(rule)
	y = _row(keeps, y + 20.0)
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
		card.draw_rect(Rect2(Vector2.ZERO, card.size), CARD_HOVER if hover[0] else CARD)
		card.draw_rect(Rect2(0, card.size.y - 2, card.size.x, 2), Color8(186, 180, 186))    # 卡片下沿背光
		card.draw_rect(Rect2(4, 4, CARD_W - 8, 50), info.get("tint", CARD)))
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
	_icon("shop_" + str(it.id), Vector2(22, 9), card)
	_badge(it, card, Vector2(CARD_W - 26, 6))
	_label(str(info.get("short", it.name)), Vector2(0, 57), INK, 14, CARD_W, true, card)
	_price(Game.price_of(it), Vector2(0, 74), card, CARD_W)
	_label("已售 " + str(info.get("sold", "")), Vector2(0, 101), DIM, 14, CARD_W, true, card)
	_buy_key(it, Rect2(8, 120, CARD_W - 16, 20), "立即抢购", card)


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
		return "已拥有"
	if Game.ordered(str(it.id)):
		return "已下单"
	if it.id == "unwarn" and Game.warnings <= 0:
		return "没有警告"
	if Game.coins < Game.price_of(it):
		return "硬币不够"
	return ""


func _buy(it: Dictionary) -> void:
	var raw: bool = it.id == "melon" and Game.owned.has("melon")     # 第二个起的瓜：生瓜蛋子，不返金子
	var pass_item: bool = it.id == "mumu_pass"
	if (pass_item and not Achievements.special_pass.is_empty()) or not Game.buy(str(it.id)):   # 特批一辈子一张
		Sfx.play(self, &"buy_fail")
		return
	Sfx.play(self, &"buy")
	if pass_item:
		Achievements.grant_pass()                 # 先记下特批，下面成就解锁时的云存档就带上它
	Achievements.note_bought("melon_raw" if raw else str(it.id))
	var toast := "校长警告 -1，马上生效。" if it.id == "unwarn" else "下单成功！明晚上班前送到。"
	if raw:
		toast = "买到生瓜蛋子了。一枚金子都没有。"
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
	var box := ColorRect.new()                                         # 商品大图
	box.color = info.get("tint", CARD)
	box.position = Vector2(20, 62)
	box.size = Vector2(108, 108)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(box)
	var big := _icon("shop_" + id, Vector2(34, 76))
	big.scale = Vector2(2, 2)
	_badge(it, _page, Vector2(102, 66))
	_buy_key(it, Rect2(20, 178, 108, 24), "立即购买", _page)

	var x := 144.0
	var w := SCREEN.end.x - x - 10
	_label(str(it.name), Vector2(x, 60), INK, 28)
	_price(Game.price_of(it), Vector2(x, 92), _page, 0, false)
	var price_w := FONT.get_string_size(str(Game.price_of(it)), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	_label("已售 " + str(info.get("sold", "")), Vector2(x + maxf(60, price_w + 30), 100), DIM)
	var desc := _label(str(it.desc), Vector2(x, 124), INK, 14, w)
	desc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_label("买家评价", Vector2(x, 160), INK)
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
