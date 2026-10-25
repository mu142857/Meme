extends Node

## 主场景：两页都常驻（切到第二页时，第一页的监控画面和来访者照样在走），一次只显示一页。
## 切页照搬《不散》House.travel 没有手绘过场时的做法：黑幕 0.25 秒淡入，换页，再 0.25 秒淡出。
## 切页只能点箭头（没有键盘切页）。切页途中箭头不响应，齿轮也藏起来（加进 Settings.HIDE_GROUP），免得暂停在一半。
##   第一页（显示器）往下 → 第二页（仪器）；第二页往上 → 第一页。
## 第一页底边正中是监控屏的封存键，所以往下的箭头放在右边主机的下半截上。
## 开场：全黑，监控屏亮起来、黑板进度条开机，然后档案电脑亮起来；右边档案电脑上出开始菜单（Scenes/title_menu.gd），
## 这时进不了第二页。「开始教学」→ 教学关（Scenes/tutorial.gd），教完接正式夜班；「直接开始」→ 正式夜班（Scenes/night.gd）。
## 一局里从设置点「返回主菜单」：游戏停在原处（暂停），切回第一页，便利贴、近看、切页箭头先藏起来，开始菜单回到档案电脑上，
## 多一个「继续游戏」（从停下的地方接着玩）；这时选开始教学 / 直接开始就是重开一局（Game.pending_start + 重载场景）。
## 声音：开机不要声音（没有音乐、没有音效）。背景音乐是 NightMusic：开始菜单、一晚结束的字卡和商店放「原版」唱片；
## 一局里跟着监控画面切到的单元走（A、B、C、E 各一版唱片，D 是唱机断电后的紧张声，F 禁区是《不散》原版的紧张声）。
## 下一晚开灯时音乐淡出，开完机再按单元淡入。
## 屋里的底噪是 RoomTone（风扇跟着显示器电源走）。开机、关机、关灯、开灯的音效在这里放（Shared/sfx.gd）。
## 开发者模式：F8（或 Cmd+Shift+8、按住 8 一秒）开关，见 Shared/dev_panel.gd。
## 调试截图：Godot --path . -- --shot=<png 路径> [--page=2] [--step=N] [--wait=秒] [--no-tutorial]，截完自动退出。

const FADE_TIME := 0.25
const PAGES := {
	1: {"exits": {&"down": "仪器"}, "at": {&"down": Vector2(375, 257)}},
	2: {"exits": {&"up": "显示器"}, "at": {}},
}

signal page_changed(page: int)
signal travel_started

const NIGHT_COLOR := Color(0.3, 0.31, 0.38)   # 平时房间的暗度（main.tscn 里 Night 的颜色）

var page := 1
var travelling := false
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var tutorial: Tutorial
var night: Night
var title: TitleMenu
var room_tone: RoomTone
var music: NightMusic
var _in_run := false        # 已经开局了（教学或夜班）
var _hidden_layers: Array[CanvasLayer] = []
var _nav_was_enabled := true

@onready var _pages := {1: $PageMonitors, 2: $PageInstruments}
@onready var _nav: NavArrows = $NavArrows
@onready var _fade: ColorRect = $Fade/Black


func _ready() -> void:
	_nav.pressed.connect(_on_nav)
	room_tone = RoomTone.new()
	add_child(room_tone)
	room_tone.set_power(true, 0.0)       # 开机的时候 _boot 会先关掉再慢慢起来
	music = NightMusic.new()
	add_child(music)
	feed = CctvFeed.new()
	$PageMonitors.add_child(feed)
	feed.unit_changed.connect(_on_unit)
	feed.visitor_changed.connect(music.set_visitor)
	note = StickyNote.new()
	add_child(note)
	closeup = Closeup.new()
	add_child(closeup)
	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.setup(self, feed, note, closeup)
	night = Night.new()
	add_child(night)
	night.setup(self, feed, note, closeup)
	night.set_process(false)
	add_child(DevPanel.new())            # F8：开发者模式，摊开现在这位的谜底（debug 版才有）
	$PageMonitors.archive.sample_played.connect(tutorial.on_sample)
	$PageInstruments.tool_clicked.connect(_open_tool)          # 第二页的仪器
	$PageInstruments.cork_clicked.connect(func(key: String) -> void:     # 软木板上的一张纸条 / 一张照片
		var it: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Data/rules.json")).items[key]
		if it.type == "note":
			closeup.show_note(str(it.title), it.lines, str(it.color))
		else:
			closeup.show_photo("res://Art/feed/feed_corridor_%s.png" % it.unit, str(it.meme), it.caption))
	$PageInstruments.bulletin_clicked.connect(func() -> void:  # 夹子条上的今夜快讯
		var ls: Array = NightRules.lines() if not Game.tonight.is_empty() or not Game.calls.is_empty() or Game.special_day != "" else [Weather.bulletin(), "今晚没有别的快讯，照校规来。"]
		for c: Dictionary in Game.calls:                         # 校园版：班主任打来过的电话也记在这张纸上
			if c.get("rang", false):
				ls.append(str(c.short))
		closeup.show_paper("今晚快讯（第 %d 晚）" % Game.night, ls))
	$PageInstruments.units_clicked.connect(func() -> void:     # 夹子条上的分区对照表
		closeup.show_timetable(Game.timetable))       # 校园版：今晚安排表
	$PageInstruments.pinup_clicked.connect(closeup.show_pinup)  # 墙上的嘉豪签名照（小卖部收藏品）
	_show(page)
	Settings.to_title.connect(_back_to_title)
	Settings.can_return_to_title = false
	if Game.pending_start != "":            # 从主菜单重开的一局：不开机、不出开始菜单
		music.play(1.5)
		var mode := Game.pending_start
		Game.pending_start = ""
		_booted()
		if mode == "tutorial":
			_start_tutorial(1)
		else:
			_start_night()
		return
	var start := 1
	var run_tutorial := true
	var boot := true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--step="):
			start = int(arg.trim_prefix("--step="))
			boot = false
		elif arg == "--no-tutorial":
			run_tutorial = false
			boot = false
		elif arg == "--page=2":
			boot = false
		elif arg == "--night":
			boot = false
		elif arg.begins_with("--night="):
			boot = false
			Game.night = int(arg.trim_prefix("--night="))
	var direct: bool = Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--night"))
	var to_title := run_tutorial and start <= 1 and not direct
	_debug_shot()
	if to_title:
		_show_title()          # 先摆在黑屏底下，屏幕一亮就是开始菜单
	if boot:
		await _boot()
	else:
		music.play(1.5)
	_booted()
	if direct:
		_start_night()
	elif run_tutorial and start > 1:
		_start_tutorial(start)


## 进到开始菜单了（或者直接开局了）：告诉网页壳这次启动成功（bilibili/shell.html 的安全启动计数清零）。
## 启动时存档读不出来（index.js 读 IndexedDB 8 秒超时，export_web.sh 的补丁）：提示这次的进度存不下来、怎么救。
func _booted() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.memeBooted && window.memeBooted()", true)
	if str(JavaScriptBridge.eval("window.memeIdbStuck ? 'y' : 'n'", true)) == "y":
		note.nag("手机浏览器的存储卡住了：这次能玩，但进度存不下来。彻底关掉 App（从后台划掉）再打开就好。", 9.0)


## 开始菜单：盖在档案电脑屏幕上，切页箭头先收起来。resume = true 是一局里叫回来的（多一个「继续游戏」）；
## 不是一局里叫回来、但有存档（Cloud.has_run）时也有「继续：第 N 天」。
func _show_title(resume := false) -> void:
	_nav.set_exits({})
	_nav.enabled = false
	title = TitleMenu.new()
	title.can_continue = resume or Cloud.has_run()
	title.saved_night = 0 if resume or not Cloud.has_run() else Cloud.run_night()   # 存档里的一局：「继续：第 N 天」
	title.process_mode = Node.PROCESS_MODE_ALWAYS     # 叫回来的时候游戏是暂停的，菜单还要能点
	title.position = $PageMonitors.archive.position
	$PageMonitors/Archive.add_child(title)
	title.start_tutorial.connect(_leave_title.bind("tutorial"))
	title.start_game.connect(_leave_title.bind("night"))
	title.continue_game.connect(_leave_title.bind("continue"))
	title.show_credits.connect(_show_credits)
	music.set_unit(NightMusic.ORIGINAL)


## 开始菜单「开发人员」：左边监控屏变绿，一页页打出制作和感谢；这期间监控画面停在空走廊（来访者先藏起来）。
var _credits: CreditsView


func _show_credits() -> void:
	if _credits != null and is_instance_valid(_credits):
		return
	_credits = CreditsView.new()
	var p1 := $PageMonitors
	if get_tree().paused:                          # 一局里叫回来的菜单：游戏停着，监控屏的花屏要动，只让这一页动、键先锁上
		var keys: bool = p1.keys_enabled
		p1.keys_enabled = false
		p1.process_mode = Node.PROCESS_MODE_ALWAYS
		_credits.closed.connect(func() -> void:
			# closed 是在花屏最花的时候发的，后半截（花屏退掉）还没走完：等它走完再让这一页停下，不然监控一直花着
			await get_tree().create_timer(CctvFeed.BURST_TIME * 0.5 + 0.05, true).timeout
			if title == null:                      # 等的这一下已经点了「继续」（重启那边自己管这一页）
				return
			p1.process_mode = Node.PROCESS_MODE_INHERIT
			p1.keys_enabled = keys, CONNECT_ONE_SHOT)
	_credits.open(feed)
	if title != null:                              # 右边屏幕换成演示时的那一页：页码、下一页、返回（别的键先收起来）
		title.show_credits_side(_credits)


## 设置里点了「返回主菜单」：游戏停住，切回第一页，盖在上面的东西先藏起来，开始菜单淡入。
func _back_to_title() -> void:
	if title != null:
		return
	get_tree().paused = true
	Settings.can_return_to_title = false
	_nav_was_enabled = _nav.enabled
	if page != 1:
		_show(1)
	_hidden_layers.clear()
	var layers: Array = [note, closeup, tutorial.mask]          # 教学的遮罩在开始菜单上面，不藏就点不动菜单
	if _tool_view != null and is_instance_valid(_tool_view):   # 开着的仪器页（第 140 层）也盖在菜单上面
		layers.append(_tool_view)
	for layer: CanvasLayer in layers:
		if layer.visible:
			layer.visible = false
			_hidden_layers.append(layer)
	feed.set_standby(true)                 # 监控上只剩空走廊，读数回到待机
	$PageMonitors.hold_readout(true, "待机中")
	_show_title(true)
	title.modulate.a = 0.0
	title.create_tween().tween_property(title, "modulate:a", 1.0, 0.3)


## 离开开始菜单。mode："continue" 接着玩，"tutorial" / "night" 开局（已经在一局里了就重开）。
func _leave_title(mode: String) -> void:
	if title == null or title.locked:       # 已经选过了（连点两下）：不再处理第二次
		return
	title.locked = true
	add_to_group(Settings.HIDE_GROUP)       # 淡出这 0.3 秒里齿轮、Esc 不响应：这时打开设置，关掉时会把游戏又停住（没有开始菜单可点，卡死）
	if _in_run and mode != "continue":
		Game.reset_run()
		Game.pending_start = mode
		get_tree().paused = false
		Game.restart_scene()                # 不用 reload_current_scene：旧教学关的协程会空转卡死（见 Game.restart_scene）
		return
	var tw := title.create_tween()
	tw.tween_property(title, "modulate:a", 0.0, 0.3)
	await tw.finished
	title.queue_free()
	title = null
	remove_from_group(Settings.HIDE_GROUP)  # 下面重启的话 _boot 自己再加
	if mode == "continue" and _in_run:            # 一局里叫回来的：游戏还停着，先重启一遍监控（只让显示器这一页动），再接着玩
		var p1 := $PageMonitors
		var keys: bool = p1.keys_enabled
		p1.process_mode = Node.PROCESS_MODE_ALWAYS
		await _boot(true)
		p1.process_mode = Node.PROCESS_MODE_INHERIT
		p1.keys_enabled = keys
		feed.set_standby(false)
		$PageMonitors.hold_readout(false)
		for layer in _hidden_layers:
			layer.visible = true
		_hidden_layers.clear()
		_nav.enabled = _nav_was_enabled
		if _nav_was_enabled:
			_nav.set_exits(PAGES[page].exits, PAGES[page].at)
		Settings.can_return_to_title = true
		music.set_unit(feed.unit)
		get_tree().paused = false
		return
	_nav.enabled = true
	_nav.set_exits(PAGES[page].exits, PAGES[page].at)
	if mode == "continue":                      # 存档里的一局：重启一遍监控，再从存着的那一天开头接着玩
		await _boot(true)
		$PageMonitors.hold_readout(false)
		Cloud.load_run()
		_start_night()
		return
	if Cloud.has_run():                         # 有存档却选了重新开始：存档作废
		Game.reset_run()
	if mode == "tutorial":
		_start_tutorial(1)
	else:
		_start_night()


func _start_tutorial(start: int) -> void:
	_in_run = true
	music.set_unit(feed.unit)
	Settings.can_return_to_title = true
	tutorial.finished.connect(func() -> void:
		await get_tree().create_timer(2.0, false).timeout   # 「干得好」看一眼就开班（原来 4 秒；作者 2026-10-23：等待太长）
		if Packs.hd_mb() > 0.0 and not Packs.hd_ok():  # 网页版默认流畅：告诉玩家能换清晰，要多下载多少
			note.say("嫌图糊？右上角齿轮换成「清晰」，要再下 %.1f MB。" % Packs.hd_mb())
			await get_tree().create_timer(6.0, false).timeout
		note.hide_note()                                # 「干得好」那张也收掉：便利贴在监控左上角，留着会挡住时间
		_start_night(), CONNECT_ONE_SHOT)
	tutorial.run(start)


## 一晚结束：两台显示器老电视关机，然后关灯（整个房间慢慢黑下去）。切页箭头、键都停掉。
func end_night() -> void:
	_nav.enabled = false
	_nav.set_exits({})
	_close_overlays()
	while travelling:                            # 正在切页：等它切完，不然 go_to 直接返回，会停在第二页关灯
		await get_tree().process_frame
	_nav.enabled = false                         # go_to 收尾会把箭头重新打开（切的是 2→1 时下面不会再关）：
	_nav.set_exits({})                           # 再关一次，不然关灯途中还能切去第二页、打开的东西留到下一晚
	_close_overlays()
	if page != 1:
		await go_to(1)
		_nav.enabled = false
		_nav.set_exits({})
	$PageMonitors.keys_enabled = false
	Sfx.play(self, &"crt_off")
	room_tone.set_power(false, 0.6)
	await $PageMonitors.crt_off()
	Sfx.play(self, &"lights_out")
	music.set_unit(NightMusic.ORIGINAL)          # 字卡、商店放原版
	var tw := create_tween()
	tw.tween_property($Night, "color", Color(0.0, 0.0, 0.0), 1.2)
	await tw.finished



## 一晚结束时收起开着的仪器页和特写（最后一位判完那几秒里打开的，不然会一直盖到下一晚）。
func _close_overlays() -> void:
	if _tool_view != null and is_instance_valid(_tool_view):
		_tool_view.close()
	if closeup.is_open:
		closeup.close()

## 下一晚开始：开灯，显示器像开场一样亮起来。
func begin_night() -> void:
	Sfx.play(self, &"lights_on")
	music.stop(0.5)                              # 开机不要声音
	var tw := create_tween()
	tw.tween_property($Night, "color", NIGHT_COLOR, 0.5)
	await tw.finished
	await _boot()


## 点了第二页的一样仪器：打开它的检测页（测温枪、情绪扫描仪、电话、原图透镜）；拍立得是坏的。
var _tool_view: Node


func _open_tool(tool: StringName) -> void:
	if _tool_view != null and is_instance_valid(_tool_view):
		return
	match tool:
		&"thermometer":
			var v := TempView.new()
			add_child(v)
			v.open(feed, night.gen)
			_tool_view = v
		&"camera":                                      # 拍立得是坏的：点了只咔一声，老员工的便利贴说一句
			Sfx.play(self, &"camera_jam")
			note.nag("拍立得坏了，按不下去。")
		&"phone" when not NightRules.find("no_phone").is_empty():   # 今晚电话被教导主任没收了
			Sfx.play(self, &"click")
			note.nag("电话被教导主任没收了，今晚打不了。")
		&"scanner", &"phone", &"lens":                 # 情绪扫描仪、电话、原图透镜（Scenes/tool_page.gd 的子类）
			var page: ToolPage = {&"scanner": ScannerView, &"phone": PhoneView, &"lens": LensView}[tool].new()
			add_child(page)
			page.open(feed, night.gen)
			_tool_view = page


func _start_night() -> void:
	_in_run = true
	music.set_unit(feed.unit)
	Settings.can_return_to_title = true
	night.start()


## 开机：房间暗着，两台显示器黑屏 → 监控屏直接亮起来（不闪），
## 屏上是蓝底开机画面，进度条一格一格走完，花一下切到走廊 → 读数「待机中」→ 档案电脑淡入，上面是开始菜单。
## 期间键点不动、齿轮藏着。
## reboot = true：开始菜单点了「继续」，同一套动画，字换成「重启」。音乐先断掉，开完机再起来；
## 读数窗用 hold_readout 写（一局里叫回来的时候读数窗被按住着，不能把识别结果冲掉），调用的人开完机自己放开。
func _boot(reboot := false) -> void:
	add_to_group(Settings.HIDE_GROUP)
	_nav.enabled = false
	_nav.set_exits({})
	var p1 := $PageMonitors
	p1.keys_enabled = false
	p1.set_power(false)
	room_tone.set_power(false, 0.0)
	p1.archive.reset_home()                     # 档案电脑开机回到首页，不停在上次打开的那一页
	if reboot:
		music.stop(0.3)
	feed.show_boot(reboot)
	if not reboot:
		await get_tree().create_timer(0.2).timeout
	p1.set_screen_power(0, true, 0.3)           # 监控屏直接亮起来，不闪（作者 2026-10-23：开机闪屏去掉）
	room_tone.set_power(true, 0.8)
	if reboot:
		p1.hold_readout(true, "正在重启……")
	else:
		p1.set_readout("正在开机……")
	await feed.run_boot(reboot)
	if reboot:
		p1.hold_readout(true, "待机中")
	else:
		p1.set_readout("待机中")
	await get_tree().create_timer(0.15).timeout
	p1.set_screen_power(1, true, 0.5)
	music.set_unit(NightMusic.ORIGINAL if title != null else feed.unit)   # 开完机：开始菜单放原版，一局里按单元
	music.play(4.0)
	await get_tree().create_timer(0.2).timeout
	if title == null:          # 开始菜单还在的时候，箭头继续收着
		_nav.enabled = true
		_nav.set_exits(PAGES[page].exits, PAGES[page].at)
	p1.keys_enabled = true
	remove_from_group(Settings.HIDE_GROUP)


## 监控切到了另一个单元：一局里（开始菜单不在的时候）音乐跟着换。
func _on_unit(u: String) -> void:
	if _in_run and title == null:
		music.set_unit(u)


func _on_nav(direction: StringName) -> void:
	if direction == &"down" and page == 1:
		go_to(2)
	elif direction == &"up" and page == 2:
		go_to(1)


## 切到第 `to` 页：黑幕淡入、换页、黑幕淡出。
func go_to(to: int) -> void:
	if travelling or to == page:
		return
	travelling = true
	travel_started.emit()
	_nav.enabled = false
	add_to_group(Settings.HIDE_GROUP)
	_nav.set_exits({})
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP    # 切页途中黑幕挡住点击：不会误按到正在淡出的那一页
	await _fade_to(1.0)
	_show(to)
	await _fade_to(0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	travelling = false
	_nav.enabled = true
	remove_from_group(Settings.HIDE_GROUP)


func _show(to: int) -> void:
	page = to
	for n: int in _pages:
		_pages[n].visible = n == to
	_nav.set_exits(PAGES[to].exits, PAGES[to].at)
	if room_tone != null:
		room_tone.set_page(to)
	page_changed.emit(to)


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, FADE_TIME)
	await tween.finished


func _debug_shot() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			path = arg.trim_prefix("--shot=")
		elif arg == "--page=2":
			_show(2)
		elif arg == "--end-night":           # 调试：直接看一晚结束（假装放走了 1 个）
			(func() -> void:                     # 等这一晚 start() 清完计数再改，不然放走的那 1 个被清掉
				night._missed = 1
				night._end()).call_deferred()
		elif arg.begins_with("--end-night="):  # 调试：成绩单截图，--end-night=放走,拦错,判对[,开班前的警告]（每位都记进「看看错在哪」）
			var n := Array(arg.get_slice("=", 1).split(",")).map(func(x: String) -> int: return int(x))
			(func() -> void:
				if n.size() > 3:
					Game.warnings = n[3]
				night._missed = n[0]
				night._wrong = n[1]
				night._correct = n[2]
				Game.coins += n[2] * Game.COIN_PER_RIGHT
				for i in n[0] + n[1] + n[2]:
					var fake: bool = i < n[0] or (i >= n[0] + n[1] and i % 2 == 0)
					var sealed: bool = (i >= n[0] and i < n[0] + n[1]) or (i >= n[0] + n[1] and fake)
					night._records.append({"label": "同学%d" % (i + 1), "sealed": sealed, "fake": fake, "right": i >= n[0] + n[1], "tells": ""})
				night._end()).call_deferred()
		elif arg == "--unfollow":
			Game.following = false
		elif arg == "--tip":                 # 调试：第二页电话的悬停卡片
			var ph: Sprite2D = $PageInstruments/Phone
			$PageInstruments._show_tip.call_deferred(Rect2(ph.position, ph.texture.get_size()), "电话", "第 5 晚解锁。")
		elif arg == "--review":              # 调试：一晚结束的详情页
			night._records = [{"label": "刘泽宇", "sealed": false, "fake": true, "right": false, "tells": "问完要愣很久才答、请假条上的月份不存在"},
				{"label": "王嘉豪", "sealed": true, "fake": false, "right": false, "tells": ""},
				{"label": "高小星", "sealed": true, "fake": true, "right": true, "tells": "学生卡写着从不说「爽」、从不来学校"}]
			var card := EndCard.new()
			add_child(card)
			card._show.call_deferred(["第 1 晚：每一位"] + night._records.map(func(r: Dictionary) -> String: return EndCard._record_line(r)), "", ["返回", "继续"], true)
		elif arg == "--temp-shot":           # 调试：打开测温枪，4 秒后对着画面正中测一下
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				_open_tool(&"thermometer")
				await get_tree().create_timer(0.2).timeout
				var b: Sprite2D = _tool_view._body          # 对着它身体正中测
				var c := b.get_global_transform() * (b.offset + b.texture.get_size() * 0.5)
				_tool_view._measure(c)
				await get_tree().create_timer(0.3).timeout
				_tool_view._measure(TempView.VIEW.position + Vector2(10, 10)))
		elif arg.begins_with("--tool="):     # 调试：4 秒后打开一样仪器（scanner / phone / lens）；加 --tool-click 再替你点一下
			var t := StringName(arg.get_slice("=", 1))
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				var last := "--tool-click=last" in OS.get_cmdline_user_args()   # 电话：等第一位能判了，拨电话本最后一个（同学的是班主任）
				while last and not night._deciding:
					await get_tree().process_frame
				_open_tool(t)
				if not "--tool-click" in OS.get_cmdline_user_args() and not last:
					return
				await get_tree().create_timer(0.3).timeout
				if _tool_view is PhoneView and not _tool_view.visitor().get("contacts", []).is_empty():
					_tool_view._dial(_tool_view.visitor().contacts.back() if last else _tool_view.visitor().contacts[0])
				elif _tool_view is LensView:
					var b: Sprite2D = _tool_view._mirror.body
					var c := b.get_global_transform() * (b.offset + b.texture.get_size() * 0.5)
					_tool_view.debug_point = c - Vector2(0, b.texture.get_size().y * b.global_scale.y * 0.2)
					_tool_view._shine())
		elif arg.begins_with("--fake-save="):  # 调试：假装存档里有一局（开始菜单出「继续：第 N 天」；截图时不写真存档）
			Cloud.run = {"night": int(arg.get_slice("=", 1))}
		elif arg == "--rank":                # 调试：排行榜页
			(func() -> void:
				var page := LeaderboardPage.new()
				add_child(page)
				page.open()).call_deferred()
		elif arg == "--to-title":            # 调试：6 秒后（来访者已经在监控里）返回主菜单；加 --resume 再过 1.5 秒点继续
			get_tree().create_timer(6.0).timeout.connect(func() -> void:
				_back_to_title()
				if "--resume" in OS.get_cmdline_user_args():
					await get_tree().create_timer(1.5, true).timeout
					_leave_title("continue"))
		elif arg == "--bulletin":            # 调试：8 秒后（开班的快讯字卡点掉以后）切到第二页，点开夹子上的今夜快讯
			get_tree().create_timer(8.0).timeout.connect(func() -> void:
				_show(2)
				$PageInstruments.bulletin_clicked.emit())
		elif arg.begins_with("--credits"):   # 调试：开发人员（--credits=2 翻到第 2 页）
			var pg := int(arg.get_slice("=", 1)) if "=" in arg else 1
			(func() -> void:
				while not Settings.can_open():     # 等开机走完、开始菜单能点了（玩家也只能这时候点）
					await get_tree().process_frame
				await get_tree().create_timer(0.5).timeout
				_show_credits()
				for i in pg - 1:                   # 真的「点」监控屏中间（走正常的输入，和玩家点一样）
					await get_tree().create_timer(1.2).timeout
					for pressed in [true, false]:
						var ev := InputEventMouseButton.new()
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.pressed = pressed
						ev.position = feed._screen.get_center()
						get_viewport().push_input(ev, true)
			).call_deferred()       # lambda 以循环结尾：右括号单独一行
		elif arg == "--seal-first":          # 调试：第一位一能判就封存（看封存以后直接切到下一位的前摇）
			(func() -> void:
				while not night._deciding:
					await get_tree().process_frame
				night._on_seal()).call_deferred()
		elif arg.begins_with("--buffs="):    # 调试：假装昨晚在商店买了这些（--buffs=lookscan,liedetector,fake_id）
			for id in arg.get_slice("=", 1).split(","):
				Game.bought[id] = int(Game.bought.get(id, 0)) + 1
		elif arg.begins_with("--achieve="):  # 调试：解锁这几个成就（逗号分开），看顶上滑下来的提示条；放在 --achievements 前面，成就页里也亮着
			for id in arg.get_slice("=", 1).split(","):
				Achievements.unlock(id)
		elif arg == "--achievements":        # 调试：成就页
			(func() -> void:
				var page := AchievementPage.new()
				add_child(page)
				page.open()).call_deferred()
		elif arg == "--cycle":               # 调试：两周考评字卡
			Game.cycle_judged = 80
			Game.cycle_correct = 69
			var card3 := EndCard.new()
			add_child(card3)
			card3.show_cycle.call_deferred(EndCard.settle_cycle(14))
		elif arg == "--temp":                # 调试：打开测温枪
			_open_tool.call_deferred(&"thermometer")
		elif arg == "--shop":                # 调试：一晚结束的商店（--coins=N 改手里的硬币）
			Game.coins = 9
			for c in OS.get_cmdline_user_args():
				if c.begins_with("--coins="):
					Game.coins = int(c.trim_prefix("--coins="))
			Game.warnings = 2
			var card2 := EndCard.new()
			add_child(card2)
			card2._shop.call_deferred()
		elif arg == "--count-coins":          # 调试：点了硬币罐（配 --page=2）
			Game.coins = 12
			$PageInstruments._count_coins.call_deferred($PageInstruments/Shelf/CoinJar)
		elif arg == "--rules":
			$PageInstruments.cork_clicked.emit.call_deferred("Note1")
		elif arg.begins_with("--cork="):        # 调试：点开软木板上的某一张，例：--cork=Note2
			$PageInstruments.cork_clicked.emit.call_deferred(arg.trim_prefix("--cork="))
		elif arg == "--units":
			$PageInstruments.units_clicked.emit.call_deferred()
		elif arg == "--pinup":               # 调试：墙上贴着嘉豪签名照（加 --pinup-open 再点开看）
			Game.owned["jiahao_photo"] = 1
			Game.owned_changed.emit()
			if "--pinup-open" in OS.get_cmdline_user_args():
				$PageInstruments.pinup_clicked.emit.call_deferred()
		elif arg == "--form":                # 调试：教学关那位同学的请假条
			var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/roster.json")).filter(
				func(x: Dictionary) -> bool: return x.meme == Tutorial.TUT_ID)
			var f: Dictionary = rows[0].form.duplicate(true)
			f["photo"] = rows[0].idle
			closeup.show_form.call_deferred(f)
		elif arg == "--settings":
			Settings.open.call_deferred()
		elif arg == "--to-title":            # 调试：一局里返回主菜单（配 --night）
			_back_to_title.call_deferred()
		elif arg.begins_with("--night="):
			Game.set_night(int(arg.trim_prefix("--night=")))
		elif arg.begins_with("--readout="):      # 调试：读数窗显示一行字（看放不放得下）
			$PageMonitors.set_readout.call_deferred(arg.trim_prefix("--readout="))
		elif arg.begins_with("--unit="):          # 调试：监控换到某个单元的走廊（看叠字清不清楚）
			feed._set_unit.call_deferred(arg.trim_prefix("--unit="))
		elif arg == "--detail":
			$PageMonitors.archive.show_detail(0)
		elif arg.begins_with("--detail="):          # 调试：打开某个人的学生卡（id，比如 --detail=student_021）
			var a: Control = $PageMonitors.archive
			for i in a.memes.size():
				if a.memes[i].id == arg.trim_prefix("--detail="):
					a.show_detail(i)
		elif arg.begins_with("--search="):
			$PageMonitors.archive._search.text = arg.trim_prefix("--search=")
			$PageMonitors.archive._fill_list()
		elif arg == "--og":
			$PageMonitors.archive.show_detail(1)
		elif arg == "--stats":
			$PageMonitors.archive._set_tab(2)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:   # 开班抽完今夜快讯、刷卡记录以后再画一遍（配 --night）
				$PageMonitors.archive._set_tab(2))
		elif arg.begins_with("--quality="):        # 调试：画质 lite / smooth / hd（网页上测极简、流畅、清晰）
			Settings._set_quality(arg.get_slice("=", 1))
			Settings._apply_smooth()
		elif arg == "--form-current":          # 调试：第一位能判了以后，点开抽屉里它的请假条（月考看准考证）
			(func() -> void:
				while not night._deciding:
					await get_tree().process_frame
				night._on_drawer()).call_deferred()
		elif arg.begins_with("--school-shot="):    # 调试：第一位能判了以后，电脑翻到它的学生卡第 tab 页；问「问学校」第 q 句，答完把那组问题列表打开
			var qt := arg.trim_prefix("--school-shot=").split(",")
			(func() -> void:
				while not night._deciding:
					await get_tree().process_frame
				if "--mate-switch" in OS.get_cmdline_user_args():   # 两人同框：先换到另一位再问
					while feed.talking or not feed.can_ask:
						await get_tree().process_frame
					night._on_mate_clicked()
					await get_tree().create_timer(3.5).timeout
				var v: Dictionary = feed.visitor
				var a: Control = $PageMonitors.archive
				var qs: Array = v.get("school_qs", [])
				var q := ""                                       # 第一项是问题原文（不是数字）也行：--school-shot=你练了多久了？,0
				if not qt[0].is_valid_int():
					q = qt[0]
				elif int(qt[0]) >= 0 and int(qt[0]) < qs.size():
					q = qs[int(qt[0])]
				if q != "":
					await feed.ask(q)
					while feed.talking:
						await get_tree().process_frame
					feed._caption.text = str(v.answers.get(q, ""))   # 答完的字幕留着（截图要看得见）
					feed._caption.add_theme_color_override("font_color", Color.WHITE)
				if qt[0].is_valid_int() and int(qt[0]) < 0 and str(v.get("pair_greet", "")) != "":   # 不问：字幕留着它进门说的那句（同桌结伴）
					feed._caption.text = str(v.pair_greet)
					feed._caption.add_theme_color_override("font_color", Color.WHITE)
				for i in a.memes.size():
					if a.memes[i].id == str(v.meme):
						a.show_detail(i)
				a._set_tab(int(qt[1]) if qt.size() > 1 else 0)
				if qt.size() > 2 and qt[2] == "nomenu":         # 第三项 nomenu：不开列表（看胸口的号码布）
					return
				feed.toggle_menu()
				feed._menu_group = "" if qt.size() > 2 else CctvFeed.GROUP_SCHOOL   # 第三项（随便写）：列表停在第一层
				feed._fill_menu()).call_deferred()
		elif arg == "--hover":
			_nav._on_hover(_nav.DIRECTIONS[3 if page == 1 else 2], true)
	if path.is_empty():
		return
	var wait := 0.4
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wait="):
			wait = float(arg.trim_prefix("--wait="))
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
