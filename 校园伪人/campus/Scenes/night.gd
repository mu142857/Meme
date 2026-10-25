class_name Night
extends Node

## 正式夜班（左上角不贴便利贴提醒，教学关以外不手把手；木木那段除外）（教学关之后，或者开始页面「直接开始」）：无尽，一晚 5～7 位来访者（Game.visitors_for），随机抽梗，真假随机（至少一个假的），
## 假货身上带 1～3 个破绽（VisitorGen）。每位：
##   出现 → 识别读数 → 传送抽屉到件（点开看申请单）→ 你随便查、随便问 → 按归档（放行）或者掀盖按封存（拦下）
## 判完不告诉你对不对（教学关以外不手把手）：读数窗只显示「已归档」/「已封存」。
## 三位都判完：两台显示器老电视关机 → 关灯（整个房间变黑）→ 黑底字卡：放走了几个假货、封错了几个真梗
## （只报数字）、馆长警告。错一个记一次警告（不是一晚一次），攒满 Game.MAX_WARNINGS 被辞退（游戏结束，重新开始）。
## 没被辞退：开灯、显示器重新开机（和开场一样闪着亮起来），下一晚（越往后破绽越少）。
## 成绩记在 Game：judged、correct。
## 每天最后一位是固定的特殊人物（VisitorGen.SCHEDULE，VisitorGen.night 排在队尾）：第 1 天嘉豪、第 2 天嘉欣、第 3 天高小星……
## 第 5 天最后一位是木木和三位 AI 姐姐（_mumu）：不用判，请你关注（不强制），帮你撤一次警告。

signal night_over(correct: int, total: int)

## 一晚几位看这是第几天：Game.visitors_for（6，第一轮以后慢慢多）。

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
var _partner: Dictionary = {}   # 同桌结伴两人同框：旁边没被选中的那一位（School.PAIR_TOGETHER）；判完一个，另一个接着判
var _first_up := true         # 这晚还没来过人：第一位进来前看一眼空校门（PRE_LOOK、STEPS_LEAD），之后判完直接接下一位
var _pair_hint := false        # 第一次两人同框（第 1 天第 3 位）贴着的那张便利贴，两个都判完撕掉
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
	main.get_node("PageInstruments").box_clicked.connect(_on_box)
	feed.mate_clicked.connect(_on_mate_clicked)
	feed.ask_blocked.connect(func() -> void:       # 「每个字都隔很久」「问完要愣很久」：说完之前点画面没反应，玩家以为卡死了
		if _running and not _mumu_here():
			note.nag("它还在说话，说完才能接着问。", 2.0))


var _running := false     # 夜班开始过了（教学关里封存盖归 Tutorial 管）


func start() -> void:
	_running = true
	_first_up = true
	_partner = {}
	feed.set_pair({}, 0)
	_correct = 0
	_missed = 0
	_wrong = 0
	_records = []
	Game.box_hint = ""
	Game.start_buffs()                            # 昨晚在商店买的东西今晚生效
	Game.lens_used = false                        # 原图透镜每晚一次
	feed.voice_on_answer = true
	feed.can_ask = true
	note.point(Rect2())
	note.hide_note()                              # 正式夜班不贴便利贴：开班时把前面留下的收掉（挡监控左上角的时间）
	Weather.today = Weather.roll(Game.night, gen.rng)  # 今天的天气（先定天气，来访者照着天气穿戴）
	for arg in OS.get_cmdline_user_args():          # 调试：--weather=小雨 / 大雨 / 阴 / 晴
		if arg.begins_with("--weather="):
			Weather.today = arg.get_slice("=", 1)
	Game.special_day = SpecialDay.of(Game.night)    # 每 5 天一个特殊日（停电晚自习、运动会、月考轮着来）
	if Game.special_day == "sports" and Weather.raining() and not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--weather=")):
		Weather.today = Weather.CLOUDY              # 作者 2026-10-24：下雨运动会就延期了，运动会那天只有晴、阴
	feed.set_weather(Weather.today)
	feed.set_blackout(Game.special_day == "blackout")
	Game.tonight = NightRules.roll(Game.night, gen)   # 今夜快讯：先抽规则，来访者照着规则生成
	if School._debug("video") != "":                # 录宣传视频：今晚没有快讯（_video_setup）
		Game.tonight = []
	_queue = gen.night(Game.visitors_for(Game.night), Game.night, NightRules.memes_needed())   # 最后一位是今天的特殊人物（VisitorGen.SCHEDULE）
	if "--special-first" in OS.get_cmdline_user_args() and not _queue.is_empty():   # 调试：今天的特殊人物排到第一位
		_queue.push_front(_queue.pop_back())
	for arg in OS.get_cmdline_user_args():          # 调试：--force=emo_panic,call_home 第一位换成带这些怪异的假货；--meme=niulai 指定梗
		if arg.begins_with("--force="):
			var meme := str(_queue[0].meme)
			for a2 in OS.get_cmdline_user_args():
				if a2.begins_with("--meme="):
					meme = a2.get_slice("=", 1)
			var base: Array = gen.roster.filter(func(r: Dictionary) -> bool: return r.meme == meme)
			if not base.is_empty():
				_queue[0] = gen.make_with(base[0], Array(arg.get_slice("=", 1).split(",")))
	_video_setup()
	if Game.box_night == Game.night:                # 开过老员工的箱子又关掉游戏重进：请假条、情报今晚接着算（情报按重新排的来访者再写）
		_box_effect(Game.box_item)
	Settings.can_return_to_title = false            # 快讯卡（第 150 层）开着时不能返回主菜单：菜单会被它盖住
	await get_tree().create_timer(0.8, false).timeout
	if (not Game.tonight.is_empty() or Game.special_day != "") and not "--no-bulletin" in OS.get_cmdline_user_args():   # 开班前先看快讯（之后夹在第二页的夹子上，随时能看）；调试截图 --no-bulletin 跳过
		var card := EndCard.new()
		main.add_child(card)
		var ls := ["第 %d 晚：今晚快讯" % Game.night] + SpecialDay.bulletin() + [Weather.bulletin()]   # 校园版：特殊日打头，再是天气
		for i in Game.tonight.size():
			ls.append("%d. %s" % [i + 1, Game.tonight[i].text])
		ls.append("只在今晚有效。贴在第二页的夹子上，随时能看。")
		await card._show(ls, "开始值班", [], true)
		card.queue_free()
	Settings.can_return_to_title = true
	if "--box-open" in OS.get_cmdline_user_args():    # 调试截图：开班就打开老员工的箱子
		_on_box()
	print("DBG next")
	_next()


## 录宣传视频（作者 2026-10-24）：--video=kunkun / jiahao，配 --night=9（电话已经解锁、当天没有特殊人物的规则）和 --weather=晴 / 小雨。
## 今晚没有快讯、来电、结伴、双胞胎、转学这些事件，第一位换成指定的人：
##   kunkun_fake（也写 kunkun）  假坤坤，晴天，只带「在学校练了两年半」这一条破绽（kunkun_practice），没有外貌怪异抢镜；
##   jiahao  真嘉豪（贾嘉豪，站着不蹲），小雨，没打伞，问起来「打伞？不酷。」；学生卡、刷卡、打给班主任都对得上。
##   jiahao_fake  同上，但是假的：只有打给班主任时「在班里打碟呢」这一处破绽。
func _video_setup() -> void:
	var which := School._debug("video")
	if which == "":
		return
	match which:                                     # 天气用 --weather=（要在生成来访者之前定好）
		"kunkun", "kunkun_fake":
			var base := gen.find_base("kunkun")
			if not base.is_empty():
				_queue[0] = gen.make_with(base, ["kunkun_practice"])
		"jiahao_fake":                                # 假嘉豪：下雨没打伞「打伞？不酷。」，学生卡都对得上，只有打给班主任「在班里打碟呢」这一处
			var base := gen.find_base("jiahao_01")
			if not base.is_empty():
				var v := gen.make_with(base, ["cool_in_class"])
				for i in 20:
					if not v.get("squat_pose", false):
						break
					v = gen.make_with(base, ["cool_in_class"])
				v.answers[Weather.Q_RAIN] = "打伞？不酷。"
				_queue[0] = v
		"jiahao":
			var base := gen.find_base("jiahao_01")
			if not base.is_empty():
				var v := gen._fresh(base)
				for i in 20:                             # 要站着的（蹲姿一半机会）
					if not v.get("squat_pose", false):
						break
					v = gen._fresh(base)
				v.answers[Weather.Q_RAIN] = "打伞？不酷。"
				_queue[0] = v


## 第 5 天最后一位：木木被三位 AI 姐姐（GPT、Claude、DeepSeek）送来上学（作者 2026-10-15 定的自嘲梗：
## 立绘和大部分代码都是 AI 做的，木木没用了，干脆进校园重新上学）。图是 Data/specials.json 第二条（Art/memes/mumu_ai.png，
## 四个人站在校门口）；图还没放进来就用第一条（他的海上小岛头像）顶着，台词照样走。
## 作者 2026-10-23：不强制关注，只请你关注（关注卡多了「下次吧」）；然后帮你撤掉一次警告（没警告就给硬币）。
## 高小星（第 3 天）是他的反面：一来就喊「爽啊」，放进去就多一次警告。
const C_MUMU := Color8(110, 222, 230)      # 木木：头像的海蓝、青绿
const C_GPT := Color8(140, 226, 170)
const C_CLAUDE := Color8(242, 160, 120)
const C_DEEPSEEK := Color8(140, 160, 255)
const MUMU_GIFT_COINS := 10


func _mumu() -> void:
	var p1: Node = main.get_node("PageMonitors")
	var specials: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/specials.json"))
	var ai := specials.size() > 1 and ResourceLoader.exists(str(specials[1].idle))
	current = specials[1 if ai else 0].duplicate(true)
	await feed.preview_unit(current)
	await feed.arrive(current)
	feed.can_ask = false
	note.say("最后一位……一下来了四个？读数卡住了。")
	await feed.scanned
	await get_tree().create_timer(0.6, false).timeout
	await feed.say("GPT：你好呀，我们是送他来上学的。", 1.4, C_GPT)
	await feed.say("GPT：同学的立绘，是我照着 Maggie 画的。", 1.6, C_GPT)
	await feed.say("Claude：这个游戏的代码，大部分是我写的。", 1.6, C_CLAUDE)
	await feed.say("DeepSeek：剩下的，我也能写。", 1.6, C_DEEPSEEK)
	await feed.say("GPT：所以我们商量了一下……", 1.0, C_GPT)
	await feed.say("Claude：木木以后，真没什么用了。", 1.8, C_CLAUDE)
	await feed.prompt("木木：……你好，我是木木，这个游戏的「开发者」。", ["你好", "节哀顺变", "那你还会什么？"], C_MUMU)
	await feed.say("木木：所以我来上学了。重新学点东西。", 1.6, C_MUMU)
	if Game.warnings > 0:
		await feed.say("木木：听说前两天高小星来过？校长的记录，我帮你删一条。", 2.0, C_MUMU)
		Game.warnings -= 1
		Sfx.play(self, &"buy")
		note.say("校长的警告记录少了一条（现在 %d/%d）。" % [Game.warnings, Game.MAX_WARNINGS])
	else:
		await feed.say("木木：一次警告都没有？给你刷几个硬币。", 1.6, C_MUMU)
		Game.coins += MUMU_GIFT_COINS
		Sfx.play(self, &"buy")
		note.say("硬币罐里凭空多了 %d 枚硬币。" % MUMU_GIFT_COINS)
	await get_tree().create_timer(1.6, false).timeout
	var followed := Game.following
	if OS.has_feature("web") and not followed:
		var r := [null]
		Game.check_follow(func(ok: bool) -> void: r[0] = ok)
		while r[0] == null:
			await get_tree().process_frame
		followed = r[0]
	if not followed:
		await feed.say("木木：要是觉得还行，能关注一下作者吗？不关注也没关系。", 2.0, C_MUMU)
		var card := FollowCard.new()
		card.position = p1.archive.position
		p1.get_node("Archive").add_child(card)
		var done := [""]
		card.followed.connect(func() -> void: done[0] = "yes")
		card.skipped.connect(func() -> void: done[0] = "no")
		while done[0] == "":
			await get_tree().process_frame
		await feed.say("木木：谢谢关注！最爱你们了！" if done[0] == "yes" else "木木：好，下次一定。", 1.6, C_MUMU)
	else:
		await feed.say("木木：你早就关注了？最爱你们了！", 1.6, C_MUMU)
	await feed.say("DeepSeek：走吧，要上课了。", 1.2, C_DEEPSEEK)
	Game.mumu_done = true
	Achievements.unlock("mumu")
	await _mumu_pass("他们进去了。木木刷的是一张新生卡。")


## 校园版：班主任打电话到门卫室（作者 2026-10-23：夜里电话响，某班主任说我们班 XX 今天请假 / 住院 / 转走了）。
## 铃响几下 → 一张字卡把话写出来 → 之后记在夹子上的今晚快讯里。XX 之后会来：真人有正当理由，假货不知道这回事。
func _teacher_call(c: Dictionary) -> void:
	c["rang"] = true
	await get_tree().create_timer(0.6, false).timeout
	for i in 3:
		Sfx.play(self, &"ring")
		await get_tree().create_timer(0.7, false).timeout
	Settings.can_return_to_title = false
	var card := EndCard.new()
	main.add_child(card)
	await card._show(c.lines, "挂电话")
	card.queue_free()
	Settings.can_return_to_title = true


## 木木自己进去了：算放行、判对，不用按绿键。
func _mumu_pass(line := "它进去了。这个 bug 没人修。") -> void:
	var p1: Node = main.get_node("PageMonitors")
	Game.cycle_judged += 1
	Game.cycle_correct += 1
	_records.append({"label": "林木木", "sealed": false, "fake": false, "right": true, "tells": "", "always_pass": true, "v": current})
	Game.judged += 1
	Game.correct += 1
	_correct += 1
	Game.coins += Game.COIN_PER_RIGHT
	feed.burst(feed.clear_visitor)
	p1.set_readout("已放行")
	note.say(line)
	await get_tree().create_timer(3.0, false).timeout
	p1.set_readout("待机中")
	note.hide_note()          # 便利贴贴在监控左上角，留着会一直挡住时间（正式夜班平时不贴）
	feed.can_ask = true


signal night_step_done

## 放行以后停多久接下一位（人已经一花没了、读数写着「已放行」）。加上下一位的脚步声 CctvFeed.NEXT_LEAD，约 1 秒能问话。
const RELEASE_HOLD := 0.35


func _next() -> void:
	if _queue.is_empty():
		_end()
		return
	current = _queue.pop_front()
	if _pair_hint:
		_pair_hint = false
		note.hide_note()
	if str(current.get("meme", "")) == "mumu_event":   # 第 5 天最后一位：木木和 AI 姐姐（不用判）
		await _mumu()
		_next()
		return
	_partner = {}
	if School.PAIR_TOGETHER and str(current.get("pair", "")) == "first" and not _queue.is_empty() and str(_queue[0].get("pair", "")) == "second":
		_partner = _queue.pop_front()                # 同桌结伴：两个人一起站在校门口（前一个站左边）
		current["pair_side"] = -1
		_partner["pair_side"] = 1
	for c: Dictionary in Game.calls:                  # 校园版：班主任来电，在这一位来之前响（Shared/school.gd）
		var before := str(c.get("before", ""))
		if (before == str(current.meme) or (not _partner.is_empty() and before == str(_partner.meme))) and not c.get("rang", false):
			await _teacher_call(c)
	feed.set_pair(_partner, int(current.get("pair_side", 0)))
	await feed.preview_unit(current, CctvFeed.PRE_LOOK if _first_up else 0.0)   # 前摇：每晚第一位先看一眼空校门；之后判完直接接（封存的「清除成功」卡在这里切走）
	await feed.arrive(current, true, CctvFeed.STEPS_LEAD if _first_up else CctvFeed.NEXT_LEAD)   # 再听到脚步声，人才进来
	_first_up = false
	if str(current.get("greet", "")) != "":         # 来访剧情：它一进门先主动说一句（第几次来、上次怎么样）
		feed.can_ask = false                        # 说完之前不能问话：不然问话和开场白往同一行字幕里抢着打字
		await get_tree().create_timer(0.6, false).timeout
		while feed.talking:                         # 进门那一下已经点开问了一句：等它答完
			await get_tree().process_frame
		await feed.say(str(current.greet), 2.0)
		feed.can_ask = true
	if str(current.get("pair_greet", "")) != "":    # 校园版：同桌结伴，前后脚来（前一个说同桌在后面，后一个说跟前面那个一起来的）
		feed.can_ask = false
		await get_tree().create_timer(0.5, false).timeout
		while feed.talking:
			await get_tree().process_frame
		if _partner.is_empty():
			await feed.say(str(current.pair_greet), 2.2)
		else:                                        # 两人同框：一人一句，前面写名字
			await feed.say("%s：%s" % [str(current.label), str(current.pair_greet)], 2.2)
			await feed.say("%s：%s" % [str(_partner.label), str(_partner.pair_greet)], 2.2)
			feed.say("（点画面另一边，或者列表里「换问另一位」，换着问。）", 2.4, Color8(150, 236, 170))
			if Game.night == School.PAIR_FROM:        # 第一次同框（作者 2026-10-23：第 1 天就有，和前作一眼不一样）：老员工提醒一句
				_pair_hint = true
				note.say("两个人一起来：分开问、分开判。可能都是真的，也可能有一个是假的。点画面另一边或「换问另一位」切换。")
				get_tree().create_timer(PAIR_HINT_SECONDS, false).timeout.connect(_drop_pair_hint)   # 手机上便利贴挡住左边那位的头：看一会儿就撕
		feed.can_ask = true
	if current.get("slip_hint", false):              # 带附条的真身（前两周）：提醒一句去翻申请单
		feed.can_ask = false
		await get_tree().create_timer(0.4, false).timeout
		while feed.talking:
			await get_tree().process_frame
		await feed.say("请假条上夹了张附条，麻烦看一下。", 2.0)
		feed.can_ask = true
	main.get_node("PageInstruments").set_delivery(true)
	_deciding = true


func _on_drawer() -> void:
	if not _running:                             # 教学关里抽屉归 Tutorial 管
		return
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


# ---------------------------------------------------------------------------
# 老员工留下的箱子（2.0，玩家「爱玩各种游戏的肉包」的建议）：第二页洞洞板上，每天开班后能打开一次，
# 随机拿到一样（Game.BOX_ODDS）：3 / 5 枚硬币、一张情报便利贴（今晚第几位该查哪一项，一定是真的）、
# 老员工的请假条（今晚判错不记警告）、或者一句吐槽。开过的马上单独存一笔（Cloud.save_box），关掉游戏重进也开不了第二次。
# 调试：--box=coins3 / coins5 / intel / leave / none 指定开出来的东西，--box-open 开班就自动打开一次（截图用）。
# ---------------------------------------------------------------------------

const BOX_GRUMBLES := [
	"「暖壶在柜子后面，自己烧水。」",
	"「校长查岗一般在两点。两点前把脚放下来。」",
	"「那台拍立得别修了，修好了更吓人。」",
	"「硬币我都拿去买冰红茶了，一瓶都没中。」",
	"「嘉豪的帽子底下长什么样，我值了三年班也没看清。」",
	"「夜里别喝太多水，厕所在操场那头。」",
	"「今天没有。明天再来翻。」",
	"「钥匙板上空着的那个钩子，别问。」",
	"「下雨天说忘带伞的，十个里九个是真忘了。」",
]
## 情报：破绽是哪一类（anomalies.json 的 cat）→ 便利贴上怎么说、监控左上角那行的短句
const BOX_CHECKS := {
	"问话": ["多问他几句，答的和学生卡对一对", "多问几句"],
	"学校问话": ["问问他学校里的事", "问学校的事"],
	"眼睛": ["盯着他的眼睛，和学生卡照片对一对", "对照片"],
	"嘴": ["盯着他的脸，和学生卡照片对一对", "对照片"],
	"颜色": ["看看他的颜色，和学生卡照片对一对", "对照片"],
	"形状": ["看看他的样子，和学生卡照片对一对", "对照片"],
	"表面": ["看看他身上，和学生卡照片对一对", "对照片"],
	"冒牌": ["看看他身上戴的，和学生卡照片对一对", "对照片"],
	"动作": ["多看他一会儿，看他怎么动", "看他怎么动"],
	"监控": ["留神监控画面，和平时比一比", "看监控画面"],
	"声音": ["听听他说话的声音", "听声音"],
	"请假条": ["看看他的请假条，和学生卡对一对", "看请假条"],
	"签字": ["看看请假条上的签字和班级", "看签字"],
	"测温": ["拿测温枪测一测", "测体温"],
	"读数": ["盯着识别读数窗", "看读数"],
	"情绪": ["拿情绪扫描仪扫一扫", "扫情绪"],
	"关系": ["打给他的同桌问问", "打给同桌"],
	"班主任": ["打给他的班主任问问", "打给班主任"],
	"学生卡": ["翻翻学生卡上的刷卡记录", "看刷卡记录"],
	"安排表": ["对对今晚的安排表", "对安排表"],
	"天气": ["看看他打没打伞", "看伞"],
	"运动会": ["看看他胸前的号码布", "看号码布"],
	"月考": ["看看他的准考证", "看准考证"],
}


func _on_box() -> void:
	if not _running:
		note.nag("老员工的箱子。先跟着学完今天的，再来翻。")
		return
	if Game.box_night == Game.night:
		note.nag("今天已经翻过了。明天再来。")
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var item := Game.roll_box(rng)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--box="):
			item = arg.get_slice("=", 1)
	Game.box_night = Game.night
	var gained := 0
	var text := ""
	match item:
		"coins3", "coins5":
			gained = 3 if item == "coins3" else 5
			Game.coins += gained
			Sfx.play(main, &"coin_jar")
			text = "箱底拿皮筋捆着 %d 枚硬币。便利贴：「拿去买瓶水。」" % gained
		"intel":
			print("DBG intel start")
			_box_effect(item)
			print("DBG intel done ", Game.box_hint)
			if Game.box_hint == "":                 # 今晚剩下的人里挑不出能说的（都判完了）：当成一句吐槽
				item = "none"
			else:
				text = "箱底压着一张便利贴，是老员工的字：" + _box_note
		"leave":
			_box_effect(item)
			text = "一张请假条，签着老员工的名字：「今晚出了错，算我头上。」今晚判错不记警告。"
	if item == "none":
		text = "箱子里只有一张便利贴：" + BOX_GRUMBLES[rng.randi() % BOX_GRUMBLES.size()]
	Game.box_item = item
	print("DBG a")
	Cloud.save_box(gained)
	print("DBG b")
	main.get_node("PageInstruments").refresh_box()
	print("DBG c")
	if item in ["intel", "leave"]:
		note.say(text)                             # 有用的那两样一直贴着，判完这一位才撕（监控左上角那行一直写着）
		print("DBG d")
		Achievements.unlock("old_box")
		print("DBG e")
	else:
		note.nag(text, 5.0)


var _box_note := ""   # 情报便利贴上的那句（_box_effect 写）


## 箱子里开出来的、管今晚的东西生效：请假条挂进今晚的道具；情报从今晚还没判的人里挑一位写一句。
func _box_effect(item: String) -> void:
	if item == "leave":
		Game.buffs["leave"] = 1
		Game.buffs_changed.emit()
	elif item == "intel":
		_box_intel()
		Game.buffs_changed.emit()


## 情报一定是真的：挑今晚还没判的一个假货，说出它身上一处破绽该怎么查；今晚剩下的都是真的，就挑一位说「是真的」。
## 「第几位」按今晚进门的顺序数（判过的 + 排在前面的）。
func _box_intel() -> void:
	Game.box_hint = ""
	_box_note = ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ahead := []                                 # [第几位, 来访者]
	var n := _records.size()
	if not current.is_empty() and (_records.is_empty() or not is_same(_records.back().v, current)):
		n += 1
		ahead.append([n, current])
	if not _partner.is_empty():
		n += 1
		ahead.append([n, _partner])
	for v: Dictionary in _queue:
		if str(v.get("meme", "")) == "mumu_event":    # 第 5 天的木木那一段不用判，不算一位
			continue
		n += 1
		ahead.append([n, v])
	print("DBG ahead ", ahead.size())
	var fakes := ahead.filter(func(a: Array) -> bool:
		return a[1].get("fake", false) and NightRules.should_seal(a[1]) and not _intel_checks(a[1]).is_empty())
	print("DBG fakes ", fakes.size())
	if not fakes.is_empty():
		var pick: Array = fakes[rng.randi() % fakes.size()]
		var checks := _intel_checks(pick[1])
		var c: Array = checks[rng.randi() % checks.size()]
		print("DBG pick ", c)
		_box_note = "「今晚第 %d 位，%s。」" % [pick[0], c[0]]
		Game.box_hint = "第%d位　%s" % [pick[0], c[1]]
		return
	var reals := ahead.filter(func(a: Array) -> bool: return not a[1].get("fake", false) and not NightRules.should_seal(a[1]))
	if not reals.is_empty():
		var pick: Array = reals[rng.randi() % reals.size()]
		_box_note = "「今晚第 %d 位是真的，别冤枉了。」" % pick[0]
		Game.box_hint = "第%d位是真的" % pick[0]


## 这个假货身上的破绽，各该怎么查（BOX_CHECKS 里有的才算；没照今夜快讯做的那种说「对对快讯」）。
func _intel_checks(v: Dictionary) -> Array:
	var out := []
	for id: String in v.get("tells", []):
		var cat := str(gen.find(id).get("cat", ""))
		if BOX_CHECKS.has(cat):
			out.append(BOX_CHECKS[cat])
	if not v.get("rule_tells", []).is_empty():
		out.append(["对一对今晚快讯", "对快讯"])
	return out


## 掀封存盖：只有正在判一位的时候能掀开。别的时候（木木在、两位之间）盖子马上合回去，
## 不然掀开的盖子会留到下一位，下一位点一下就直接封了。
func _on_seal_opened() -> void:
	if not _running or _deciding:
		return
	main.get_node("PageMonitors").close_seal()
	if _mumu_here():
		note.nag("拦不住。门禁认不出它。")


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
	Story.note_visit(current, sealed)                # 来访记录：真身来过几次、上次放行还是封存
	if not (_pair_hint and not _partner.is_empty()):   # 第一次同框的便利贴：两个都判完才撕（_next 里）
		note.hide_note()
	var capturing := [sealed]
	if sealed:
		(func() -> void:
			await feed.capture(true)                  # 停在「清除成功」上，等下一位的前摇直接切走
			capturing[0] = false).call()
	else:
		main.get_node("PageMonitors").close_seal()   # 掀开盖子又改按了绿键：盖子合上，别留给下一位
		feed.burst(feed.clear_visitor)
		main.get_node("PageMonitors").set_readout("已放行")
		if str(current.get("meme", "")) == "gaoxiaoxing":   # 高小星：放进去了，回头喊一声，警告记一笔（晚上结束时算）
			note.say("他进去了，回头喊了一声：「爽啊！」……校长那边多了一条记录。")
	var covered := ""                              # 判错了但被道具兜住：不算错
	if not right:
		if Game.has_buff("leave"):                   # 老员工的请假条：今晚的错都算他头上（不用掉）
			covered = "请假条"
		elif fake and not sealed and Game.use_buff("fake_id"):
			covered = "检讨书"
		elif not need and sealed and not current.get("always_pass", false) and Game.use_buff("pardon"):
			covered = "道歉信"
		elif need:
			_missed += 1                             # 该封没封（假货，或者今晚封锁的梗）
		else:
			_wrong += 1
	if right:
		Game.coins += Game.COIN_PER_RIGHT
	_records.append({"label": str(current.get("label", current.get("meme", "？"))), "sealed": sealed, "fake": fake,
		"right": right, "tells": gen.describe(current), "always_pass": current.get("always_pass", false),
		"covered": covered, "quarantine": NightRules.quarantined(str(current.get("meme", ""))), "v": current})                       # 整位来访者，开发者模式（F8）拿来摊开谜底
	if sealed:                                       # 封存：无信号 → 清除成功放完就直接下一位（作者：再看空走廊不对）
		while capturing[0]:
			await get_tree().process_frame
	else:                                            # 放行：人一花没了、读数「已放行」，停一下就接下一位
		await get_tree().create_timer(RELEASE_HOLD, false).timeout   # （原来 3 + 1 秒；作者 2026-10-23：判完等太久）
		if str(current.get("meme", "")) == "gaoxiaoxing":   # 「爽啊」那张便利贴留着看完（原来贴上同一帧就被撕掉了）
			await get_tree().create_timer(2.5, false).timeout
			note.hide_note()
	if current.get("meme", "") == "mumu":
		night_step_done.emit()       # 木木判完，回到 start() 里接着 _next()
	elif not _partner.is_empty():    # 两人同框：判完一个，旁边那位走到中间接着判
		current = _partner
		_partner = {}
		feed.set_pair({}, 0)
		feed.set_visitor(current)
		main.get_node("PageInstruments").set_delivery(true)
		_deciding = true
	else:
		_next()


## 第一次同框的便利贴：贴 PAIR_HINT_SECONDS 秒，或者一换人就撕（手机小屏上它盖住左边那位的头，1.0 测试玩家说看不见）。
const PAIR_HINT_SECONDS := 8.0


func _drop_pair_hint() -> void:
	if _pair_hint:
		_pair_hint = false
		note.hide_note()


## 两人同框：换问另一位（点画面另一边，或者问话列表里「换问另一位」）。识别、问话、请假条、判定都跟着换到它身上。
func _on_mate_clicked() -> void:
	if not _deciding or _partner.is_empty() or feed.talking or not feed.can_ask:
		return
	var other := _partner
	_partner = current
	current = other
	feed.set_pair(_partner, int(current.get("pair_side", 0)))
	_drop_pair_hint()
	feed.set_visitor(current)                    # 换过去要重新识别一遍（读数跟着人）
	note.nag("现在问的是%s。" % str(current.label), 1.6)


# ---------------------------------------------------------------------------
# 主线剧情和卷铺盖（作者 2026-10-13：卷铺盖东西太少，直接就结束了；要来一波剧情大更新）。内容都在 Data/chapters.json。
# ---------------------------------------------------------------------------

static var _story_main := {}


static func chapters() -> Dictionary:
	if _story_main.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://Data/chapters.json"))
		_story_main = d if d is Dictionary else {"chapters": [], "fired": {}}
	return _story_main


## 撑过第 day 天：这一天有信就出一封（交班单、商店都走完以后）。最后一章读完拿成就。
func _chapter(day: int) -> void:
	for c: Dictionary in chapters().get("chapters", []):
		if int(c.get("day", 0)) != day:
			continue
		var card := EndCard.new()
		main.add_child(card)
		await card.show_letter(str(c.get("who", "老员工")), c.get("lines", []))
		card.queue_free()
		if c.get("last", false):
			Achievements.unlock("story_main")


## 警告攒满：手里的硬币够买「撤销一次警告」的话，馆长给一次机会。买了返回 true（接着值班）。
func _last_chance(card: EndCard) -> bool:
	var item := {}
	for it: Dictionary in Game.SHOP:
		if it.id == "unwarn":
			item = it
	var price := Game.price_of(item) if not item.is_empty() else 0
	if item.is_empty() or Game.coins < price:
		return false
	var lines: Array = Array(chapters().get("fired", {}).get("last_chance", [])) + ["你手里有 %d 枚硬币。" % Game.coins]
	var pick := await card.show_letter("校长", lines, ["交消处分申请（%d 枚）" % price, "卷铺盖走人"])
	if not pick.begins_with("交消处分") or not Game.buy("unwarn"):
		return false
	Sfx.play(card, &"buy")
	Achievements.unlock("last_chance")
	return true


## 被辞退：馆长收工牌 → 这一局的总结 → 老员工留给下一个人的便利贴 → 屋里黑着、监控屏自己亮起来，
## 今晚放进来的那个伪人（没有就是封错的那位真梗）冲你说一句 → 辞退字卡「重新开始」。
func _fired_story(card: EndCard) -> void:
	var f: Dictionary = chapters().get("fired", {})
	var memo: Array = Array(f.get("memo", [])).map(func(l: String) -> String: return l % Game.night if "%d" in l else l)
	await card.show_letter("校长", memo)
	await card.show_letter("校长", ["你一共值了 %d 晚。" % Game.night, "判了 %d 位，判对 %d 位。" % [Game.judged, Game.correct],
		"拦下过 %d 个伪人。" % int(Achievements.stats.get("sealed", 0)), "最远撑到过第 %d 天。" % maxi(int(Achievements.stats.get("best_night", 0)), Game.night)],
		[], "这一局")
	await card.show_letter("老员工", f.get("note", []))
	var last := {}
	var line := ""
	for r: Dictionary in _records:                    # 今晚放走的假货；没有的话，封错的真梗
		if r.get("fake", false) and not r.get("sealed", false) and str(r.get("covered", "")) == "":
			last = r.get("v", {})
			line = str(f.get("missed", ""))
	if last.is_empty():
		for r: Dictionary in _records:
			if not r.get("fake", false) and r.get("sealed", false) and not r.get("quarantine", false):
				last = r.get("v", {})
				line = str(f.get("wrong", ""))
	if not last.is_empty() and line != "":
		var p1: Node = main.get_node("PageMonitors")
		p1.set_readout("")
		p1.set_screen_power(0, true, 0.6)              # 屋里还黑着，只有监控屏亮起来
		await get_tree().create_timer(0.8, false).timeout
		feed.set_visitor(last, false)
		await get_tree().create_timer(1.2, false).timeout
		await feed.say(line, 2.4)
		feed.burst(feed.clear_visitor)
		await get_tree().create_timer(0.6, false).timeout
		p1.set_screen_power(0, false)
		await get_tree().create_timer(0.6, false).timeout
	await card.show_fired(Game.night)


## 评上三好门卫（Game.SHOP 的 dayshift，前作的白班调令）那天交班以后（作者 2026-10-13：玩到这里很不容易，要谢谢玩家，再放开发者列表，但还能接着玩）：
## 黑底两张字卡（调令送到、作者的感谢）→ 屋里还黑着，只有监控屏亮起来，一页一页翻开发者列表（点屏幕翻页，
## 和开始菜单「开发人员」是同一套，Scenes/credits_view.gd）→ 最后一张字卡接回调令的梗：生效日期没填，今晚照常上班。
func _dayshift_thanks() -> void:
	var card := EndCard.new()
	main.add_child(card)
	await card._show(["第 %d 晚 · 交班以后" % Game.night, "光荣榜贴出来了。", "「三好门卫」", "名字一栏，写的是你。"], "继续")
	await card._show(["能值到这一晚，真的很不容易。",
		"这么多个晚上，你盯着一位又一位来访者，",
		"认出了它们没藏好的地方。",
		"谢谢你一直替学校守着门。",
		"—— 小名是木木"], "继续")
	card.queue_free()
	var p1: Node = main.get_node("PageMonitors")
	p1.set_readout("")                               # 读数窗别留着上一位的识别结果
	p1.set_screen_power(0, true, 0.6)                 # 屋里还黑着，只有监控屏亮起来
	await get_tree().create_timer(0.8, false).timeout
	var credits := CreditsView.new()
	credits.open(feed)
	await credits.closed
	p1.set_screen_power(0, false)
	await get_tree().create_timer(0.6, false).timeout
	var last := EndCard.new()
	main.add_child(last)
	await last._show(["光荣榜上，三好门卫那一栏是你的名字。", "照片那一格，还空着。", "今晚，照常上班。"], "接着值班")
	last.queue_free()


func _end() -> void:
	Settings.can_return_to_title = false          # 交班单、商店、考评都盖在开始菜单上面：这一段不能返回主菜单，下一晚 start() 再打开
	night_over.emit(_correct, _records.size())
	note.hide_note()
	feed.can_ask = false
	await get_tree().create_timer(1.0, false).timeout
	await main.end_night()                       # 显示器关机 + 关灯
	feed._card.visible = false                   # 最后一位是封存的：「清除成功」卡别留到下一晚开机
	if _missed + _wrong > 0:
		Game.warnings = mini(Game.MAX_WARNINGS, Game.warnings + _missed + _wrong)   # 错几个记几次
		Game.perfect_streak = 0
	else:
		Game.perfect_streak += 1
	var day_bonus := 0                            # 特殊日全对奖励（SpecialDay.bonus）：成绩单上单独写一块
	if Game.special_day != "" and _missed + _wrong == 0 and not _records.is_empty():
		day_bonus = SpecialDay.bonus(Game.night)
		Game.coins += day_bonus
	var card := EndCard.new()
	card.day_bonus = day_bonus
	main.add_child(card)
	if Game.warnings >= Game.MAX_WARNINGS and not await _last_chance(card):
		Cloud.clear_run()                        # 先把存档作废：辞退剧情里关掉游戏也回不来
		Achievements.note_fired()
		await _fired_story(card)
		Game.reset_run()
		Game.restart_scene()
		return
	Achievements.note_night(Game.night, _missed, _wrong, _records.size())
	var cycle_lines := EndCard.settle_cycle(Game.night) if Game.cycle_end(Game.night) else []   # 一轮的最后一天：考评奖金先发
	Cloud.save_run(Game.night + 1)               # 结算完马上存（记成下一天）：在交班单、商店上关掉游戏也躲不掉警告
	if not cycle_lines.is_empty():
		await card.show_cycle(cycle_lines)
	var pick := await card.show_night(Game.night, _missed, _wrong, Game.warnings, Game.MAX_WARNINGS, _records, _correct)
	card.queue_free()
	if Game.owned.has("dayshift") and not Game.dayshift_thanked:   # 今晚在小铺买下了白班调令：感谢 + 开发者列表，一局一次
		Game.dayshift_thanked = true
		await _dayshift_thanks()
	await _chapter(Game.night)                   # 主线：撑过特定的几天，老员工 / 馆长留一封信（Data/chapters.json）
	if pick == "保存并退出":                       # 交班单上「保存并退出」：存成下一天开头（商店里买的也算进去），回开始菜单
		Cloud.save_run(Game.night + 1)
		Cloud.submit_ranks()
		Game.pending_start = ""
		Game.buffs = {}                            # 今晚的道具用完了，别挂在开始菜单那块监控的时间下面（继续时 load_run 也会清）
		Game.restart_scene()          # 重新开机，开始菜单上是「继续：第 N 天」
		return
	Game.set_night(Game.night + 1)
	Cloud.save_run()                             # 每过完一天存一次档：退出以后从这一天开头接着玩
	Cloud.submit_ranks()
	await main.begin_night()                     # 开灯 + 显示器重新开机
	start()
