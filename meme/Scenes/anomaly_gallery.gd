extends Node

## 怪异总览（复查用，不进游戏）：把 Data/anomalies.json 里每一种「画面能看出来」的怪异（fx、act、单元走廊），
## 轮流套在原创测试小人（Data/test_dummy.json）身上，各截一张监控画面，存成 png。
## 跑法：Godot --path . res://Scenes/anomaly_gallery.tscn -- --out=<文件夹> [--only=怪异id前缀,前缀2] [--meme=梗id]
## --meme：套在 roster 里这个梗身上（不是测试小人），这个梗用不上的怪异跳过。
## 存出来的文件名：序号_怪异id.png；之后用 美术/_工具/怪异总览图.py 拼成带中文名字的总览图。

var gen := VisitorGen.new()
var feed: CctvFeed


func _ready() -> void:
	feed = CctvFeed.new()
	$PageMonitors.add_child(feed)
	var out := ""
	var only := ""
	var meme := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--meme="):
			meme = a.trim_prefix("--meme=")
	var dummy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Data/test_dummy.json"))
	for r: Dictionary in gen.roster:
		if r.meme == meme:
			dummy = r
	await get_tree().create_timer(0.5).timeout
	var i := 0
	for a: Dictionary in gen.catalog:
		i += 1
		if only != "" and not Array(only.split(",")).any(func(p: String) -> bool: return str(a.id).begins_with(p)):
			continue
		if meme != "" and not Anomaly.fits(a, gen._fresh(dummy), 10):
			continue
		if not (a.has("fx") or a.has("act") or str(a.get("unit", "")) in ["walk", "cam"]):
			continue
		if str(a.id) == "fake_pose":
			continue
		var v := gen.make_with(dummy, [a.id])
		feed.set_visitor(v, false)
		await get_tree().create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var s := img.get_width() / 480.0
		var r := Rect2i(Vector2i(int(16 * s), int(16 * s)), Vector2i(int(242 * s), int(212 * s)))
		var crop := img.get_region(r)
		crop.resize(242 * 2, 212 * 2, Image.INTERPOLATE_BILINEAR)
		crop.save_png("%s/%03d_%s.png" % [out, i, a.id])
	get_tree().quit()
