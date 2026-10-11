class_name Tutorial
extends Node

## 教学关（周一第一位来访者）：大笑奶龙，假的。设计见 设计/游戏设计草案.md 第 9 节「教学关」。
## 前任的便利贴一步一步带你把开局的东西用一遍，样样都对；最后它自己笑起来，笑声不对，封存。
##   1 有人来了，看监控        → 等识别读数出来（识别类型：实体）
##   2 去档案搜「大笑奶龙」    → 等打开它的详情页
##   3 点监控画面问它两句      → 等它答完两个问题
##   4 往下翻页，点抽屉        → 等看完申请单（到件灯亮着）
##   5 回去按绿色归档键吧      → 回到第一页一会儿（或者真按了归档）它就开始笑：假笑声
##   6 去「数值」页听声音样本  → 等放了大笑奶龙的声音样本
##   7 掀盖，按封存            → 等按下封存
##   8 抓走了。干得好。
## 点错的时候插一句提醒（nag），过几秒换回当前这句。要点的地方套一个闪框；
## 要点的东西不在当前这一页，就框住切页箭头。
## 调试：Main 的 --step=N 从第 N 步开始（前面的步骤只摆好状态、不等）。

signal finished

const SCREEN := Rect2(16, 16, 242, 212)
const SEARCH := Rect2(283, 27, 150, 15)
const STATS_TAB := Rect2(407, 109, 60, 15)
const SAMPLE_ROW := Rect2(284, 157, 180, 16)
const DRAWER := Rect2(16, 186, 196, 84)
const ARROW := {1: Rect2(343, 244, 64, 26), 2: Rect2(208, 0, 64, 26)}   # 第 1 页往下、第 2 页往上
const FORM := {"name": "大笑奶龙", "date": "2026.01", "kind": "实体", "from": "打拳视频",
	"note": ["申请事由：", "想被更多人", "记住。"], "photo": "res://Art/memes/nailong_calm.png"}

var main: Node
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var step := 0
var _target_page := 0
var _target := Rect2()
var _delivered := false
var _form_seen := false


func setup(m: Node, f: CctvFeed, n: StickyNote, c: Closeup) -> void:
	main = m
	feed = f
	note = n
	closeup = c
	main.page_changed.connect(func(_p: int) -> void: _refresh_ring())
	main.travel_started.connect(func() -> void: note.point(Rect2()))
	var p1: Node = main.get_node("PageMonitors")
	var p2: Node = main.get_node("PageInstruments")
	p1.archive_pressed.connect(_on_archive)
	p1.seal_opened.connect(_on_seal_opened)
	p2.drawer_clicked.connect(_on_drawer)
	p1.archive.detail_opened.connect(_on_detail)
	p1.archive.tab_changed.connect(_on_tab)


func run(start := 1) -> void:
	var p1: Node = main.get_node("PageMonitors")
	var p2: Node = main.get_node("PageInstruments")
	var v := _visitor()
	feed.voice_on_answer = false
	feed.can_ask = false

	step = 1
	note.say("新来的？我是前任。只放真梗进去。有人来了，看监控。")
	_point(1, SCREEN)
	await _wait(1.5, start)
	feed.set_visitor(v)
	if start <= 1:
		await feed.scanned

	step = 2
	note.say("读数：实体。去右边电脑搜「大笑奶龙」，对一对档案。")
	_point(1, SEARCH)
	if start <= 2:
		await _until(func() -> bool: return p1.archive.current >= 0 and p1.archive.memes[p1.archive.current].id == "nailong")

	step = 3
	note.say("照片、时间、类型都对得上。再问它两句：点监控画面。")
	_point(1, SCREEN)
	feed.can_ask = true
	if start <= 3:
		await feed.answered
		await feed.answered

	step = 4
	note.say("回答也没毛病。申请单在抽屉里：往下翻页，点抽屉。")
	_delivered = true
	p2.set_delivery(true)
	_point(2, DRAWER)
	if start <= 4:
		await closeup.closed
	_delivered = false
	p2.set_delivery(false)

	step = 5
	note.say("申请单也对。看来是真的。回去按绿色归档键吧。")
	var ak: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json")).cctv.archive_key
	_point(1, Rect2(ak[0], ak[1], ak[2] - ak[0] + 1, ak[3] - ak[1] + 1))
	if start <= 5:
		await _until(func() -> bool: return main.page == 1 and not main.travelling)
		await _first_of(p1.archive_pressed, 1.8)
	# 揭穿：它自己笑起来，笑声是别人的
	step = 6
	note.hide_note()
	note.point(Rect2())
	feed.voice_on_answer = true
	feed.can_ask = false
	await feed.laugh(2)
	note.say("……等等。这笑声不对。去档案「数值」页，听它的声音样本。")
	_point(1, STATS_TAB if p1.archive.tab != 2 else SAMPLE_ROW)
	feed.can_ask = true
	if start <= 6:
		await _until(func() -> bool: return _sample_heard)

	step = 7
	note.say("不是同一个笑声。它是假的。掀开红键的盖子，按下去。")
	var sk: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json")).cctv.seal
	_point(1, Rect2(sk[0], sk[1], sk[2] - sk[0] + 1, sk[3] - sk[1] + 1))
	if start <= 7:
		await p1.seal_pressed
	await feed.capture()

	step = 8
	_point(0, Rect2())
	note.say("干得好。记住：每一样都要查，声音也是。")
	finished.emit()


# ---------------------------------------------------------------------------

var _sample_heard := false


func _ready() -> void:
	pass


func _on_archive() -> void:
	if step == 5:
		return                                  # 第 5 步就是要你按：按下去那一刻它笑起来
	if step >= 6 and step < 8:
		note.nag("它是假的，别放它进来。")
	elif step < 5:
		note.nag("先别急，还有没查的。")


func _on_seal_opened() -> void:
	if step != 7:
		main.get_node("PageMonitors").close_seal()
		note.nag("先查清楚再封存。" if step < 8 else "已经封存了。")


func _on_drawer() -> void:
	if not _delivered:
		note.nag("抽屉里还没东西。")
		return
	closeup.show_form(FORM)


func _on_detail(id: String) -> void:
	if step == 2 and id != "nailong":
		note.nag("不是这条，找「大笑奶龙」。")


func _on_tab(t: int) -> void:
	if step == 6:
		_point(1, SAMPLE_ROW if t == 2 else STATS_TAB)


func _process(_d: float) -> void:
	if step == 6 and not _sample_heard:
		pass


## 档案电脑放了声音样本（接 archive_ui 的 sample_played）。
func on_sample(id: String) -> void:
	if step == 6 and id == "nailong":
		_sample_heard = true


func _visitor() -> Dictionary:
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/test_visitors.json"))
	for v: Dictionary in all:
		if v.id == "nailong_fake":
			return v.duplicate(true)
	return all[0]


func _point(page: int, r: Rect2) -> void:
	_target_page = page
	_target = r
	_refresh_ring()


func _refresh_ring() -> void:
	if _target_page == 0 or _target.size == Vector2.ZERO:
		note.point(Rect2())
	elif main.page == _target_page:
		note.point(_target)
	else:
		note.point(ARROW[main.page])


func _wait(seconds: float, start: int) -> void:
	if start <= step:
		await get_tree().create_timer(seconds).timeout


func _until(cond: Callable) -> void:
	while not cond.call():
		await get_tree().process_frame


## 等信号或者等够 seconds 秒，哪个先到算哪个。
func _first_of(sig: Signal, seconds: float) -> void:
	var done := [false]
	var fire := func(_a = null) -> void: done[0] = true
	sig.connect(fire, CONNECT_ONE_SHOT)
	get_tree().create_timer(seconds).timeout.connect(fire)
	await _until(func() -> bool: return done[0])
	if sig.is_connected(fire):
		sig.disconnect(fire)
