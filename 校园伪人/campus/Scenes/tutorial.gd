class_name Tutorial
extends Node

## 教学关（第一晚第一位）：冒充嘉欣（TUT_ID，四个嘉欣里的郭嘉欣）的伪人（名字、班级、班主任从 Data/memes.json 读）。
## 作者 2026-10-23：「教学关是嘉欣如何？」嘉欣是女版嘉豪：一身黑、口罩不摘、觉得自己很酷，台词照她的样子说。
## 第 2 天真嘉欣照常来（VisitorGen.special_base 第 2 天固定挑 TUT_ID 这一位），进门说「昨晚有人冒充我？」。
## 老员工的便利贴一步一步带你把开局的东西用一遍，样样都对；最后它自己说漏嘴，说的班主任和学生卡对不上，拦下。
##   1 有人来了，看监控          → 等识别读数出来（识别类型：人类）
##   2 去电脑搜它的名字          → 等打开它的学生卡
##   3 点监控画面问它两句        → 等它答完两个问题
##   4 往下翻页，点抽屉          → 等看完请假条（到件灯亮着）
##   5 回监控屏                 → 它主动问「看什么看？我没问题吧？」，你选一个回答（选什么都一样）
##   6 它自己说是别的老师班上的   → 去学生卡「档案」页看班主任
##   7 掀盖，按拦下              → 等按下红键
##   8 抓走了。干得好。
## 引导是硬的：每一步只有要点的那块能点（FocusMask 在别处压暗、挡住点击），空格（问话）也只在问话那步有用。要点的地方套一个闪框；要点的东西不在这一页，就只放行切页箭头。
## 学生卡那步：先只能点搜索框打字，搜出来以后被冒充的那位同学那一行也能点，别的条目点不了。
## 打不了字也能过（1.8，玩家：手机上键盘弹不出来，新手教程搜名字过不去）：底下「拼音」「年级」「清空」键和点开的面板也放行，
## 便利贴告诉你点「拼音」选首字母；HELP_AFTER 秒还没搜出来，老员工直接替你填好名字。
## 右上角的齿轮（设置）始终能点。
## 调试：Main 的 --step=N 从第 N 步开始（前面的步骤只摆好状态、不等）。

signal finished

const SCREEN := Rect2(16, 16, 242, 212)
const SEARCH := Rect2(283, 27, 150, 15)
const STATS_TAB := Rect2(407, 109, 60, 15)
const CARD_TAB := Rect2(283, 109, 61, 15)       # 学生卡「档案」页签
const SAMPLE_ROW := Rect2(284, 157, 180, 16)
const DRAWER := Rect2(16, 186, 196, 84)
const ARROW := {1: Rect2(343, 244, 64, 26), 2: Rect2(208, 0, 64, 26)}   # 第 1 页往下、第 2 页往上
const HELP_AFTER := 20.0          # 搜名字那步过了这么久还没搜出来：老员工替你填好
const TUT_ID := "jiaxin_02"       # 被冒充的嘉欣（Data/memes.json 里的学生卡；名字、班主任从那里读）

var main: Node
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var step := 0
var active := false              # 教学关进行中；结束后（正式夜班里）下面这些拦操作的提醒全部不管
var _target_page := 0
var _target := Rect2()
var _focus_fn := Callable()      # 每帧算一次：返回 [第几页, [能点的区域...]]；有它时优先用它
var mask: FocusMask
var _delivered := false
var _name := ""                  # 被冒充的同学叫什么
var _teacher := ""               # 学生卡上的班主任
var _lie := ""                   # 它说漏嘴的那位老师
var _form := {}
var _form_seen := false


func setup(m: Node, f: CctvFeed, n: StickyNote, c: Closeup) -> void:
	main = m
	feed = f
	note = n
	closeup = c
	mask = FocusMask.new()
	add_child(mask)
	var p1: Node = main.get_node("PageMonitors")
	var p2: Node = main.get_node("PageInstruments")
	p1.archive_pressed.connect(_on_archive)
	p1.seal_opened.connect(_on_seal_opened)
	p2.drawer_clicked.connect(_on_drawer)
	p1.archive.detail_opened.connect(_on_detail)
	p1.archive.tab_changed.connect(_on_tab)


func run(start := 1) -> void:
	active = true
	var p1: Node = main.get_node("PageMonitors")
	var p2: Node = main.get_node("PageInstruments")
	var v := _visitor()
	feed.voice_on_answer = false
	feed.can_ask = false

	step = 1
	note.say("新来的？我是上一个看校门的。只放真同学进去。有人来了，看监控。")
	_point(1, SCREEN)
	await _wait(0.4, start)
	if start <= 1:
		await feed.arrive(v)          # 先听到脚步声
		await feed.scanned
	else:
		feed.set_visitor(v)

	step = 2
	note.say("读数：人类。她说她叫%s。去右边电脑搜「%s」，对一对学生卡。打不了字就点「拼音」选 %s。"
			% [_name, _name, p1.archive.initial_of(_name)])
	_focus_fn = _search_focus.bind(p1.archive)
	_help_search(2, p1.archive)
	if start <= 2:
		await _until(func() -> bool: return p1.archive.current >= 0 and p1.archive.memes[p1.archive.current].id == TUT_ID)

	step = 3
	_focus_fn = Callable()
	note.say("照片、班级、入学时间都对得上。口罩她一直不摘。再问她两句：点监控画面。")
	_point(1, SCREEN)
	feed.can_ask = true
	if start <= 3:
		await feed.answered
		await feed.answered

	step = 4
	note.say("回答也没毛病，就是有点冲。请假条在抽屉里：往下翻页，点抽屉。")
	_delivered = true
	p2.set_delivery(true)
	_point(2, DRAWER)
	if start <= 4:
		await closeup.closed
	_delivered = false
	p2.set_delivery(false)

	step = 5
	note.say("请假条也对，班主任签了字。回监控屏，她好像有话要说。")
	_focus_fn = func() -> Array: return [1, [feed.menu_rect()]]   # 它问话时左下角那几个回答（还没出来时哪里都不能点）
	if start <= 5:
		await _until(func() -> bool: return main.page == 1 and not main.travelling)
		await get_tree().create_timer(0.6, false).timeout
		await feed.prompt("看什么看？我没问题吧？", ["……", "确实", "啊对对对", "你很酷"])
	# 揭穿：它自己说漏嘴，说的班主任和学生卡上的不一样
	step = 6
	_focus_fn = Callable()
	note.hide_note()
	_point(1, Rect2())          # 它在说话：哪里都不能点，看着就好
	feed.can_ask = false
	if start <= 6:
		await feed.say("%s让我回来拿东西的。我是%s班上的。酷吧。" % [_lie, _lie], 2.6)
	note.say("……等等。她班主任是谁来着？去电脑翻她的学生卡「档案」页。")
	_focus_fn = func() -> Array:
		var a: Control = p1.archive
		if a.current >= 0 and a.memes[a.current].id == TUT_ID:
			return [1, [] if a.tab == 0 else [CARD_TAB]]
		return _search_focus(a)
	_help_search(6, p1.archive)
	if start <= 6:
		await _until(func() -> bool: return p1.archive.current >= 0 and p1.archive.memes[p1.archive.current].id == TUT_ID and p1.archive.tab == 0)
		await get_tree().create_timer(1.2, false).timeout

	step = 7
	_focus_fn = Callable()
	note.say("学生卡上写的是%s，不是%s。这个嘉欣是假的。掀开红键的盖子，按下去。" % [_teacher, _lie])
	var sk: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json")).cctv.seal
	_point(1, Rect2(sk[0], sk[1], sk[2] - sk[0] + 1, sk[3] - sk[1] + 1))
	if start <= 7:
		await p1.seal_pressed
	await feed.capture()

	step = 8
	_point(0, Rect2())
	note.point(Rect2())          # 闪框只在 _process 里更新，第 8 步 _process 不管了，这里手动收掉（不然一直圈着封存键）
	mask.off()
	main._nav.enabled = true
	feed.can_ask = true
	note.say("干得好。真嘉欣明晚可能会来。记住：每个人说的每一句，都要和学生卡对得上。")
	active = false
	Game.tutorial_done = true
	Achievements.unlock("tutorial")
	finished.emit()


# ---------------------------------------------------------------------------

var _sample_heard := false


func _ready() -> void:
	pass


func _on_archive() -> void:
	if not active:
		return
	if step >= 6 and step < 8:
		note.nag("它是假的，别放它进来。")
	elif step <= 5:
		note.nag("先别急，还有没查的。")


func _on_seal_opened() -> void:
	if not active:
		return
	if step != 7:
		main.get_node("PageMonitors").close_seal()
		note.nag("先查清楚再拦下。" if step < 8 else "已经拦下了。")


func _on_drawer() -> void:
	if not active:
		return
	if not _delivered:
		note.nag("抽屉里还没东西。")
		return
	closeup.show_form(_form)


func _on_detail(id: String) -> void:
	if not active:
		return
	if step == 2 and id != TUT_ID:
		note.nag("不是这条，找「%s」。" % _name)


func _on_tab(_t: int) -> void:
	pass


## 每帧：算出这一步能点哪里 → 遮罩开洞、闪框、放不放行切页和问话。
func _process(_d: float) -> void:
	if not active or step < 1 or step >= 8 or main == null:
		return
	var page_t: int = _target_page
	var rects: Array = [_target] if _target.size != Vector2.ZERO else []
	if _focus_fn.is_valid():
		var f: Array = _focus_fn.call()
		page_t = f[0]
		rects = f[1]
	var arrow_turn: bool = page_t != 0 and page_t != main.page and not rects.is_empty()
	if main.travelling:
		mask.set_holes([])
		note.point(Rect2())
	elif arrow_turn:
		mask.set_holes([ARROW[main.page]])
		note.point(ARROW[main.page])
	else:
		mask.set_holes(rects)
		note.point(rects[rects.size() - 1] if not rects.is_empty() else Rect2())
	main._nav.enabled = arrow_turn and not main.travelling
	feed.can_ask = step == 3 and not arrow_turn and SCREEN in rects     # 第 1 步也指着监控，但那时只是看，点了不出问题列表


## 档案电脑放了声音样本（接 archive_ui 的 sample_played）。
func on_sample(id: String) -> void:
	if not active:
		return
	pass                         # 校园版教学关不听声音样本了（第 6 步看的是学生卡上的班主任）


## 冒充 TUT_ID 的伪人：外表、学生卡、请假条、回答都和真身一样（嘉欣的口气），只有最后说漏嘴的那位老师不对。
func _visitor() -> Dictionary:
	for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json")):
		if m.id == TUT_ID:
			_name = str(m.name)
			_teacher = str(m.file[0]).trim_prefix("班主任：")
	_lie = "李老师" if _teacher != "李老师" else "张老师"
	var gen := VisitorGen.new()
	var base: Array = gen.roster.filter(func(r: Dictionary) -> bool: return r.meme == TUT_ID)
	var v := gen.make_with(base[0], [])
	v["tells"] = ["说漏嘴：班主任说成了%s" % _lie]
	_form = v.form.duplicate(true)
	_form["photo"] = str(v.idle)
	return v


func _point(page: int, r: Rect2) -> void:
	_target_page = page
	_target = r
	_refresh_ring()


func _refresh_ring() -> void:
	pass                         # 闪框和遮罩都在 _process 里每帧更新


func _wait(seconds: float, start: int) -> void:
	if start <= step and is_inside_tree():   # 返回主菜单开新局以后旧教学关不在树里了：别再等（Game.restart_scene）
		await get_tree().create_timer(seconds, false).timeout


func _until(cond: Callable) -> void:
	while is_inside_tree() and not cond.call():   # 不在树里时 get_tree() 是空的，网页上 await 空值立刻返回，会空转卡死
		await get_tree().process_frame


## 等信号或者等够 seconds 秒，哪个先到算哪个。
func _first_of(sig: Signal, seconds: float) -> void:
	var done := [false]
	var fire := func(_a = null) -> void: done[0] = true
	if not is_inside_tree():
		return
	sig.connect(fire, CONNECT_ONE_SHOT)
	get_tree().create_timer(seconds, false).timeout.connect(fire)
	await _until(func() -> bool: return done[0])
	if sig.is_connected(fire):
		sig.disconnect(fire)


## 学生卡列表页能点的地方：底下不用打字的那几个键和面板、搜索框、搜出来以后被冒充的那一行。
## 闪框套在最后一块上（_process），所以搜索框、那一行放在后面。
func _search_focus(a: Control) -> Array:
	var allowed: Array = a.typing_free_rects()
	allowed.append(SEARCH)
	var row: Rect2 = a.row_rect_of(TUT_ID)
	if row.size != Vector2.ZERO:
		allowed.append(row)
	return [1, allowed]


## 搜名字那步过了 HELP_AFTER 秒还没打开她的学生卡、名单里也还没搜出她：老员工替你把名字填进搜索框（手机上键盘怎么都弹不出来也能过）。
func _help_search(at_step: int, a: Control) -> void:
	await get_tree().create_timer(HELP_AFTER, false).timeout
	if not active or step != at_step or a.current >= 0 or a.row_rect_of(TUT_ID).size != Vector2.ZERO:
		return
	a.search_for(_name)
	note.say("打不了字也没事，我替你填好了。点「%s」那一行。" % _name)
