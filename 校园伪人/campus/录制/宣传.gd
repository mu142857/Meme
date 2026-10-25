extends Node

## 录「校园伪人」宣传视频的素材（作者 2026-10-24，照前作那支视频的结构）。不进游戏、不写存档、不弹成就、没有开发者面板。
## 开 main.tscn 走正常的夜班（来访者、识别、问话、学生卡、电话、判定都是游戏自己的），这里按台本替你点，Movie Maker 逐帧录下来。
## 跑法：Godot --path . --write-movie <out.avi> --fixed-fps 60 --resolution 1920x1080 --minimized res://录制/宣传.tscn -- --clip=<段名> <夜班的调试参数>
## 夜班的调试参数照 night.gd / school.gd（--night= --video= --weather= --special-day= --twins --pair --call --special-first --no-bulletin）；
## 一段配哪些参数、录多长，见 宣传素材/录屏/录制.sh。
## 段名：
##   jiahao   嘉豪（真）：识别只认出口罩 → 问「怎么没打伞？」→ 学生卡档案、备注、刷卡 → 打给班主任 → 放行
##   jiahao_fake 嘉豪（假，作者 2026-10-24 改的视频）：同上，但班主任说「他在班里打碟呢」→ 封存；「只识别到口罩」放慢到约 2 秒
##   kunkun   坤坤（假）：问「你练了多久了？」→ 学生卡入学 2024.09 → 封存
##   kunkun_new 坤坤（假，2026-10-24 改）：问「你在学校练了多久了？」→「两年半」；学生卡 2026.09 高一新生，停 2.5 秒 → 封存
##   look     来一位，识别完停着（停电手电筒、运动会号码布、企鹅）；--tab=1 再翻学生卡第 2 页（运动会报名、号码布）
##   form     来一位，识别完点开抽屉里的单子（月考看准考证）
##   call     班主任来电字卡（第一位来之前响），点掉以后人进来
##   twins    双胞胎：第一位问一句、放行，第二位同一张脸进来
##   pair     同桌同框：两人一起进来、各说一句，换问另一位
##   end      一晚结束：交班单（判对 7、放走 1）停一会儿 → 点「去小卖部」→ 老员工小铺
## 背景音乐停住（剪辑时配），音效照常（雨声、脚步、问话、电话、封存）。

var is_driver := false
var main: Node
var night: Night
var feed: CctvFeed
var p1: Node


func _ready() -> void:
	if not is_driver:
		Achievements.persist = false                  # 不写存档、不传云端
		Cloud.run = {}
		for it: Dictionary in Achievements.LIST:      # 全算拿过了：录的时候不会滑下来「成就解锁」
			Achievements.got[it.id] = true
		Game.following = true
		Game.mumu_done = true
		Game.mumu_gift_done = true
		Game.set_dev(false)                           # 左上角不能有「开发者 第N晚 警告」
		var d: Node = load("res://录制/宣传.gd").new()
		d.is_driver = true
		d.name = "宣传录制"
		get_tree().root.add_child.call_deferred(d)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/main.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await get_tree().process_frame
	main = get_tree().current_scene
	night = main.night
	feed = main.feed
	p1 = main.get_node("PageMonitors")
	main.music.process_mode = Node.PROCESS_MODE_DISABLED   # 背景音乐停住
	for bus in [&"Music", &"Sound"]:                        # 设置里调过音量也按原音量录
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_mute(i, false)
			AudioServer.set_bus_volume_db(i, 0.0)
	match _arg("clip"):
		"jiahao": await _jiahao()
		"jiahao_fake": await _jiahao_fake()
		"kunkun": await _kunkun()
		"kunkun_new": await _kunkun("你在学校练了多久了？", 2.5)
		"look": await _look()
		"form": await _form()
		"call": await _call()
		"twins": await _twins()
		"pair": await _pair()
		"end": await _end()
		_: push_error("宣传录制：没有这一段 " + _arg("clip"))
	get_tree().quit()


## 窗口最小化时 macOS 版 Godot 不画，Movie Maker 录不到帧：每帧自己强制画一遍。
func _process(_d: float) -> void:
	if is_driver and main != null:
		RenderingServer.force_draw(false)


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return ""


# ---------------------------------------------------------------------------

## 嘉豪（真）：下雨天，没打伞。识别只认出口罩 → 问打伞 → 学生卡三页对得上 → 打给班主任 → 放行。
func _jiahao() -> void:
	await _until_deciding()
	await _wait(3.0)                                  # 读数「只识别到口罩」停着，留口播
	await _ask(Weather.Q_RAIN)
	await _wait(1.0)
	await _card([0, 1, 2], 3.0)                       # 档案（班级、学号）、备注（课表）、数值（今晚刷卡）
	await _wait(0.5)
	await _teacher()
	await _wait(1.5)
	p1._press_archive()                               # 放行
	await _wait(0.3)
	await _freeze(2.5)                                # 停在「已放行」上（不然 0.35 秒后下一位就进来了）


## 嘉豪（假）：口罩读数放慢 → 问打伞 → 学生卡 → 打给班主任「在班里打碟」，停住 → 回来封存。
func _jiahao_fake() -> void:
	_slow_mask()
	await _until_deciding()
	await _wait(2.0)
	await _ask(Weather.Q_RAIN)
	await _wait(1.0)
	await _card([0, 1, 2], 3.0)
	await _wait(0.5)
	await _teacher(3.0)                               # 「他在班里打碟呢」打完停 3 秒
	await _wait(1.5)
	await _seal()


## 读数「只识别到口罩」那一下游戏里只有 1.4 秒左右：显示的时候时间放慢到 0.7 倍，停约 2 秒（雨、呼吸跟着慢一点，看不出来）。
func _slow_mask() -> void:
	var r: Label = p1.get_node("CCTV/Readout")
	while r.text != "只识别到口罩":
		await get_tree().process_frame
	Engine.time_scale = 0.7
	while r.text == "只识别到口罩":
		await get_tree().process_frame
	Engine.time_scale = 1.0


## 坤坤（假）：晴天。问「你练了多久了？」→「两年半」；学生卡入学 2024.09 → 封存。
func _kunkun(q := "你练了多久了？", card_secs := 4.0) -> void:
	await _until_deciding()
	await _wait(3.0)
	await _ask(q)
	await _wait(1.0)
	await _card([0], card_secs)                       # 档案页：入学时间
	await _seal()


## 来一位，识别完停着；--tab=N 再翻学生卡第 N+1 页。
func _look() -> void:
	await _until_deciding()
	await _wait(float(_arg("hold")) if _arg("hold") != "" else 2.5)
	if _arg("tab") != "":
		await _card([int(_arg("tab"))], 3.0)


## 来一位，识别完点开抽屉里的单子（月考那天是准考证）。
func _form() -> void:
	await _until_deciding()
	await _wait(1.5)
	night._on_drawer()
	await _wait(4.0)


## 班主任来电字卡：第一位来之前响（--call），字卡停一会儿点掉，人进来。
func _call() -> void:
	while _card_layer() == null:
		await get_tree().process_frame
	await _wait(4.0)
	_click(Vector2(240, 135))
	await _until_deciding()
	await _wait(2.5)


## 双胞胎：第一位放行，第二位同一张脸进来。
func _twins() -> void:
	await _until_deciding()
	print("宣传录制：双胞胎第一位 ", feed.visitor.get("label", ""))
	await _wait(2.5)
	p1._press_archive()
	await _wait(0.5)
	while not night._deciding:
		await get_tree().process_frame
	print("宣传录制：双胞胎第二位 ", feed.visitor.get("label", ""))
	await _wait(4.5)                                  # 识别走完再停一会儿


## 同桌同框：两人一起进来、各说一句，换问另一位。
func _pair() -> void:
	await _until_deciding()
	while feed.talking or not feed.can_ask:           # 「点画面另一边……」那句提示打完
		await get_tree().process_frame
	await _wait(1.0)
	night._on_mate_clicked()
	await _wait(3.0)


## 一晚结束：第一位来了以后直接收工，交班单上填 8 位（判对 7、放走 1），停一会儿再去小卖部。
func _end() -> void:
	await _until_deciding()
	await _wait(0.5)
	night._deciding = false
	night._queue = []
	feed.clear_visitor()
	var names := night.gen.roster.filter(func(r: Dictionary) -> bool: return str(r.get("people", "")) == "学生").map(
		func(r: Dictionary) -> String: return str(r.label))
	names.shuffle()
	night._records = []
	for i in 8:
		var fake := i % 3 == 1
		var right := i != 5
		night._records.append({"label": names[i], "sealed": fake == right, "fake": fake, "right": right, "tells": ""})
	night._correct = 7
	night._missed = 1
	Game.coins += 7 * Game.COIN_PER_RIGHT
	night._end()
	while _card_layer() == null:
		await get_tree().process_frame
	await _wait(6.0)                                  # 关灯、交班单滑出来、停着
	_press("去小卖部")
	await _wait(5.0)


# ---------------------------------------------------------------------------

## 点一下画面上写着这几个字的按钮（交班单、商店上的）。
func _press(text: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and text in str(b.text):
			Sfx.play(main, &"click")
			b.pressed.emit()
			return
	push_error("宣传录制：画面上没有按钮 " + text)


func _until_deciding() -> void:
	while not night._deciding:
		await get_tree().process_frame


## 点开问话列表（翻到这句所在的那一组）停一下，再问。等它答完（字幕停 HOLD 秒）。
func _ask(q: String) -> void:
	while feed.talking or not feed.can_ask:
		await get_tree().process_frame
	feed.toggle_menu()
	await _wait(0.8)
	var groups := feed._ask_groups()
	if groups.size() > 1:
		for g: String in groups:
			if q in groups[g]:
				Sfx.play(main, &"click")
				feed._menu_group = g
				feed._fill_menu()
	await _wait(1.2)
	feed.ask(q)
	await feed.answered


## 档案电脑翻到它的学生卡，挨个翻这几页，每页停 secs 秒。
func _card(tabs: Array, secs: float) -> void:
	var ar: Control = p1.archive
	for i in ar.memes.size():
		if ar.memes[i].id == str(feed.visitor.meme):
			Sfx.play(main, &"key")
			ar.show_detail(i)
	for t: int in tabs:
		if t != ar.tab:
			await _wait(0.6)
			Sfx.play(main, &"key")
			ar._set_tab(t)
		await _wait(secs)


## 去第二页拿电话，拨电话本里的班主任，听完挂掉回第一页。
func _teacher(hold := 2.5) -> void:
	await main.go_to(2)
	await _wait(1.0)
	main._open_tool(&"phone")
	var pv: PhoneView = main._tool_view
	await _wait(1.5)
	var cs: Array = feed.visitor.get("contacts", [])
	var t: Array = cs.filter(func(c: Dictionary) -> bool: return c.get("teacher", false))
	pv._dial(t[0] if not t.is_empty() else cs.back())
	var last := ""
	var still := 0.0
	while still < hold:                               # 那头说完、字停了 hold 秒
		await get_tree().process_frame
		still = 0.0 if pv._lines.text != last or pv._lines.text.begins_with("拨号") or pv._lines.text.begins_with("嘟") else still + get_process_delta_time()
		last = pv._lines.text
	pv.close()
	await _wait(0.8)
	await main.go_to(1)


## 掀盖 → 停一下 → 按下去 → 监控屏闪红「无信号 / 清除成功」→ 再停一会儿。
func _seal() -> void:
	p1._press_seal()
	await _wait(1.2)
	p1._press_seal()
	while feed._card_title.text != "清除成功":
		await get_tree().process_frame
	await _wait(0.25)
	await _freeze(2.5)                                # 停在「清除成功」上（游戏里 0.3 秒后就切下一位）


## 整棵树暂停 secs 秒（画面停住，监控屏的雪花照样动），录完就退出，不会接下一位。
func _freeze(secs: float) -> void:
	get_tree().paused = true
	await _wait(secs)


## 往视口里塞一下假的鼠标点击（480×270 的坐标），不动真鼠标。
func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)


func _card_layer() -> EndCard:
	for c in main.get_children():
		if c is EndCard:
			return c
	return null


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout
