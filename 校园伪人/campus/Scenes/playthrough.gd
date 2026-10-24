extends Node

## 整局自动试玩（真进游戏，不写真存档）：开 main.tscn 直接上夜班，机器人替你玩——
## 每位来访者识别、问话、开申请单、把解锁的仪器都打开一遍，然后按 --acc 的准确率判；
## 一晚结束的字卡随机点「看看错在哪」「去商店」（随机买东西）「下一天」；被辞退就点重新开始，接着玩。
## 卡住（一段时间没进展）或玩够 --nights 天就打印报告退出。报错看 Godot 自己的输出。
## 跑法：Godot --headless --path . res://Scenes/playthrough.tscn -- --night --auto-choose --days=60 --acc=0.95 [--coins=500]

var is_bot := false
var target := 60
var acc := 0.95
var nights_done := 0
var fired := 0
var bought := {}
var cycles := 0
var reviews := 0
var shops := 0
var dayshift := false
var _last_progress := 0.0
var _last_night := -1
var _busy := false
var _tut_done := {}         # 教学关每一步机器人做过没有
var _left_title := false
var phase := ""              # 机器人这会儿在干什么（Scenes/hitch_check.gd 记卡顿时一起写下来）
var _probe: Node


func _ready() -> void:
	if not is_bot:
		Achievements.persist = false             # 不写真存档、真成就
		Cloud.run = {}
		Achievements.got = {}
		Achievements.stats = {"sealed": 0, "bought": 0, "best_night": 0, "fired": 0}
		var bot: Node = load("res://Scenes/playthrough.gd").new()
		bot.is_bot = true
		bot.name = "PlaythroughBot"
		get_tree().root.add_child.call_deferred(bot)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/main.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--days="):
			target = int(a.get_slice("=", 1))
		elif a.begins_with("--acc="):
			acc = float(a.get_slice("=", 1))
		elif a.begins_with("--coins="):
			Game.coins = int(a.get_slice("=", 1))
	var speed := 30.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--speed="):          # 量卡顿时用慢一点的速度（--speed=2），接近真人
			speed = float(a.get_slice("=", 1))
	Engine.time_scale = speed
	_probe = load("res://Scenes/hitch_check.gd").new()
	add_child(_probe)
	_last_progress = Time.get_ticks_msec() / 1000.0


func _process(_d: float) -> void:
	if not is_bot:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if Game.night != _last_night:
		if Game.night == _last_night + 1:
			nights_done += 1
			if _probe != null:
				_probe.report()
			if nights_done % 5 == 0:
				print("bot: 到第 %d 天（共玩了 %d 天，警告 %d，硬币 %d）" % [Game.night, nights_done, Game.warnings, Game.coins])
		_last_night = Game.night
		_last_progress = now
		if nights_done >= target:
			_report("玩够了")
			return
	if now - _last_progress > 90.0:
		_report("卡住了：第 %d 天，90 秒没进展。%s" % [Game.night, _state()])
		return
	if _busy:
		return
	var main := get_tree().current_scene
	if main == null or not main.has_method("end_night"):
		return
	# 买下白班调令那天的开发者列表（监控屏上一页页翻）：点下一页
	for c in main.find_children("*", "Control", true, false):
		if c is CreditsView:
			phase = "开发者列表"
			_busy = true
			await _wait(1.0)
			if is_instance_valid(c):
				c.next_page()
			_busy = false
			return
	# 一晚结束的字卡 / 商店
	var shop := _find(main, "ShopPage")
	if shop != null:
		phase = "商店"
		_busy = true
		_do_shop(shop)
		return
	var card := _find(main, "EndCard")
	if card != null and card.get("_root") != null and is_instance_valid(card._root) and card._root.modulate.a > 0.9:
		phase = "字卡"
		_busy = true
		_do_card(card)
		return
	if main.title != null and not _left_title:     # 没带 --night：从开始菜单点「开始教学」
		_left_title = true
		_busy = true
		await _wait(2.0)
		main._leave_title("tutorial")
		_busy = false
		return
	if main.tutorial.active:
		_busy = true
		await _do_tutorial(main)
		_busy = false
		return
	var fc := _find(main, "FollowCard")            # 第 5 天木木的关注卡：一半点「我已关注」（不在网页上直接算关注了），一半点「下次吧」
	if fc != null and fc.has_method("_check"):
		phase = "关注卡"
		_busy = true
		await _wait(1.0)
		if is_instance_valid(fc):
			var skip := randf() < 0.5 or "--skip-follow" in OS.get_cmdline_user_args()
			print("bot: 关注卡点了「%s」" % ("下次吧" if skip else "我已关注"))
			if skip:
				fc._skip()
			else:
				fc._check()
		await _wait(2.0)
		_busy = false
		return
	var night: Night = main.night
	if night._deciding and not night.current.is_empty():
		_busy = true
		_do_visitor(main, night)


func _do_visitor(main: Node, night: Night) -> void:
	var v: Dictionary = night.current
	var feed: CctvFeed = main.feed
	phase = "来访进门"
	await _wait(1.5)
	if not night._partner.is_empty() and not v.has("_bot_switched"):   # 两人同框：先换问另一位一次（换过去的那位接着按正常流程问、判）
		while feed.talking or not feed.can_ask:
			await _wait(0.2)
		var other: Dictionary = night._partner
		v["_bot_switched"] = true
		other["_bot_switched"] = true
		night._on_mate_clicked()
		print("bot: 两人同框 换问另一位：%s → %s（现在问的是 %s）" % [v.label, other.label, night.current.label])
		await _wait(3.5)
		_busy = false
		return
	if feed.can_ask:
		for q: String in v.get("answers", {}):
			phase = "问话"
			feed.ask(q)
			await _first(feed.answered, 15.0)
	phase = "申请单"
	night._on_drawer()
	await _wait(0.3)
	main.closeup.close()
	for t: StringName in [&"thermometer", &"scanner", &"phone", &"lens"]:
		if not Game.unlocked(t) or not night._deciding:
			continue
		phase = "仪器 " + t
		main._open_tool(t)
		await _wait(0.4)
		var page = main._tool_view
		if page != null and is_instance_valid(page):
			if page is PhoneView and not v.get("contacts", []).is_empty():
				phase = "打电话"
				page._dial(v.contacts[0])
				await _wait(5.0)
			elif page is LensView:
				page._shine()
				await _wait(0.3)
			if is_instance_valid(page):
				page.close()
			await _wait(0.3)
	if not night._deciding or night.current != v:
		_busy = false
		return
	var need := NightRules.should_seal(v)          # 假货要封；今夜快讯封锁的梗，真的也要封
	var seal := need if randf() < acc else not need
	if v.get("always_pass", false):
		seal = false
	var p1: Node = main.get_node("PageMonitors")
	if v.has("pair") or v.get("twin_event", false):   # 双胞胎、两人同框：日志里看得到问过、判过
		var tag := "双胞胎" if v.get("twin_event", false) else ("两人同框" if v.has("pair_side") else "前后脚结伴")
		var said := str(v.answers.get(School.Q_TWIN, "")) if v.get("twin_event", false) else str(v.get("pair_greet", ""))
		print("bot: 第 %d 天 %s %s（%s，破绽 %s）说「%s」，旁边%s → %s" % [Game.night, tag, v.label, "假" if v.get("fake", false) else "真",
			str(v.get("tells", [])), said, ("还站着 " + str(night._partner.label)) if not night._partner.is_empty() else "没人",
			"拦下" if seal else "放行"])
	phase = "封存" if seal else "放行"
	if seal:
		p1.seal_pressed.emit()
	else:
		p1.archive_pressed.emit()
	await _wait(1.0)
	_busy = false


## 教学关：每一步替玩家做它要的那件事。
func _do_tutorial(main: Node) -> void:
	var t: Tutorial = main.tutorial
	var p1: Node = main.get_node("PageMonitors")
	var st := t.step
	phase = "教学 %d" % st
	if _tut_done.has(st):
		await _wait(0.2)
		return
	_tut_done[st] = true
	print("bot: 教学第 %d 步" % st)
	await _wait(1.0)
	match st:
		2:
			for i in p1.archive.memes.size():
				if p1.archive.memes[i].id == Tutorial.TUT_ID:
					p1.archive.show_detail(i)
		3:
			for q: String in main.feed.visitor.get("answers", {}):
				main.feed.ask(q)
				await _first(main.feed.answered, 15.0)
		4:
			main.closeup.show_form(t._form)
			await _wait(0.5)
			main.closeup.close()
		6:                                       # 校园版：去学生卡「档案」页看班主任
			await _first(main.feed.answered, 4.0)
			for i in p1.archive.memes.size():
				if p1.archive.memes[i].id == Tutorial.TUT_ID:
					p1.archive.show_detail(i)
			p1.archive._set_tab(0)
		7:
			p1.seal_pressed.emit()


func _do_card(card: Node) -> void:
	await _wait(0.6)
	var buttons: Array = []
	for b in card._root.find_children("*", "Button", true, false):
		buttons.append(b)
	var texts: Array = buttons.map(func(b: Button) -> String: return b.text.trim_suffix(" →"))
	if buttons.is_empty():
		var lines: Array = card._root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		var joined := " ".join(lines)
		if "辞退" in joined:
			fired += 1
			print("bot: 第 %d 天被辞退（第 %d 次）" % [Game.night, fired])
		elif "考评" in joined:
			cycles += 1
			print("bot: ", " / ".join(lines))
		var e := InputEventMouseButton.new()
		e.pressed = true
		e.button_index = MOUSE_BUTTON_LEFT
		card._root.gui_input.emit(e)
	else:
		var pick := "下一天"
		if "看看错在哪" in texts and randf() < 0.3:
			pick = "看看错在哪"
			reviews += 1
		elif "去小卖部" in texts and randf() < 0.6:
			pick = "去小卖部"
			shops += 1
		elif "返回" in texts and randf() < 0.5:
			pick = "返回"
		elif not "下一天" in texts:
			pick = texts[0]
		for b: Button in buttons:
			if b.text.trim_suffix(" →") == pick:
				b.pressed.emit()
				break
	await _wait(1.0)
	_busy = false


func _do_shop(shop: Node) -> void:
	await _wait(0.6)
	for i in 3:
		var it: Dictionary = Game.SHOP.pick_random()
		if it.id == "dayshift" and Game.coins >= int(it.price):
			dayshift = true
		var before := Game.coins
		shop._buy(it)
		if Game.coins != before or it.id == "icetea":
			bought[it.id] = int(bought.get(it.id, 0)) + 1
		await _wait(0.3)
	shop._pick = "下一天" if randf() < 0.7 else "返回"
	await _wait(1.0)
	_busy = false


func _state() -> String:
	var main := get_tree().current_scene
	if main == null or not main.has_method("end_night"):
		return "（当前场景不是 main）"
	var n: Night = main.night
	return "deciding=%s current=%s queue=%d title=%s page=%d" % [n._deciding, n.current.get("meme", ""), n._queue.size(), main.title != null, main.page]


func _report(why: String) -> void:
	if _probe != null:
		_probe.report()
	print("bot: === %s ===" % why)
	print("bot: 共玩 %d 天，最远第 %d 天，辞退 %d 次，考评 %d 次，看错题 %d 次，进商店 %d 次" % [nights_done, Achievements.stats.best_night, fired, cycles, reviews, shops])
	print("bot: 买到：", bought, "  白班调令：", dayshift, "  收藏品：", Game.owned)
	print("bot: 成就 %d / %d：" % [Achievements.got.size(), Achievements.LIST.size()], Achievements.got.keys())
	Engine.time_scale = 1.0
	get_tree().quit()


func _find(root: Node, cls: String) -> Node:
	for c in root.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	for c in root.get_children():
		if c is CanvasLayer or c.get_child_count() > 0:
			var r := _find(c, cls)
			if r != null:
				return r
	return null


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _first(sig: Signal, seconds: float) -> void:
	var done := [false]
	var fire := func(_a = null) -> void: done[0] = true
	sig.connect(fire, CONNECT_ONE_SHOT)
	get_tree().create_timer(seconds).timeout.connect(fire)
	while not done[0]:
		await get_tree().process_frame
	if sig.is_connected(fire):
		sig.disconnect(fire)
