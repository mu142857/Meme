class_name CampusBg
extends RefCounted

## 校园版的整页底（作者 2026-10-23：「那个紫色的背景是不是用过太多次了？」前作每个弹窗、字卡、页面都是同一块深紫）。
## 三张成套的像素底图（美术/_工具/校园底图.py 画的，480×270、同一种木框和颗粒）：
##   BOARD 黑板：字卡（快讯、来电、看看错在哪、考评、辞退）、排行榜
##   DESK  教室木桌：成绩单、小卖部、仪器页、请假条特写
##   CORK  公告栏软木板：老员工的便利贴、校长通知、成就页
## 小面板和半透明遮罩（设置、成就提示条、问话列表、悬停提示、特批函下面那层）用黑板绿 PANEL / 木色 SHADE，和底图是一套。

const BOARD := "res://Art/bg/bg_blackboard.png"
const DESK := "res://Art/bg/bg_desk.png"
const CORK := "res://Art/bg/bg_cork.png"
## 黑板绿的小面板底（设置菜单、成就解锁条、问话列表、悬停提示）
const PANEL := Color8(24, 44, 36, 240)
## 木色的半透明遮罩（特批函盖在小卖部上面时）
const SHADE := Color8(30, 21, 16, 220)


## 一整页的底：铺满、像素放大不糊、不挡点击。
static func make(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
