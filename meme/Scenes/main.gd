extends Node

## 主场景：两页都常驻（切到第二页时，第一页的监控画面和来访者照样在走），一次只显示一页。
## 切页照搬《不散》House.travel 没有手绘过场时的做法：黑幕 0.25 秒淡入，换页，再 0.25 秒淡出。
## 切页途中箭头不响应，齿轮也藏起来（加进 Settings.HIDE_GROUP），免得暂停在一半。
##   第一页（显示器）往下 → 第二页（仪器）；第二页往上 → 第一页。
## 第一页底边正中是监控屏的封存键，所以往下的箭头放在右边主机的下半截上。
## 调试截图：Godot --path . -- --shot=<png 路径> [--page=2]，截完自动退出。

const FADE_TIME := 0.25
const PAGES := {
	1: {"exits": {&"down": "仪器"}, "at": {&"down": Vector2(375, 257)}},
	2: {"exits": {&"up": "显示器"}, "at": {}},
}

var page := 1
var travelling := false

@onready var _pages := {1: $PageMonitors, 2: $PageInstruments}
@onready var _nav: NavArrows = $NavArrows
@onready var _fade: ColorRect = $Fade/Black


func _ready() -> void:
	_nav.pressed.connect(_on_nav)
	_show(page)
	_debug_shot()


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
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
