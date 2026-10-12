extends Node

## 主场景：两页都常驻（切到第二页时，第一页的监控画面和来访者照样在走），一次只显示一页。
## 切页照搬《不散》House.travel 没有手绘过场时的做法：黑幕 0.25 秒淡入，换页，再 0.25 秒淡出。
## 切页只能点箭头（没有键盘切页）。切页途中箭头不响应，齿轮也藏起来（加进 Settings.HIDE_GROUP），免得暂停在一半。
##   第一页（显示器）往下 → 第二页（仪器）；第二页往上 → 第一页。
## 第一页底边正中是监控屏的封存键，所以往下的箭头放在右边主机的下半截上。
## 开场：全黑，监控屏闪几下、蓝屏进度条开机，然后档案电脑亮起来；右边档案电脑上出开始菜单（Scenes/title_menu.gd），
## 这时进不了第二页。「开始教学」→ 教学关（Scenes/tutorial.gd），教完接正式夜班；「直接开始」→ 正式夜班（Scenes/night.gd）。
## 一局里从设置点「返回主菜单」：游戏停在原处（暂停），切回第一页，便利贴、近看、切页箭头先藏起来，开始菜单回到档案电脑上，
## 多一个「继续游戏」（从停下的地方接着玩）；这时选开始教学 / 直接开始就是重开一局（Game.pending_start + 重载场景）。
## 调试截图：Godot --path . -- --shot=<png 路径> [--page=2] [--step=N] [--wait=秒] [--no-tutorial]，截完自动退出。

const FADE_TIME := 0.25
const PAGES := {
	1: {"exits": {&"down": "仪器"}, "at": {&"down": Vector2(375, 257)}},
	2: {"exits": {&"up": "显示器"}, "at": {}},
}

signal page_changed(page: int)
signal travel_started

const NIGHT_COLOR := Color(0.3, 0.28, 0.42)   # 平时房间的暗度（main.tscn 里 Night 的颜色）

var page := 1
var travelling := false
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var tutorial: Tutorial
var night: Night
var title: TitleMenu
var _in_run := false        # 已经开局了（教学或夜班）
var _hidden_layers: Array[CanvasLayer] = []
var _nav_was_enabled := true

@onready var _pages := {1: $PageMonitors, 2: $PageInstruments}
@onready var _nav: NavArrows = $NavArrows
@onready var _fade: ColorRect = $Fade/Black


func _ready() -> void:
	_nav.pressed.connect(_on_nav)
	feed = CctvFeed.new()
	$PageMonitors.add_child(feed)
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
	$PageMonitors.archive.sample_played.connect(tutorial.on_sample)
	$PageInstruments.cork_clicked.connect(func() -> void:     # 软木板上的馆规
		var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Data/rules.json"))
		closeup.show_paper(r.title, r.rules))
	$PageInstruments.units_clicked.connect(func() -> void:     # 夹子条上的分区对照表
		closeup.show_units(JSON.parse_string(FileAccess.get_file_as_string("res://Data/units.json"))))
	_show(page)
	Settings.to_title.connect(_back_to_title)
	Settings.can_return_to_title = false
	if Game.pending_start != "":            # 从主菜单重开的一局：不开机、不出开始菜单
		var mode := Game.pending_start
		Game.pending_start = ""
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
	if direct:
		_start_night()
	elif run_tutorial and start > 1:
		_start_tutorial(start)


## 开始菜单：盖在档案电脑屏幕上，切页箭头先收起来。resume = true 是一局里叫回来的（多一个「继续游戏」）。
func _show_title(resume := false) -> void:
	_nav.set_exits({})
	_nav.enabled = false
	title = TitleMenu.new()
	title.can_continue = resume
	title.process_mode = Node.PROCESS_MODE_ALWAYS     # 叫回来的时候游戏是暂停的，菜单还要能点
	title.position = $PageMonitors.archive.position
	$PageMonitors/Archive.add_child(title)
	title.start_tutorial.connect(_leave_title.bind("tutorial"))
	title.start_game.connect(_leave_title.bind("night"))
	title.continue_game.connect(_leave_title.bind("continue"))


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
	for layer: CanvasLayer in [note, closeup]:
		if layer.visible:
			layer.visible = false
			_hidden_layers.append(layer)
	_show_title(true)
	title.modulate.a = 0.0
	title.create_tween().tween_property(title, "modulate:a", 1.0, 0.3)


## 离开开始菜单。mode："continue" 接着玩，"tutorial" / "night" 开局（已经在一局里了就重开）。
func _leave_title(mode: String) -> void:
	if _in_run and mode != "continue":
		Game.reset_run()
		Game.pending_start = mode
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	var tw := title.create_tween()
	tw.tween_property(title, "modulate:a", 0.0, 0.3)
	await tw.finished
	title.queue_free()
	title = null
	if mode == "continue":
		for layer in _hidden_layers:
			layer.visible = true
		_hidden_layers.clear()
		_nav.enabled = _nav_was_enabled
		if _nav_was_enabled:
			_nav.set_exits(PAGES[page].exits, PAGES[page].at)
		Settings.can_return_to_title = true
		get_tree().paused = false
		return
	_nav.enabled = true
	_nav.set_exits(PAGES[page].exits, PAGES[page].at)
	if mode == "tutorial":
		_start_tutorial(1)
	else:
		_start_night()


func _start_tutorial(start: int) -> void:
	_in_run = true
	Settings.can_return_to_title = true
	tutorial.finished.connect(func() -> void:
		await get_tree().create_timer(4.0).timeout
		_start_night(), CONNECT_ONE_SHOT)
	tutorial.run(start)


## 一晚结束：两台显示器老电视关机，然后关灯（整个房间慢慢黑下去）。切页箭头、键都停掉。
func end_night() -> void:
	_nav.enabled = false
	_nav.set_exits({})
	if page != 1:
		await go_to(1)
		_nav.enabled = false
		_nav.set_exits({})
	$PageMonitors.keys_enabled = false
	await $PageMonitors.crt_off()
	var tw := create_tween()
	tw.tween_property($Night, "color", Color(0.0, 0.0, 0.0), 1.2)
	await tw.finished


## 下一晚开始：开灯，显示器像开场一样闪着亮起来。
func begin_night() -> void:
	var tw := create_tween()
	tw.tween_property($Night, "color", NIGHT_COLOR, 1.0)
	await tw.finished
	await _boot()


func _start_night() -> void:
	_in_run = true
	Settings.can_return_to_title = true
	night.start()


## 开机：房间暗着，两台显示器黑屏 → 只有监控屏那一小块忽亮忽灭闪几下（照墙的灯不跟着闪）→ 监控屏亮稳，
## 光慢慢起来，屏上是蓝底开机画面，进度条一格一格走完，花一下切到走廊 → 读数「待机中」→ 档案电脑淡入，上面是开始菜单。
## 期间键点不动、齿轮藏着。
func _boot() -> void:
	add_to_group(Settings.HIDE_GROUP)
	_nav.enabled = false
	_nav.set_exits({})
	var p1 := $PageMonitors
	p1.keys_enabled = false
	p1.set_power(false)
	feed.show_boot()
	await get_tree().create_timer(1.0).timeout
	var lit := false
	for d in [0.05, 0.12, 0.08, 0.3, 0.05, 0.1, 0.12]:      # 亮、灭交替，每段多长
		lit = not lit
		p1.show_screen(0, lit)
		await get_tree().create_timer(d).timeout
	p1.set_screen_power(0, true, 0.6)
	p1.set_readout("正在开机……")
	await feed.run_boot()
	p1.set_readout("待机中")
	await get_tree().create_timer(0.3).timeout
	p1.set_screen_power(1, true, 0.5)
	await get_tree().create_timer(0.4).timeout
	if title == null:          # 开始菜单还在的时候，箭头继续收着
		_nav.enabled = true
		_nav.set_exits(PAGES[page].exits, PAGES[page].at)
	p1.keys_enabled = true
	remove_from_group(Settings.HIDE_GROUP)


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
	await _fade_to(1.0)
	_show(to)
	await _fade_to(0.0)
	travelling = false
	_nav.enabled = true
	remove_from_group(Settings.HIDE_GROUP)


func _show(to: int) -> void:
	page = to
	for n: int in _pages:
		_pages[n].visible = n == to
	_nav.set_exits(PAGES[to].exits, PAGES[to].at)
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
			night._missed = 1
			night._end.call_deferred()
		elif arg == "--unfollow":
			Game.following = false
		elif arg == "--rules":
			$PageInstruments.cork_clicked.emit.call_deferred()
		elif arg == "--units":
			$PageInstruments.units_clicked.emit.call_deferred()
		elif arg == "--form":
			closeup.show_form.call_deferred(Tutorial.FORM)
		elif arg == "--settings":
			Settings.open.call_deferred()
		elif arg == "--to-title":            # 调试：一局里返回主菜单（配 --night）
			_back_to_title.call_deferred()
		elif arg.begins_with("--night="):
			Game.set_night(int(arg.trim_prefix("--night=")))
		elif arg == "--detail":
			$PageMonitors.archive.show_detail(0)
		elif arg.begins_with("--search="):
			$PageMonitors.archive._search.text = arg.trim_prefix("--search=")
			$PageMonitors.archive._fill_list()
		elif arg == "--og":
			$PageMonitors.archive.show_detail(1)
		elif arg == "--stats":
			$PageMonitors.archive._set_tab(2)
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
