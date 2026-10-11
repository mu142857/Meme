class_name Night
extends Node

## 正式夜班（教学关之后，或者开始页面「直接开始」）：一晚 3 位来访者，随机抽梗，真假随机（至少一个假的），
## 假货身上带 1～3 个破绽（VisitorGen）。每位：
##   出现 → 识别读数 → 传送抽屉到件（点开看申请单）→ 你随便查、随便问 → 按归档（放行）或者掀盖按封存（拦下）
## 判完便利贴告诉你对不对；判错了说清楚错在哪（假货露馅的地方，或者「它是真的」）。
## 三位都判完：这一晚的成绩，然后下一晚（Game.night + 1，越往后破绽越少）。
## 成绩记在 Game：judged、correct。
## 第二晚第一位固定是「小名是木木」（作者本人，Data/specials.json）：他主动打招呼，然后扣上关注罩，
## 罩住归档键和封存键，档案电脑上弹关注卡；关注了罩子才掀开。他永远通过：按绿键对，封存算错。
## 这一晚他算一位，后面再随机来 2 位。

signal night_over(correct: int, total: int)

const PER_NIGHT := 3

var main: Node
var feed: CctvFeed
var note: StickyNote
var closeup: Closeup
var gen := VisitorGen.new()
var current: Dictionary = {}
var _queue: Array = []
var _deciding := false
var _correct := 0


func setup(m: Node, f: CctvFeed, n: StickyNote, c: Closeup) -> void:
	main = m
	feed = f
	note = n
	closeup = c
	var p1: Node = main.get_node("PageMonitors")
	p1.archive_pressed.connect(_on_archive)
	p1.seal_pressed.connect(_on_seal)
	main.get_node("PageInstruments").drawer_clicked.connect(_on_drawer)


func start() -> void:
	_correct = 0
	feed.voice_on_answer = true
	feed.can_ask = true
	note.point(Rect2())
	note.say("第 %d 夜。今晚 %d 位。只放真梗进去。" % [Game.night, PER_NIGHT])
	var mumu := Game.night == 2 and not Game.mumu_done
	_queue = gen.night(PER_NIGHT - (1 if mumu else 0), Game.night)
	await get_tree().create_timer(2.0).timeout
	if mumu:
		await _mumu()
	_next()


## 第二晚开头：木木。
func _mumu() -> void:
	var p1: Node = main.get_node("PageMonitors")
	var specials: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/specials.json"))
	current = specials[0].duplicate(true)
	feed.set_visitor(current)
	feed.can_ask = false
	note.say("第 1 位……等等，这不是前任吗？")
	await feed.scanned
	await get_tree().create_timer(0.6).timeout
	await feed.prompt("你好，我是木木，这个游戏是我做的。", ["你好", "……", "前任？"])
	if Game.following:
		await feed.prompt("你已经关注我了？谢谢！那我直接进去了。", ["请进"])
	else:
		await feed.prompt("通关之前，帮我个忙。", ["什么忙？"])
		p1.set_cover(true)
		note.say("他把两个键都罩住了。关注一下作者，罩子才会打开。")
		var card := FollowCard.new()
		card.position = p1.archive.position
		p1.get_node("Archive").add_child(card)
		var nag := func() -> void: note.nag("罩着呢。先在右边电脑上关注作者。")
		p1.cover_clicked.connect(nag)
		await card.followed
		p1.cover_clicked.disconnect(nag)
		p1.set_cover(false)
		await feed.prompt("谢谢关注！罩子收了。我永远通过，按绿键吧。", ["好"])
	Game.mumu_done = true
	feed.can_ask = true
	main.get_node("PageInstruments").set_delivery(true)
	_deciding = true
	note.say("他档案里写着「永远通过」。按绿键放他进去。")
	await night_step_done


signal night_step_done


func _next() -> void:
	if _queue.is_empty():
		_end()
		return
	current = _queue.pop_front()
	feed.set_visitor(current)
	main.get_node("PageInstruments").set_delivery(true)
	_deciding = true
	note.say("第 %d 位。查清楚再判：绿键放行，红键封存。" % (PER_NIGHT - _queue.size()))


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


func _on_seal() -> void:
	if _deciding:
		_judge(true)


func _judge(sealed: bool) -> void:
	_deciding = false
	main.get_node("PageInstruments").set_delivery(false)
	var fake: bool = current.get("fake", false)
	var right := sealed == fake
	Game.judged += 1
	if right:
		_correct += 1
		Game.correct += 1
	if sealed:
		feed.capture()
	else:
		feed.burst(feed.clear_visitor)
		main.get_node("PageMonitors").set_readout("已归档")
	if right:
		note.say("判对了。" + ("它是假的：" + VisitorGen.describe(current) + "。" if fake else ("木木进去了。" if current.get("always_pass", false) else "它是真的。")))
	elif fake:
		note.say("放进去了个假的。露馅在：" + VisitorGen.describe(current) + "。")
	elif current.get("always_pass", false):
		note.say("你把木木封了？？他永远通过的。")
	else:
		note.say("封错了，它是真的。档案里写的都对得上。")
	await get_tree().create_timer(4.0).timeout
	main.get_node("PageMonitors").set_readout("待机中")
	await get_tree().create_timer(1.0).timeout
	if current.get("meme", "") == "mumu":
		night_step_done.emit()       # 木木判完，回到 start() 里接着 _next()
	else:
		_next()


func _end() -> void:
	note.say("第 %d 夜结束。判对 %d / %d。" % [Game.night, _correct, PER_NIGHT])
	night_over.emit(_correct, PER_NIGHT)
	await get_tree().create_timer(4.0).timeout
	Game.set_night(Game.night + 1)
	start()
