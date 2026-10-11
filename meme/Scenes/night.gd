class_name Night
extends Node

## 正式夜班（教学关之后，或者开始页面「直接开始」）：一晚 3 位来访者，随机抽梗，真假随机（至少一个假的），
## 假货身上带 1～3 个破绽（VisitorGen）。每位：
##   出现 → 识别读数 → 传送抽屉到件（点开看申请单）→ 你随便查、随便问 → 按归档（放行）或者掀盖按封存（拦下）
## 判完便利贴告诉你对不对；判错了说清楚错在哪（假货露馅的地方，或者「它是真的」）。
## 三位都判完：这一晚的成绩，然后下一晚（Game.night + 1，越往后破绽越少）。
## 成绩记在 Game：judged、correct。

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
	_queue = gen.night(PER_NIGHT, Game.night)
	await get_tree().create_timer(2.0).timeout
	_next()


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
	var fake: bool = current.fake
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
		note.say("判对了。" + ("它是假的：" + VisitorGen.describe(current) + "。" if fake else "它是真的。"))
	elif fake:
		note.say("放进去了个假的。露馅在：" + VisitorGen.describe(current) + "。")
	else:
		note.say("封错了，它是真的。档案里写的都对得上。")
	await get_tree().create_timer(4.0).timeout
	main.get_node("PageMonitors").set_readout("待机中")
	await get_tree().create_timer(1.0).timeout
	_next()


func _end() -> void:
	note.say("第 %d 夜结束。判对 %d / %d。" % [Game.night, _correct, PER_NIGHT])
	night_over.emit(_correct, PER_NIGHT)
	await get_tree().create_timer(4.0).timeout
	Game.set_night(Game.night + 1)
	start()
