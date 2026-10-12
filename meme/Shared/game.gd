extends Node

## 自动加载「Game」：现在是第几晚，哪些装备解锁了。以后的来访者、计分、存档也放这里。
## 解锁表照 设计/游戏设计草案.md 第 9 节：周一对讲机加全部免费工具，周二安检托盘，周三测温枪，
## 周四情绪扫描仪，周五电话，周六胶片机位和原图透镜（放大镜）。
## 没解锁的装备在第二页的暗处躺着（不受灯光照，见 page_instruments.gd）。

signal night_changed
signal dev_changed
signal owned_changed     # 买了收藏品（第二页墙上的奶龙写真看它）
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

## 一晚只要有判错（放走假货或者封错真梗），馆长就记一次警告；攒满 MAX_WARNINGS 次被辞退，游戏结束。
## 改成 1 就是错一次直接结束。
const MAX_WARNINGS := 7

## 商店（一晚结束后去）。买的东西管下一晚（撤销警告当场生效）。价格单位：硬币（判对一位得一枚）。
const SHOP := [
	{"id": "fake_id", "name": "假证件", "price": 3, "desc": "下一晚放走的第一个假货，馆长发现不了。"},
	{"id": "pardon", "name": "赦免令", "price": 3, "desc": "下一晚封错的第一个真梗，可以放回来。"},
	{"id": "lookscan", "name": "外貌检测仪", "price": 4, "desc": "下一晚每一位识别完，读数窗会再报一次外貌正不正常。前几天最好用。"},
	{"id": "liedetector", "name": "测谎服务", "price": 6, "desc": "下一晚问话时，字幕后面直接标【说谎】或【真话】。越往后越值。"},
	{"id": "unwarn", "name": "撤销一次警告", "price": 8, "desc": "馆长的警告减一。马上生效。"},
	# 商店第二页：收藏品（keep），买了一直留在手里（记在 owned），不管下一晚。max：最多买几个（0 = 不限）。
	# 瓜：一局里买的第一个，瓜粒子真是金子做的，马上返 gold 枚硬币（15 买、拿回 20）；
	# 以后再买都是生瓜蛋子，一枚不返（不然能无限刷钱）。
	{"id": "melon", "name": "保熟的瓜", "price": 15, "keep": true, "max": 0, "gold": 20, "desc": "瓜皮和瓜粒子是金子做的。"},
	{"id": "nailong_photo", "name": "奶龙写真", "price": 23, "keep": true, "max": 1, "desc": "限定版。照片有点糊。挂在仪器页墙上，点开看。"},
	{"id": "dayshift", "name": "白班调令", "price": 200, "keep": true, "max": 1, "desc": "馆长签了字，生效日期那栏空着。买下来，两个排行榜上你的名字镀金。"},
]

var night := 1
var coins := 0
var buffs := {}          # 这一晚生效的道具：id -> 还剩几次（假证件、赦免令）/ true（测谎、外貌检测）
var bought := {}         # 商店里买了、等下一晚生效的
var owned := {}          # 买下的收藏品（瓜、奶龙写真、白班调令）：id -> 几个。一局里一直留着
var warnings := 0
var judged := 0       # 一共判了几位
var correct := 0      # 判对几位
var following := false   # 玩家关注了作者（开始页面「直接开始」和第二晚木木的锁都看它）
var mumu_done := false   # 第二晚木木那一段走完了
var mumu_gift_done := false   # 第六晚木木（撤一次警告 / 给 10 枚硬币）那一段走完了
var lens_used := false   # 原图透镜今晚用过了（每晚一次，Night.start 清掉）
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


## 某一类该去哪个单元。今夜快讯里改了道的，按快讯来（Shared/night_rules.gd）。
func unit_of(kind: String) -> String:
	return NightRules.unit_for(kind, str(UNITS.get(kind, "A")))


func set_night(n: int) -> void:
	night = maxi(n, 1)
	night_changed.emit()


## 一晚来几位：第 1～7 天 5 位，第 8～14 天 6 位，15～21 天 7 位，22～28 天 8 位，之后 9 位（梗一共就这么多）。
static func visitors_for(n: int) -> int:
	if n <= 7:
		return 5
	if n <= CYCLE:
		return 6
	return mini(9, 7 + (n - CYCLE - 1) / 7)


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
## 没登录、SDK 没响应都按没关注。不在网页上（编辑器里测试）直接算关注了。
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
		following = answer.get("status") == "ok" and data is Dictionary and data.get("status") == "ok" \
				and data.get("data") is Dictionary and bool(data.data.get("isFollowing", false))
		done.call(following)
		return
	done.call(false)


## 打开作者主页。B 站 App 里用 toy.navigate（必须由一次点击触发，所以只在按钮回调里直接调）；
## 别的环境新开标签页（navigate 会把整个游戏页面换掉）。不在网页上用系统浏览器打开。
func open_author_page() -> void:
	var url := "https://space.bilibili.com/" + AUTHOR_MID
	if not OS.has_feature("web"):
		OS.shell_open(url)
		return
	JavaScriptBridge.eval("""(function () {
		var tab = function () { window.open('%s', '_blank'); };
		if (/BiliApp/i.test(navigator.userAgent) && window.toy && typeof window.toy.navigate === 'function') {
			window.toy.navigate({ type: 'space', id: '%s' }).catch(tab);
		} else {
			tab();
		}
	}());""" % [url, AUTHOR_MID], true)


## 重新开始（被辞退以后）：成绩、警告、夜数都清零，关注状态保留。
func reset_run() -> void:
	Cloud.clear_run()                    # 存着的那一局也作废（被辞退、或者选了重新开始）
	night = 1
	warnings = 0
	judged = 0
	correct = 0
	coins = 0
	buffs = {}
	bought = {}
	owned = {}
	mumu_done = false
	mumu_gift_done = false
	lens_used = false
	perfect_streak = 0
	cycle_judged = 0
	cycle_correct = 0


## 买东西：钱够就扣钱、记下，返回 true。撤销警告马上生效；收藏品记进 owned，发 owned_changed。
func buy(id: String) -> bool:
	for it: Dictionary in SHOP:
		if it.id == id and coins >= int(it.price):
			if id == "unwarn" and warnings <= 0:
				return false
			if sold_out(it):
				return false
			coins -= int(it.price)
			if id == "unwarn":
				warnings -= 1
			elif it.get("keep", false):
				if not owned.has(id):                # 第一个才返金子（瓜），后面的是生瓜蛋子
					coins += int(it.get("gold", 0))
				owned[id] = int(owned.get(id, 0)) + 1
				owned_changed.emit()
			else:
				bought[id] = int(bought.get(id, 0)) + 1
			return true
	return false


## 收藏品买到上限了（奶龙写真、白班调令只有一份）。
func sold_out(it: Dictionary) -> bool:
	return int(it.get("max", 0)) > 0 and int(owned.get(it.id, 0)) >= int(it.max)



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
