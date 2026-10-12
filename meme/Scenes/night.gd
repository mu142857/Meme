class_name Night
extends Node

## 正式夜班（左上角不贴便利贴提醒，教学关以外不手把手；木木那段除外）（教学关之后，或者开始页面「直接开始」）：无尽，一晚 5～7 位来访者（Game.visitors_for），随机抽梗，真假随机（至少一个假的），
## 假货身上带 1～3 个破绽（VisitorGen）。每位：
##   出现 → 识别读数 → 传送抽屉到件（点开看申请单）→ 你随便查、随便问 → 按归档（放行）或者掀盖按封存（拦下）
## 判完不告诉你对不对（教学关以外不手把手）：读数窗只显示「已归档」/「已封存」。
## 三位都判完：两台显示器老电视关机 → 关灯（整个房间变黑）→ 黑底字卡：放走了几个假货、封错了几个真梗
## （只报数字）、馆长警告。这一晚有错就记一次警告，攒满 Game.MAX_WARNINGS 被辞退（游戏结束，重新开始）。
## 没被辞退：开灯、显示器重新开机（和开场一样闪着亮起来），下一晚（越往后破绽越少）。
## 成绩记在 Game：judged、correct。
## 第二晚第一位固定是「小名是木木」（作者本人，Data/specials.json）。人设是一个互联网 bug（作者 2026-10-12 定的）：
## 查无来历，人脸识别读不出来（读数卡在「识别中」），门禁见他就开，没人修过。他主动打招呼，然后把归档键和封存键锁上，
## 档案电脑上弹关注卡；关注了才解锁。他永远通过：按绿键对，封存算错。
## 第六晚第一位又是木木（_mumu_gift）：有馆长警告就帮你撤掉一次，一次警告都没有就给你 10 枚硬币。
## 这一晚他算一位，后面再随机来 2 位。

signal night_over(correct: int, total: int)

## 一晚几位看这是第几天：Game.visitors_for（5 → 6 → 7）。

var main: Node
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var gen := VisitorGen.new()
var current: Dictionary = {}
var _queue: Array = []
var _deciding := false
var _correct := 0
var _missed := 0      # 今晚放走的假货
var _wrong := 0       # 今晚封错的真梗
var _records: Array = []   # 今晚每一位：{label, sealed, fake, right, tells}；一晚结束时「看看错在哪」用


func setup(m: Node, f: CctvFeed, n: StickyNote, c: Closeup) -> void:
	main = m
	feed = f
	note = n
	closeup = c
	var p1: Node = main.get_node("PageMonitors")
	p1.archive_pressed.connect(_on_archive)
	p1.seal_opened.connect(_on_seal_opened)
	p1.seal_pressed.connect(_on_seal)
	main.get_node("PageInstruments").drawer_clicked.connect(_on_drawer)


var _running := false     # 夜班开始过了（教学关里封存盖归 Tutorial 管）


func start() -> void:
	_running = true
	_correct = 0
	_missed = 0
	_wrong = 0
	_records = []
	Game.start_buffs()                            # 昨晚在商店买的东西今晚生效
	Game.lens_used = false                        # 原图透镜每晚一次
	feed.voice_on_answer = true
	feed.can_ask = true
	note.point(Rect2())
	var mumu := Game.night == 2 and not Game.mumu_done
	var gift := Game.night == MUMU_GIFT_NIGHT and not Game.mumu_gift_done
	Game.tonight = NightRules.roll(Game.night, gen)   # 今夜快讯：先抽规则，来访者照着规则生成
	_queue = gen.night(Game.visitors_for(Game.night) - (1 if mumu or gift else 0), Game.night, NightRules.memes_needed())
	for arg in OS.get_cmdline_user_args():          # 调试：--force=emo_panic,call_home 第一位换成带这些怪异的假货；--meme=niulai 指定梗
		if arg.begins_with("--force="):
			var meme := str(_queue[0].meme)
			for a2 in OS.get_cmdline_user_args():
				if a2.begins_with("--meme="):
					meme = a2.get_slice("=", 1)
			var base: Array = gen.roster.filter(func(r: Dictionary) -> bool: return r.meme == meme)
			if not base.is_empty():
				_queue[0] = gen.make_with(base[0], Array(arg.get_slice("=", 1).split(",")))
	await get_tree().create_timer(2.0).timeout
	if not Game.tonight.is_empty():                 # 开班前先看快讯（之后夹在第二页的夹子上，随时能看）
		var card := EndCard.new()
		main.add_child(card)
		var ls := ["第 %d 夜：今夜快讯" % Game.night]
		for i in Game.tonight.size():
			ls.append("%d. %s" % [i + 1, Game.tonight[i].text])
		ls.append("只在今晚有效。贴在第二页的夹子上，随时能看。")
		await card._show(ls, "开始值班", [], true)
		card.queue_free()
	if mumu:
		await _mumu()
	elif gift:
		await _mumu_gift()
	_next()


## 第二晚开头：木木（你的像素小人，背景是他的海上小岛头像）。先查有没有关注作者
## （网页上问 Toy SDK；不在网页上看 Game.following）：
## 关注了 → 他道谢「最爱你们了！」，自己就过了（算判对）；没关注 → 把键锁上、弹关注卡，关注了再道谢、过。
func _mumu() -> void:
	var p1: Node = main.get_node("PageMonitors")
	var specials: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/specials.json"))
	current = specials[0].duplicate(true)
	await feed.arrive(current)
	feed.can_ask = false
	note.say("第 1 位……读数卡住了？")
	await feed.scanned
	await get_tree().create_timer(0.6).timeout
	await feed.prompt("你好，我是木木，这个游戏的开发者。", ["你好", "……", "你是 bug？"])
	var followed := Game.following
	if OS.has_feature("web") and not followed:
		var r := [null]
		Game.check_follow(func(ok: bool) -> void: r[0] = ok)
		while r[0] == null:
			await get_tree().process_frame
		followed = r[0]
	if not followed:
		await feed.prompt("通关之前，帮我个忙。", ["什么忙？"])
		p1.set_cover(true)
		note.say("他把两个键都锁上了。关注一下作者，锁才会打开。")
		var card := FollowCard.new()
		card.position = p1.archive.position
		p1.get_node("Archive").add_child(card)
		var nag := func() -> void: note.nag("锁着呢。先在右边电脑上关注作者。")
		p1.cover_clicked.connect(nag)
		await card.followed
		p1.cover_clicked.disconnect(nag)
		p1.set_cover(false)
	await feed.say("谢谢关注！最爱你们了！", 1.6)
	Game.mumu_done = true
	Achievements.unlock("mumu")
	await _mumu_pass()


const MUMU_GIFT_NIGHT := 6
const MUMU_GIFT_COINS := 10


## 第六晚开头：木木又来了。馆长有警告 → 帮你撤掉一次；一次警告都没有 → 给你 MUMU_GIFT_COINS 枚硬币。不用关注，也不锁键。
func _mumu_gift() -> void:
	var specials: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/specials.json"))
	current = specials[0].duplicate(true)
	await feed.arrive(current)
	feed.can_ask = false
	note.say("第 1 位……又卡住了。是木木。")
	await feed.scanned
	await get_tree().create_timer(0.6).timeout
	await feed.prompt("又见面了。这几天干得怎么样？", ["还行", "……", "馆长好凶"])
	if Game.warnings > 0:
		await feed.say("馆长的记录，我帮你删一条。", 1.6)
		Game.warnings -= 1
		Sfx.play(self, &"buy")
		note.say("馆长的警告记录少了一条（现在 %d/%d）。" % [Game.warnings, Game.MAX_WARNINGS])
	else:
		await feed.say("一次警告都没有？给你刷几个硬币。", 1.6)
		Game.coins += MUMU_GIFT_COINS
		Sfx.play(self, &"buy")
		note.say("硬币罐里凭空多了 %d 枚硬币。" % MUMU_GIFT_COINS)
	await get_tree().create_timer(2.4).timeout
	await feed.say("我先进去了，加油。", 1.4)
	Game.mumu_gift_done = true
	await _mumu_pass()


## 木木自己进去了：算放行、判对，不用按绿键（第二晚、第六晚都一样）。
func _mumu_pass() -> void:
	var p1: Node = main.get_node("PageMonitors")
	Game.cycle_judged += 1
	Game.cycle_correct += 1
	_records.append({"label": "小名是木木", "sealed": false, "fake": false, "right": true, "tells": "", "always_pass": true, "v": current})
	Game.judged += 1
	Game.correct += 1
	_correct += 1
	Game.coins += 1
	feed.burst(feed.clear_visitor)
	p1.set_readout("已归档")
	note.say("它进去了。这个 bug 没人修。")
	await get_tree().create_timer(3.0).timeout
	p1.set_readout("待机中")
	feed.can_ask = true


signal night_step_done


func _next() -> void:
	if _queue.is_empty():
		_end()
		return
	current = _queue.pop_front()
	await feed.preview_unit(current)  # 前摇：镜头先切到它要去的单元，空走廊给你看一会儿
	await feed.arrive(current)        # 再听到通道里的脚步声，人才进来
	main.get_node("PageInstruments").set_delivery(true)
	_deciding = true


func _on_drawer() -> void:
	if current.is_empty() or not _deciding:
		note.nag("抽屉里还没东西。")
		return
	var f: Dictionary = current.form.duplicate()
	f["photo"] = current.idle
	closeup.show_form(f)


func _on_archive() -> void:
	if _deciding:
		_judge(false)
	elif _mumu_here():
		note.nag("不用按，木木会自己进去。")


## 掀封存盖：只有正在判一位的时候能掀开。别的时候（木木在、两位之间）盖子马上合回去，
## 不然掀开的盖子会留到下一位，下一位点一下就直接封了。
func _on_seal_opened() -> void:
	if not _running or _deciding:
		return
	main.get_node("PageMonitors").close_seal()
	if _mumu_here():
		note.nag("封不了。封存系统认不出它。")


## 木木正站在监控里（第二晚、第六晚开头那一段）。
func _mumu_here() -> bool:
	return current.get("meme", "") == "mumu" and not feed.visitor.is_empty()


func _on_seal() -> void:
	if _deciding:
		_judge(true)


func _judge(sealed: bool) -> void:
	_deciding = false
	main.get_node("PageInstruments").set_delivery(false)
	var fake: bool = current.get("fake", false)
	var need := NightRules.should_seal(current)      # 假货要封；今夜快讯封锁的梗，真的也要封
	var right := sealed == need
	Game.judged += 1
	Game.cycle_judged += 1
	if right:
		_correct += 1
		Game.correct += 1
		Game.cycle_correct += 1
	Achievements.note_judged(current, sealed)
	var capturing := [sealed]
	if sealed:
		(func() -> void:
			await feed.capture(true)                  # 停在「清除成功」上，等下一位的前摇直接切走
			capturing[0] = false).call()
	else:
		main.get_node("PageMonitors").close_seal()   # 掀开盖子又改按了绿键：盖子合上，别留给下一位
		feed.burst(feed.clear_visitor)
		main.get_node("PageMonitors").set_readout("已归档")
	var covered := ""                              # 判错了但被道具兜住：不算错
	if not right:
		if fake and not sealed and Game.use_buff("fake_id"):
			covered = "假证件"
		elif not need and sealed and not current.get("always_pass", false) and Game.use_buff("pardon"):
			covered = "赦免令"
		elif need:
			_missed += 1                             # 该封没封（假货，或者今晚封锁的梗）
		else:
			_wrong += 1
	if right:
		Game.coins += 1
	_records.append({"label": str(current.get("label", current.get("meme", "？"))), "sealed": sealed, "fake": fake,
		"right": right, "tells": gen.describe(current), "always_pass": current.get("always_pass", false),
		"covered": covered, "quarantine": NightRules.quarantined(str(current.get("meme", ""))), "v": current})                       # 整位来访者，开发者模式（F8）拿来摊开谜底
	note.hide_note()
	if sealed:                                       # 封存：无信号 → 清除成功放完就直接下一位（作者：再看空走廊不对）
		while capturing[0]:
			await get_tree().process_frame
	else:                                            # 放行：后摇照旧（作者：这个很正常）
		await get_tree().create_timer(3.0).timeout
		main.get_node("PageMonitors").set_readout("待机中")
		await get_tree().create_timer(1.0).timeout
	if current.get("meme", "") == "mumu":
		night_step_done.emit()       # 木木判完，回到 start() 里接着 _next()
	else:
		_next()


func _end() -> void:
	night_over.emit(_correct, _records.size())
	note.hide_note()
	feed.can_ask = false
	await get_tree().create_timer(1.0).timeout
	await main.end_night()                       # 显示器关机 + 关灯
	feed._card.visible = false                   # 最后一位是封存的：「清除成功」卡别留到下一晚开机
	if _missed + _wrong > 0:
		Game.warnings += 1
		Game.perfect_streak = 0
	else:
		Game.perfect_streak += 1
	var card := EndCard.new()
	main.add_child(card)
	if Game.warnings >= Game.MAX_WARNINGS:
		Achievements.note_fired()
		await card.show_fired(Game.night)
		Game.reset_run()
		get_tree().reload_current_scene()
		return
	Achievements.note_night(Game.night, _missed, _wrong, _records.size())
	if Game.cycle_end(Game.night):               # 一轮（14 天）的最后一天：先出考评字卡，发奖金
		await card.show_cycle(Game.night)
	await card.show_night(Game.night, _missed, _wrong, Game.warnings, Game.MAX_WARNINGS, _records, _correct)
	card.queue_free()
	Game.set_night(Game.night + 1)
	Cloud.save_run()                             # 每过完一天存一次档：退出以后从这一天开头接着玩
	Cloud.submit_ranks()
	await main.begin_night()                     # 开灯 + 显示器重新开机
	start()
