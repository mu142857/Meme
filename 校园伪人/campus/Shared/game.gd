extends Node

## 自动加载「Game」：现在是第几晚，哪些装备解锁了。以后的来访者、计分、存档也放这里。
## 解锁表照 设计/游戏设计草案.md 第 9 节：周一对讲机加全部免费工具，周二安检托盘，周三测温枪，
## 周四情绪扫描仪，周五电话，周六胶片机位和原图透镜（放大镜）。
## 没解锁的装备在第二页的暗处躺着（不受灯光照，见 page_instruments.gd）。

signal night_changed
signal dev_changed
signal owned_changed     # 买了收藏品（第二页墙上的嘉豪签名照看它）
signal buffs_changed     # 今晚生效的道具变了（开班、用掉一张）：监控画面左上角那行「已激活」跟着改

## 档案馆按类型分五个单元（设计草案 5.7）。来访者走进自己类型的单元，监控切到那个单元的机位。
const UNITS := {"人类": "A", "画中人": "B", "动物": "C", "画中兽": "D", "实体": "E"}
## F 区是禁区：不属于任何类型，任何东西不得出入。出现在 F 区、说要去 F 区、申请单上写着 F 区的，都不对。
const FORBIDDEN := "F"

## 2026-10-12 改成按 14 天一轮排（作者：夜班无尽，14 天一个节点，越往后破绽越隐蔽，要靠工具）：
## 第 3 天测温枪、第 5 天情绪扫描仪、第 7 天电话（关系类破绽要打电话）、第 10 天原图透镜（每晚一次）。
const UNLOCK_NIGHT := {
	&"intercom": 1, &"archive": 1, &"drawer": 1, &"camera": 1, &"coin_jar": 1, &"boards": 1,
	&"tray": 99, &"thermometer": 3, &"scanner": 5, &"phone": 7, &"film": 99, &"lens": 10,
}

## 夜班是无尽的，CYCLE 天一轮（两周）。每轮最后一天结束有一张考评字卡（Scenes/end_card.gd 的 show_cycle）。
## 难度曲线在 Shared/visitor_gen.gd（一轮里越来越隐蔽，过了第一轮一直停在最难那档）。
const CYCLE := 14

## 判错一位（放走假货或者封错真梗）馆长就记一次警告——按错的个数记，不是一晚记一次（作者 2026-10-12：一晚一次等于无限天）；
## 攒满 MAX_WARNINGS 次被辞退，游戏结束。假证件、赦免令兜住的不算。
## 改成 1 就是错一次直接结束。
const MAX_WARNINGS := 7

## 判对一位馆长发几枚硬币（作者 2026-10-13：一位只给 1 枚，攒 200 枚的白班调令要到第 33 天左右，商店也样样显贵；
## 改成 2 枚，一枚不花大约第 18 天攒够调令）。
const COIN_PER_RIGHT := 2

## 商店（一晚结束后去）。买的东西管下一晚（撤销警告当场生效）。价格单位：硬币（判对一位得 COIN_PER_RIGHT 枚）。
## 2026-10-13 判对一位改发 2 枚以后，管一晚的道具涨价（作者定的价）：假证件、赦免令 5，外貌检测仪 7，测谎服务 11，
## 撤销警告 12、每买一次贵 3 枚（UNWARN_STEP）。收藏品（冰红茶、签名照、三好门卫评选）不动，攒钱买它们快了一倍。
const SHOP := [
	{"id": "fake_id", "name": "检讨书", "price": 5, "desc": "下一晚放走的第一个假货，交一份检讨书，校长不追究。"},
	{"id": "pardon", "name": "道歉信", "price": 5, "desc": "下一晚拦错的第一个真人，写封道歉信，放回来，不记过。"},
	{"id": "lookscan", "name": "读卡器升级", "price": 7, "desc": "下一晚每一位刷完卡，读数窗会再报一次长相正不正常。前几天最好用。"},
	{"id": "liedetector", "name": "心理老师热线", "price": 11, "desc": "下一晚问话时，心理老师在电话那头听着，字幕后面直接标【说谎】或【真话】。越往后越值。"},
	{"id": "unwarn", "name": "消处分申请", "price": 12, "desc": "校长的警告减一。马上生效。每交一次贵 3 枚。"},
	# 商店第二页：收藏品（keep），买了一直留在手里（记在 owned），不管下一晚。max：最多买几个（0 = 不限）。
	# 冰红茶：一局里买的第一瓶，瓶盖中奖，马上返 gold 枚硬币（15 买、拿回 20）；
	# 以后再买都是「谢谢惠顾」，一枚不返（不然能无限刷钱）。
	{"id": "icetea", "name": "冰红茶", "price": 15, "keep": true, "max": 0, "gold": 20, "desc": "冰柜最底下那箱，冰得扎手。拧开瓶盖看看，这一箱有中奖的。"},
	{"id": "jiahao_photo", "name": "嘉豪签名照", "price": 23, "keep": true, "max": 1, "desc": "只有一张，他自己拿来寄卖的。口罩没摘。挂在仪器页墙上，点开看。"},
	# 三好门卫评选（id 还叫 dayshift：前作的白班调令，存档和排行榜的「金色名字」都认这个 id）。
	# 作者 2026-10-23：「原来的金色名字别删掉，换一个方式出售」。不摆在货架上：小卖部隔壁公告栏的光荣榜，值满 min_night 天才能交申请表。
	# 200（作者 2026-10-24：金色名字不能比角色特批 233 贵）：第 14 天起能交，判对 95% 一枚不花第 14 天约 175 枚，再过两天左右就够；
	# 和角色特批一起买要到第 30 天左右。
	{"id": "dayshift", "name": "三好门卫评选", "price": 200, "keep": true, "max": 1, "min_night": 14, "board": true,
		"desc": "值满 14 天能申请。交评选费、填申请表，名字贴上光荣榜，排行榜上变金色。"},
	# 角色特批（作者 2026-10-23）：买了就能在木木的下一部游戏里设计一个角色。真兑现，所以一辈子只能买一次（跨局，
	# 记在 Achievements.special_pass，被辞退也不清），买下弹一张特批函（Scenes/pass_letter.gd），截图私信木木。
	# 233（作者 2026-10-23：666 太多）：判对 95%、不怎么花钱，大约第 19～20 天攒够；边攒边买道具的要到 25 天左右（设计/改动清单.md）。
	{"id": "mumu_pass", "name": "木木新作·角色特批", "price": 233, "keep": true, "max": 1, "desc": "木木的下一部游戏里，有一个角色由你设计。买下发特批函，截图私信木木。一辈子只批一次。"},
]

## 重开一局 / 回到开机（返回主菜单开新局、被辞退、保存并退出）：先把旧的主场景立刻释放，再换上新的。
## 不能用 reload_current_scene（iPhone 卡死，2026-10-24）：它先把旧场景移出场景树、到帧末才释放，
## 中间旧场景里还在 `while ...: await get_tree().process_frame` 的协程醒过来，get_tree() 已经是空的；
## 网页正式版里 await 空值会立刻返回，循环就在一帧里转不停，主线程卡死（教学关中途返回主菜单再点「直接开始」必现）。
## 立刻 free 以后，属于旧场景的协程醒来时发现对象没了，自己就作废了。
func restart_scene() -> void:
	_restart_scene.call_deferred()


func _restart_scene() -> void:
	var tree := get_tree()
	var old := tree.current_scene
	if old != null:
		tree.root.remove_child(old)
		old.free()
	tree.change_scene_to_file("res://Scenes/main.tscn")

var night := 1
var coins := 0
var swipes := {}        # 校园版：今晚已经刷卡进过校的（学生卡 id -> "21:43"），学生卡「数值」页显示（VisitorGen.night 每晚生成）
var timetable := {}     # 校园版：今晚各班的安排（"高一"/"高二"/"高三" -> 每个班的安排，高三 9 个班），第二页夹子上的「今晚安排表」
var lessons := {}       # 校园版：今天各班的课（"高一" -> 每个班 8 个字「语数英物化生体史」），学生卡「备注」页（Shared/school.gd）
var cases := {}         # 校园版：今晚班主任知道的事（学生卡 id -> {kind: transfer/sick/hospital/moved, item}），Shared/school.gd
var special_day := ""    # 校园版：今天的特殊日（blackout / sports / exam，Shared/special_day.gd），Night.start 定
var sports := {}         # 校园版：运动会那天各同学报的项目和号码布（学生卡 id -> {event, bib}）
var calls: Array = []   # 校园版：今晚班主任打来的电话（{before, meme, lines, short}），Night 在 before 那位来之前响
var buffs := {}          # 这一晚生效的道具：id -> 还剩几次（假证件、赦免令）/ true（测谎、外貌检测）
var bought := {}         # 商店里买了、等下一晚生效的
var owned := {}          # 买下的收藏品（冰红茶、嘉豪签名照、三好门卫评选）：id -> 几个。一局里一直留着
var warnings := 0
var unwarn_count := 0    # 这一局买过几次「撤销一次警告」：每买一次贵 UNWARN_STEP 枚（不然每晚买一次就能无限续命）
const UNWARN_STEP := 3
var judged := 0       # 一共判了几位
var correct := 0      # 判对几位
var following := false   # 玩家关注了作者（开始页面「直接开始」和第二晚木木的锁都看它）
var mumu_done := false   # 第二晚木木那一段走完了
var tutorial_done := false   # 这一局第 1 天走了教学关（被冒充的嘉欣，第 2 天真嘉欣进门会提一句）
var deck := ""               # 抽牌：这一轮已经来过的人（"<人数>:<十六进制位图>"，VisitorGen 读写；人数对不上就当新的一轮）
var dayshift_thanked := false   # 评上三好门卫那天结束的感谢和开发者列表放过了（一局一次）
var mumu_gift_done := false   # 第六晚木木（撤一次警告 / 给 10 枚硬币）那一段走完了
var lens_used := false   # 原图透镜今晚用过了（每晚一次，Night.start 清掉）
## 老员工留下的箱子（2.0，Night._on_box）：每天能开一次。box_night 是哪一天开过的，box_item 是那天开出来的东西，
## 都进存档（开箱当时 Cloud.save_box 单独记一笔）：关掉游戏重进同一天，不能再开一次，请假条、情报接着算。
var box_night := 0
var box_item := ""
var box_hint := ""       # 今晚老员工情报的短句（监控左上角「已激活」那行）。不进存档：重进时按重新排的来访者再写一张
var visits := {}         # 来访记录：{梗: {"n": 真身来过几次, "last": "pass"/"seal"}}（Shared/story.gd，跟着存档走）
var tonight: Array = []  # 今夜快讯：今晚的规则（Shared/night_rules.gd，Night.start 抽，不进存档）
var perfect_streak := 0  # 连着几晚全对（成就用）
var cycle_judged := 0    # 这一轮（CYCLE 天）判了几位、判对几位：考评字卡用
var cycle_correct := 0
## 从「返回主菜单」开新的一局：Main 先记下要开哪种（"tutorial" / "night"），再重载场景；
## 重载后的 Main 看到它就跳过开机和开始菜单，直接开局。
var pending_start := ""
## 开发者模式（Shared/dev_panel.gd 的面板开着）：开了就算关注了作者，关注门槛直接放行。
var dev := false


func unlocked(tool: StringName) -> bool:
	return night >= int(UNLOCK_NIGHT.get(tool, 1))


## 某一类该去哪个单元。校园版没有单元：所有人都走校门，监控只有这一个机位（一直是 A）。
func unit_of(_kind: String) -> String:
	return "A"


func set_night(n: int) -> void:
	night = maxi(n, 1)
	night_changed.emit()


## 一晚来几位：第 1～7 天 5 位，第 8～14 天 6 位，15～21 天 7 位，22～28 天 8 位，之后 9 位（梗一共就这么多）。
## 校园版（作者 2026-10-23）：每天 6 位，前面随机、最后一位固定的特殊人物；第一轮以后慢慢多。
static func visitors_for(n: int) -> int:
	if n <= CYCLE:
		return 6
	return mini(9, 7 + (n - CYCLE - 1) / 7)


## 交班单上的「下一个目标」（作者 2026-10-13：每天结束看到离下一个解锁还有多远，让人想接着玩）。
## 解锁类：那一天开班时就能用（第 3 天测温枪……）；考评类：每一轮最后一天（14、28……）撑过去就考评、发奖金。
## 每一样带第二页上它自己的像素图（交班单上画成图标：没到日子是暗影，明晚就有了才亮起来）。
## 最后一样（原图透镜）解锁以后，交班单上的进度条换成天数榜的排名（Scenes/end_card.gd）。
const GOALS := [[3, "测温枪", "res://Art/tools/tool_thermometer.png"], [5, "情绪扫描仪", "res://Art/tools/tool_emotion_scanner.png"],
	[7, "电话", "res://Art/phone/phone_desk.png"], [8, "今晚快讯", "res://Art/boards/prop_paper_slip.png"],
	[10, "原图透镜", "res://Art/tools/tool_magnifier.png"]]


## 撑过第 done 天以后，所有装备都解锁了。
static func all_unlocked(done: int) -> bool:
	return done >= int(GOALS.back()[0])


## 刚撑过第 done 天：下一个目标。返回 {left: 还要撑几晚（解锁类 0 = 明晚就有）, text: 交班单上那一句,
## cells: 进度条一共几格（一格一晚）, filled: 已经走了几格}。
## 「时刻」都按「撑过第几天以后」算：第 D 天解锁 = 撑过 D-1 天以后；第 R 天考评 = 撑过 R 天以后。
static func next_goal(done: int) -> Dictionary:
	var marks := []                                   # [时刻, 是不是考评, 名字]
	for g: Array in GOALS:
		marks.append([int(g[0]) - 1, false, str(g[1]), str(g[2])])
	var r := CYCLE
	while r <= done + CYCLE:
		marks.append([r, true, "第 %d 轮考评" % (r / CYCLE), ""])
		r += CYCLE
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var prev := 0
	for m: Array in marks:
		var at: int = m[0]
		if at < done or (m[1] and at == done):       # 已经过去了（今天刚考评过的也算过去）
			prev = at
			continue
		var left := at - done
		var text := ""
		if m[1]:
			text = "撑过明晚：两周考评、发奖金" if left == 1 else "再撑 %d 晚：两周考评、发奖金" % left
		else:
			text = ("明晚解锁：%s" % m[2]) if left == 0 else ("再撑 %d 晚，解锁：%s" % [left, m[2]])
		return {"left": left, "text": text, "cells": maxi(1, at - prev), "filled": done - prev, "icon": m[3],
			"name": m[2], "review": m[1]}
	return {"left": 0, "text": "", "cells": 1, "filled": 1, "icon": ""}


## 第 n 天是不是一轮的最后一天（14、28、42……）。
static func cycle_end(n: int) -> bool:
	return n % CYCLE == 0


## 作者 UID（和《不散》同一个账号）。
const AUTHOR_MID := "1876827674"


func set_dev(on: bool) -> void:
	dev = on
	if on:
		following = true
	dev_changed.emit()


## 查玩家有没有关注作者，结果交给 done(bool)。
## 网页上走 Toy SDK 的 toy.getAuthorRelation()（bilibili/shell.html 里的 window.memeToy 桥，SDK 最多等 10 秒）。
## 只有 SDK 明明白白答了「没关注」才算没关注。查不了的（浏览器里打开没有 SDK、SDK 报错、没登录、超时）都放过、算关注了：
## 不然第二晚木木的锁永远打不开，整局卡死（玩家反馈 2026-10-13）。不在网页上（编辑器里测试）直接算关注了。
func check_follow(done: Callable) -> void:
	if following or not OS.has_feature("web"):
		following = true
		done.call(true)
		return
	JavaScriptBridge.eval("window.memeToy && window.memeToy.run('follow', function (toy) { return toy.getAuthorRelation(); });", true)
	for i in 120:
		await get_tree().create_timer(0.1).timeout
		var answer = JSON.parse_string(str(JavaScriptBridge.eval(
				"window.memeToy ? window.memeToy.get('follow') : 'null'", true)))
		if not (answer is Dictionary):
			break
		if answer.get("status") == "loading":
			continue
		var data = answer.get("data")
		var known: bool = answer.get("status") == "ok" and data is Dictionary and data.get("status") == "ok" \
				and data.get("data") is Dictionary and data.data.has("isFollowing")
		following = not known or bool(data.data.isFollowing)
		done.call(following)
		return
	following = true
	done.call(true)


## 打开作者主页。
func open_author_page() -> void:
	open_bilibili("space", AUTHOR_MID, "https://space.bilibili.com/" + AUTHOR_MID)


## 合集「像素游戏社」：作者所有游戏的主站点，也是一个 Toy（bilibili.com/toy/pixel）。开始菜单「更多游戏」打开它。
const HUB_TOY := "pixel"


func open_hub() -> void:
	open_bilibili("toy", HUB_TOY, "https://www.bilibili.com/toy/%s/index.html" % HUB_TOY)


## 跳到 B 站里的地方（type：space 主页 / video 视频 / toy 另一个 Toy）。B 站 App 里用 toy.navigate
## （必须由一次点击触发，所以只在按钮回调里直接调）；别的环境新开标签页（navigate 会把整个游戏页面换掉）。
## 不在网页上用系统浏览器打开。
func open_bilibili(type: String, id: String, url: String) -> void:
	if not OS.has_feature("web"):
		OS.shell_open(url)
		return
	JavaScriptBridge.eval("""(function () {
		var tab = function () { window.open('%s', '_blank'); };
		if (/BiliApp/i.test(navigator.userAgent) && window.toy && typeof window.toy.navigate === 'function') {
			window.toy.navigate({ type: '%s', id: '%s' }).catch(tab);
		} else {
			tab();
		}
	}());""" % [url, type, id], true)


## 重新开始（被辞退以后）：成绩、警告、夜数都清零，关注状态保留。
func reset_run() -> void:
	Cloud.clear_run()                    # 存着的那一局也作废（被辞退、或者选了重新开始）
	night = 1
	visits = {}
	unwarn_count = 0                          # 来访剧情从头来
	tonight = []                         # 上一局的今夜快讯别漏进教学关
	warnings = 0
	judged = 0
	correct = 0
	coins = 0
	buffs = {}
	buffs_changed.emit()                 # 监控左上角「已激活」那行跟着清掉（不然上一局的道具一直挂在时间下面）
	bought = {}
	owned = {}
	mumu_done = false
	tutorial_done = false
	deck = ""
	mumu_gift_done = false
	dayshift_thanked = false
	lens_used = false
	box_night = 0
	box_item = ""
	box_hint = ""
	perfect_streak = 0
	cycle_judged = 0
	cycle_correct = 0


## 商店里这一样现在卖多少：撤销警告每买过一次贵 UNWARN_STEP 枚，别的照 SHOP 写的。
func price_of(it: Dictionary) -> int:
	if it.get("id", "") == "unwarn":
		return int(it.price) + UNWARN_STEP * unwarn_count
	return int(it.price)


## 买东西：钱够就扣钱、记下，返回 true。撤销警告马上生效；收藏品记进 owned，发 owned_changed。
func buy(id: String) -> bool:
	for it: Dictionary in SHOP:
		if it.id == id and coins >= price_of(it):
			if id == "unwarn" and warnings <= 0:
				return false
			if night < int(it.get("min_night", 0)):     # 三好门卫：值满这么多天才能申请
				return false
			if sold_out(it) or ordered(id):
				return false
			coins -= price_of(it)
			if id == "unwarn":
				warnings -= 1
				unwarn_count += 1
			elif it.get("keep", false):
				if not owned.has(id):                # 第一瓶才中奖（冰红茶），后面的都是谢谢惠顾
					coins += int(it.get("gold", 0))
				owned[id] = int(owned.get(id, 0)) + 1
				owned_changed.emit()
			else:
				bought[id] = int(bought.get(id, 0)) + 1
			return true
	return false


## 收藏品买到上限了（嘉豪签名照、三好门卫评选只有一份）。
## 外貌检测仪、测谎服务管一整晚，买两份也是一样：下一晚的已经下单了就不能再买。
const ONE_PER_NIGHT := ["lookscan", "liedetector"]


func ordered(id: String) -> bool:
	return id in ONE_PER_NIGHT and int(bought.get(id, 0)) > 0


func sold_out(it: Dictionary) -> bool:
	return int(it.get("max", 0)) > 0 and int(owned.get(it.id, 0)) >= int(it.max)



## 老员工的箱子开出什么（玩家「爱玩各种游戏的肉包」给的概率；请假条很少）。都没抽中是一句吐槽（"none"）。
const BOX_ODDS := [["coins3", 0.25], ["coins5", 0.15], ["intel", 0.05], ["leave", 0.03]]


static func roll_box(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	for o: Array in BOX_ODDS:
		r -= float(o[1])
		if r < 0.0:
			return str(o[0])
	return "none"


## 新的一晚开始：昨晚买的东西生效。
func start_buffs() -> void:
	buffs = bought.duplicate()
	bought = {}
	buffs_changed.emit()


func has_buff(id: String) -> bool:
	return int(buffs.get(id, 0)) > 0


## 用掉一次（假证件、赦免令），用掉了返回 true。
func use_buff(id: String) -> bool:
	if not has_buff(id):
		return false
	buffs[id] = int(buffs[id]) - 1
	buffs_changed.emit()
	return true
