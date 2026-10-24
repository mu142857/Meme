extends Node

## 自动测试（不进游戏）：时间加速，连跑 N 晚，每位来访者都识别、把每个问题问一遍、打开申请单再关上、
## 然后随机放行或封存。有报错会打在输出里。结束时写一份统计：每种怪异被抽到几次、
## 哪些怪异在哪个梗身上都抽不到（目录里写了但永远不会出现）。
## 跑法：Godot --headless --path . res://Scenes/soak.tscn -- --nights=100 --out=<json 路径>

var gen := VisitorGen.new()
var feed: CctvFeed
var closeup: Closeup


func _ready() -> void:
	Engine.time_scale = 40.0
	Achievements.persist = false
	feed = CctvFeed.new()
	$PageMonitors.add_child(feed)
	closeup = Closeup.new()
	add_child(closeup)
	var nights := 100
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nights="):
			nights = int(a.trim_prefix("--nights="))
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	await get_tree().process_frame
	var picks := {}
	var visitors := 0
	var fakes := 0
	for n in nights:
		var night_no := (n % 40) + 1
		Game.night = night_no
		Game.lens_used = false
		Game.tonight = NightRules.roll(night_no, gen)        # 今夜快讯也一起跑
		for v: Dictionary in gen.night(Game.visitors_for(night_no), night_no, NightRules.memes_needed()):
			if str(v.meme) == "mumu_event":                   # 第 5 天木木和 AI 姐姐：是 Night._mumu 演的一段，不是来访者
				continue
			visitors += 1
			if v.fake:
				fakes += 1
			for id: String in v.tells:
				picks[id] = int(picks.get(id, 0)) + 1
			feed.set_visitor(v)
			await _first(feed.scanned, 6.0)
			for q: String in v.answers:
				feed.ask(q)
				await _first(feed.answered, 20.0)
			var f: Dictionary = v.form.duplicate()
			f["photo"] = v.idle
			closeup.show_form(f)
			await get_tree().create_timer(0.3).timeout
			closeup.close()
			for page: ToolPage in [ScannerView.new(), PhoneView.new(), LensView.new()]:   # 三样仪器都打开用一下
				add_child(page)
				page.open(feed, gen)
				await get_tree().create_timer(0.5).timeout
				if page is PhoneView and not v.get("contacts", []).is_empty():
					page._dial(v.contacts[randi() % v.contacts.size()])
					await get_tree().create_timer(6.0).timeout
				elif page is LensView:
					page._shine()
					await get_tree().create_timer(0.3).timeout
				page.close()
				await get_tree().create_timer(0.3).timeout
			if randf() < 0.5:
				await feed.capture()
			else:
				feed.clear_visitor()
		if n % 10 == 9:
			print("soak: %d 晚" % (n + 1))
	# 每种怪异：在第 10 晚的难度下，能落在哪些梗身上
	var reach := {}
	for a: Dictionary in gen.catalog:
		var who := []
		for r: Dictionary in gen.roster:
			var v := gen._fresh(r)
			if Anomaly.fits(a, v, 10):
				who.append(r.meme)
		reach[a.id] = who
	var res := {"nights": nights, "visitors": visitors, "fakes": fakes, "picks": picks, "reach": reach}
	if out != "":
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string(JSON.stringify(res, " "))
	print("soak: 完成 %d 位来访者，%d 个假货" % [visitors, fakes])
	get_tree().quit()


func _first(sig: Signal, seconds: float) -> void:
	var done := [false]
	var fire := func(_a = null) -> void: done[0] = true
	sig.connect(fire, CONNECT_ONE_SHOT)
	get_tree().create_timer(seconds).timeout.connect(fire)
	while not done[0]:
		await get_tree().process_frame
	if sig.is_connected(fire):
		sig.disconnect(fire)
