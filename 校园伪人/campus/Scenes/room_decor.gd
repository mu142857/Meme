extends Node2D

## 门卫室的装饰（只看不点）：两页墙上、外壳上贴的校园小东西。图由 美术/_工具/门卫室换皮.py 生成在 Art/room/。
## 字用 Label 写（像素字体半号，和关注罩的铭牌一样），所有 Label 都不接鼠标，不挡下面能点的东西。
## 第一页（page = 1）：监控屏上沿的红纸标语和美纹纸标签、主机左边贴的值班表、右下角的搪瓷杯、档案电脑下沿的校徽贴纸。
## 第二页（page = 2）：「禁止外来人员入内」牌子、广播喇叭、挂钥匙的板子、来访登记本。
## 夹子条第 2、3 张纸（课程表、值班表）直接在 page_instruments.tscn 里换了贴图，不在这里。

@export var page := 1

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")


func _ready() -> void:
	if page == 1:
		_sprite("slogan", Vector2(26, 4))
		_text("安全第一  人人有责", Vector2(29, 4.5), 13, Color8(250, 232, 200))
		_sprite("tape_label", Vector2(196, 4))
		_text("校门 1号机", Vector2(199, 4.5), 14, Color8(92, 70, 64))
		_sprite("duty_sheet", Vector2(278, 223))
		_text("值班表", Vector2(283, 224.5), 12, Color8(240, 230, 220))
		_sprite("badge", Vector2(318, 205))
		_sprite("mug", Vector2(452, 241))
	else:
		_sprite("horn", Vector2(449, 50))
		_sprite("sign_no_entry", Vector2(362, 150))
		_text("禁止外来人员入内", Vector2(380, 154.5), 18, Color8(176, 56, 52))
		_sprite("badge", Vector2(365, 153))
		# 抽屉和电话之间 (250, 212) 留给小卖部买的嘉豪签名照（page_instruments.gd 的 _build_pinup），别压住
		_sprite("key_board", Vector2(262, 151))
		_text("钥匙", Vector2(279, 153.5), 10, Color8(92, 70, 64))
		_sprite("visitor_log", Vector2(215, 208))
		_text("来访登记", Vector2(219, 218.5), 9, Color8(240, 230, 220))


func _sprite(name_: String, pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://Art/room/%s.png" % name_)
	s.centered = false
	s.position = pos
	add_child(s)


## size 是字号（会缩半显示）：14 → 7 像素高。
func _text(t: String, pos: Vector2, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 0)
	l.scale = Vector2(0.5, 0.5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
