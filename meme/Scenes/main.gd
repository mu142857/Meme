extends Node

## 主场景：两页都常驻（切到第二页时，第一页的监控画面和来访者照样在走），一次只显示一页。
## 切页照搬《不散》House.travel 没有手绘过场时的做法：黑幕 0.25 秒淡入，换页，再 0.25 秒淡出。
## 切页途中箭头不响应，齿轮也藏起来（加进 Settings.HIDE_GROUP），免得暂停在一半。
##   第一页（显示器）往下 → 第二页（仪器）；第二页往上 → 第一页。
## 第一页底边正中是监控屏的封存键，所以往下的箭头放在右边主机的下半截上。
## 开场：全黑，屏幕闪几下，读数窗「正在开机……」，然后亮起来；右边档案电脑上出开始菜单（Scenes/title_menu.gd），
## 这时进不了第二页。「开始教学」→ 教学关（Scenes/tutorial.gd），教完接正式夜班；「直接开始」→ 正式夜班（Scenes/night.gd）。
## 调试截图：Godot --path . -- --shot=<png 路径> [--page=2] [--step=N] [--wait=秒] [--no-tutorial]，截完自动退出。

const FADE_TIME := 0.25
const PAGES := {
	1: {"exits": {&"down": "仪器"}, "at": {&"down": Vector2(375, 257)}},
	2: {"exits": {&"up": "显示器"}, "at": {}},
}

signal page_changed(page: int)
signal travel_started

var page := 1
var travelling := false
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var tutorial: Tutorial
var night: Night
var title: TitleMenu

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
	_show(page)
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
	var direct := "--night" in OS.get_cmdline_user_args()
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


## 开始菜单：盖在档案电脑屏幕上，切页箭头先收起来。
func _show_title() -> void:
	_nav.set_exits({})
	_nav.enabled = false
	title = TitleMenu.new()
	title.position = $PageMonitors.archive.position
	$PageMonitors/Archive.add_child(title)
	title.start_tutorial.connect(func() -> void: _leave_title(_start_tutorial.bind(1)))
	title.start_game.connect(func() -> void: _leave_title(_start_night))


func _leave_title(then: Callable) -> void:
	var tw := title.create_tween()
	tw.tween_property(title, "modulate:a", 0.0, 0.3)
	await tw.finished
	title.queue_free()
	title = null
	_nav.enabled = true
	_nav.set_exits(PAGES[page].exits, PAGES[page].at)
	then.call()


func _start_tutorial(start: int) -> void:
	tutorial.finished.connect(func() -> void:
		await get_tree().create_timer(4.0).timeout
		_start_night(), CONNECT_ONE_SHOT)
	tutorial.run(start)


func _start_night() -> void:
	night.start()


## 开机：房间暗着，两台显示器黑屏 → 屏幕忽亮忽灭闪几下 → 亮稳，读数窗「正在开机……」→「待机中」。
## 闪的是显示器（PageMonitors.set_power），不是整个画面。期间键点不动、齿轮藏着。
func _boot() -> void:
	add_to_group(Settings.HIDE_GROUP)
	_nav.enabled = false
	_nav.set_exits({})
	var p1 := $PageMonitors
	p1.keys_enabled = false
	p1.set_power(false)
	await get_tree().create_timer(1.0).timeout
	for d in [0.05, 0.12, 0.08, 0.3, 0.05, 0.1, 0.12]:      # 亮、灭交替，每段多长
		p1.set_power(not p1.get_node("CCTV/Readout").visible)
		await get_tree().create_timer(d).timeout
	p1.set_power(true)
	p1.set_readout("正在开机……")
	await get_tree().create_timer(1.2).timeout
	p1.set_readout("待机中")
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
		elif arg == "--form":
			closeup.show_form.call_deferred(Tutorial.FORM)
		elif arg == "--settings":
			Settings.open.call_deferred()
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
