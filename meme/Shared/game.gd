extends Node

## 自动加载「Game」：现在是第几晚，哪些装备解锁了。以后的来访者、计分、存档也放这里。
## 解锁表照 设计/游戏设计草案.md 第 9 节：周一对讲机加全部免费工具，周二安检托盘，周三测温枪，
## 周四情绪扫描仪，周五电话，周六胶片机位和原图透镜（放大镜）。
## 没解锁的装备在第二页的暗处躺着（不受灯光照，见 page_instruments.gd）。

signal night_changed

## 档案馆按类型分五个单元（设计草案 5.7）。来访者走进自己类型的单元，监控切到那个单元的机位。
const UNITS := {"人类": "A", "画中人": "B", "动物": "C", "画中兽": "D", "实体": "E"}

const UNLOCK_NIGHT := {
	&"intercom": 1, &"archive": 1, &"drawer": 1, &"camera": 1, &"coin_jar": 1, &"boards": 1,
	&"tray": 2, &"thermometer": 3, &"scanner": 4, &"phone": 5, &"film": 6, &"lens": 6,
}

## 一晚只要有判错（放走假货或者封错真梗），馆长就记一次警告；攒满 MAX_WARNINGS 次被辞退，游戏结束。
## 改成 1 就是错一次直接结束。
const MAX_WARNINGS := 3

var night := 1
var warnings := 0
var judged := 0       # 一共判了几位
var correct := 0      # 判对几位
var following := false   # 玩家关注了作者（开始页面「直接开始」和第二晚木木的罩子都看它）
var mumu_done := false   # 第二晚木木那一段走完了
## 从「返回主菜单」开新的一局：Main 先记下要开哪种（"tutorial" / "night"），再重载场景；
## 重载后的 Main 看到它就跳过开机和开始菜单，直接开局。
var pending_start := ""


func unlocked(tool: StringName) -> bool:
	return night >= int(UNLOCK_NIGHT.get(tool, 1))


func unit_of(kind: String) -> String:
	return str(UNITS.get(kind, "A"))


func set_night(n: int) -> void:
	night = clampi(n, 1, 7)
	night_changed.emit()


## 查玩家有没有关注作者，结果交给 done(bool)。
## 网页上走 Toy SDK 的 toy.getAuthorRelation()（见 Bilibili Toy 使用手册第三节；SDK 由网页外壳加载，外壳还没做）。
## 不在网页上（编辑器里测试）直接算关注了。
func check_follow(done: Callable) -> void:
	if following or not OS.has_feature("web"):
		following = true
		done.call(true)
		return
	JavaScriptBridge.eval("""window.memeFollow = 'loading';
		try { window.toy.getAuthorRelation().then(function (r) {
			window.memeFollow = (r && r.data && r.data.isFollowing) ? 'yes' : 'no';
		}).catch(function () { window.memeFollow = 'no'; }); } catch (e) { window.memeFollow = 'no'; }""", true)
	for i in 50:
		await get_tree().create_timer(0.1).timeout
		var s := str(JavaScriptBridge.eval("window.memeFollow", true))
		if s != "loading":
			following = s == "yes"
			done.call(following)
			return
	done.call(false)


## 打开作者主页（网页上）。TODO：接 Toy SDK 的 navigate，填上作者 UID。
func open_author_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('https://space.bilibili.com/', '_blank')", true)


## 重新开始（被辞退以后）：成绩、警告、夜数都清零，关注状态保留。
func reset_run() -> void:
	night = 1
	warnings = 0
	judged = 0
	correct = 0
	mumu_done = false
