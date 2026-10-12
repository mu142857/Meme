extends Node

## 测试场景：看监控画面的效果、跟来访者对话。在编辑器里打开 Scenes/test.tscn，按 F6（运行当前场景）。
## 监控画面、问话、识别读数、花屏换姿势都在 Scenes/cctv_feed.gd 里（教学关也用它）。
## 右下角主机上的按钮换来访者，来访者和回答在 Data/test_visitors.json。
## 调试截图：Godot --path . res://Scenes/test.tscn -- --shot=<png> [--visitor=1] [--ask=0] [--menu] [--capture] [--wait=秒]
##   [--menu=问外貌] [--fake=梗id:破绽,破绽]（看假货破绽的效果，破绽名见 Shared/visitor_gen.gd 的 TELLS）

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")

var visitors: Array = []
var feed: CctvFeed


func _ready() -> void:
	visitors = JSON.parse_string(FileAccess.get_file_as_string("res://Data/test_visitors.json"))
	feed = CctvFeed.new()
	$PageMonitors.add_child(feed)
	_build_switcher()
	await get_tree().process_frame
	feed.set_visitor(visitors[0])
	_debug()


func _build_switcher() -> void:
	var row := HFlowContainer.new()     # 放在主机下半截上，不挡监控屏；放不下自动换行
	row.position = Vector2(280, 222)
	row.size = Vector2(196, 46)
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 0)
	$UI.add_child(row)
	for i in visitors.size():
		var b := Button.new()
		b.text = visitors[i].label
		b.flat = true
		b.custom_minimum_size = Vector2(0, 15)
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.75, 0.73, 0.7))
		for st in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
			b.add_theme_color_override(st, Color.WHITE)
		for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void: feed.set_visitor(visitors[i]))
		row.add_child(b)


func _debug() -> void:
	var path := ""
	var q := -1
	var wait := -1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--visitor="):
			feed.set_visitor(visitors[int(arg.trim_prefix("--visitor="))])
		elif arg.begins_with("--ask="):
			q = int(arg.trim_prefix("--ask="))
		elif arg.begins_with("--wait="):
			wait = float(arg.trim_prefix("--wait="))
		elif arg.begins_with("--fake="):         # --fake=梗id:怪异id,怪异id（见 Data/anomalies.json）例：--fake=bigdog:hover,talk_echo
			var parts := arg.trim_prefix("--fake=").split(":")
			var gen := VisitorGen.new()
			for b: Dictionary in gen.roster:
				if b.meme == parts[0]:
					feed.set_visitor(gen.make_with(b, Array(parts[1].split(","))))
		elif arg == "--menu":
			feed.toggle_menu.call_deferred()
		elif arg.begins_with("--menu="):         # 直接打开问题列表的第二层：--menu=问外貌 / --menu=问身份
			var g := arg.trim_prefix("--menu=")
			(func() -> void:
				feed.toggle_menu()
				feed._menu_group = g
				feed._fill_menu()).call_deferred()
		elif arg == "--capture":                 # 看封存演出：红闪 → 无信号 → 清除成功
			feed.capture.call_deferred()
	if q >= 0:
		feed.ask.call_deferred(feed.visitor.answers.keys()[q])
	if path.is_empty():
		return
	await get_tree().create_timer(wait if wait > 0.0 else (2.6 if q >= 0 else 1.3)).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
