extends Node

## 网页加载界面的底图（bilibili/shell.html 用）：游戏真正的第一页，480×270 原尺寸——
## 两台显示器都亮着，监控屏上是游戏自己的蓝色开机画面（进度条、百分比、自检的字留空，网页上自己画），
## 档案电脑上是开始菜单的空底（字也是网页上用像素字体写）。这样加载界面就是游戏本身，下载完直接接上开机。
## 跑法（要开窗口，不能 headless）：
##   Godot --path meme --resolution 480x270 res://bilibili/加载图.tscn
## 输出 bilibili/loading/bg.png（这个目录有 .gdignore，不进游戏资源包）。显示器、开机画面的样子改了以后重跑；export_web.sh 会把它嵌进 index.html。

func _ready() -> void:
	Achievements.persist = false                     # 不写真存档
	var main: Node = load("res://Scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(9.0).timeout                  # 开机走完、开始菜单出来
	var feed: CctvFeed = main.feed
	feed.show_boot()
	feed._boot_head.text = ""
	feed._boot_pct.text = ""
	feed._boot_status.text = ""
	feed._boot_p = 0.0
	feed._boot_bar.visible = false
	var title: Control = main.title
	if title != null:
		title._clear()                               # 只留开始菜单的底色
	main.get_node("NavArrows").visible = false
	Settings.visible = false                         # 右上角的齿轮
	main.get_node("PageMonitors").set_readout("正在接通")
	main.get_node("PageMonitors").hold_readout(true, "正在接通")
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(480, 270):
		img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path("res://bilibili/loading/bg.png"))
	print("加载图：%s → bilibili/loading/bg.png" % img.get_size())
	get_tree().quit()
