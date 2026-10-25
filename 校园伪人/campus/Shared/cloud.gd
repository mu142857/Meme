extends Node

## 自动加载「Cloud」：存档、Toy 云存档、排行榜（做法照 Bilibili Toy 使用手册附录 B、C、H、I）。
##
## 存档（作者 2026-10-12：每过完一天存一次，退出以后从那一天接着玩）：
## - 一晚结束、字卡和商店都走完、进下一天之前 → save_run()：记下一天是第几天、硬币、警告、买了等着生效的道具、收藏品……
##   一晚玩到一半退出，下次从这一晚开头重来。
## - 本地 user://run.cfg，网页上再存一份到 Toy 云存档（键 CLOUD_KEY，一个值不超过 1024 字节）。
## - 开始菜单有存档就出「继续：第 N 天」→ load_run()。被辞退、或者选了重新开始 → clear_run()（Game.reset_run 里调）。
## 云存档里还带着成就（Achievements.got / stats）。启动时读云端那份合并：成就取并集、累计数取大的；
## 一局的进度只有本地没有时才用云端的。合并完之前不往云端写（新设备上的空存档会把云端那份盖掉）。
##
## 排行榜两个：BOARD_DAYS 天数榜（最远撑过第几天，Achievements.stats.best_night）、BOARD_ACH 成就榜（拿了几个成就）。
## 拿到白班调令（最高的成就）的人，两个榜上名字都镀金：编在分数里，见 score / decode。
## 每过完一天、每拿到一个成就、启动合并完云存档，都自动上传（submit_ranks）；看榜：Scenes/leaderboard_page.gd → ask_rank。
## 不在网页上（编辑器里）这些都直接跳过，存档只存本地。

signal changed           # 存档变了（读到云端那份、合并完）：开始菜单刷新「继续游戏」

const RUN_PATH := "user://run.cfg"
## 云存档的键、本地目录（project.godot 的 custom_user_dir_name = campus_bilibili）都和寻找伪人分开（2026-10-24 iPhone 卡死排查）：
## B 站所有 Toy 都在 www.bilibilitoy.com 同一个源下，1.0 时两个游戏都叫 meme_bilibili / meme_save，存档、设置、分包互相读写。
## 1.0 的旧目录、旧键 1.3 起合并进来（Shared/save_migrate.gd、_on_cloud_loaded）；1.4 加了 id 校验：人物、成就不是本游戏的不认。
const CLOUD_KEY := "campus_save"
## 存档里记上是哪个游戏的：读到别的游戏写的（或者旧版没记的）一律当没有，不会拿前作的进度开局。
const GAME_ID := "campus"
const BOARD_DAYS := 1
const BOARD_ACH := 2
const RANK_ROWS := 100
## 一局里要存的（Game 上的变量名）
const RUN_KEYS := ["night", "coins", "warnings", "judged", "correct", "bought", "owned", "mumu_done", "mumu_gift_done",
	"perfect_streak", "cycle_judged", "cycle_correct", "visits", "unwarn_count", "dayshift_thanked", "tutorial_done", "deck",
	"box_night", "box_item"]

var run := {}                # 存着的一局；空 = 没有
var _cloud := "waiting"      # "waiting" 等云端那份；"ready" 可以写；"off" 没有 SDK、没登录或不在网页上
var _cloud_dirty := false    # 等待期间存过档：合并完再上传
var _toy_waiting := {}
var _discarded := false      # 这次启动里丢过存档（重新开始、被辞退）       # 调用名 -> 回调


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if Achievements.persist and cfg.load(RUN_PATH) == OK:
		var data = JSON.parse_string(str(cfg.get_value("run", "data", "{}")))
		run = data if _ours(data) else {}
	Achievements.unlocked.connect(func(_id: String) -> void:
		_cloud_save()
		submit_ranks())
	Achievements.pass_changed.connect(_cloud_save)
	_cloud_load()


func _process(_d: float) -> void:
	_poll_toy()


# ---------------------------------------------------------------------------
# Toy SDK 桥（bilibili/shell.html 的 window.memeToy）
# ---------------------------------------------------------------------------

## 发起一次 Toy SDK 调用。body 是一段 JS 函数体，拿到 `toy`，返回 Promise。
## done 之后某一帧收到 {status: "ok", data} 或 {status: "error", error}。不在网页上时立即返回 error。
func toy_call(key: String, body: String, done: Callable) -> void:
	if not OS.has_feature("web"):
		done.call({"status": "error", "error": "not_web"})
		return
	_toy_waiting[key] = done
	JavaScriptBridge.eval("window.memeToy && window.memeToy.run('%s', function (toy) { %s });" % [key, body], true)


func _poll_toy() -> void:
	for key: String in _toy_waiting.keys():
		var answer = JSON.parse_string(str(JavaScriptBridge.eval(
				"window.memeToy ? window.memeToy.get('%s') : 'null'" % key, true)))
		if not (answer is Dictionary):
			answer = {"status": "error", "error": "no_bridge"}
		if answer.get("status") == "loading":
			continue
		var done: Callable = _toy_waiting[key]
		_toy_waiting.erase(key)
		if done.is_valid():
			done.call(answer)


# ---------------------------------------------------------------------------
# 一局的存档
# ---------------------------------------------------------------------------

## 是本游戏存的一局（记着 game = campus，夜数是个正常的数）。
## 来访记录里的人都得在本游戏的名单里（寻找伪人的梗角色 id 混进来就不认这一局）。
func _ours(data) -> bool:
	if not (data is Dictionary and str(data.get("game", "")) == GAME_ID and int(data.get("night", 0)) >= 1):
		return false
	return SaveMigrate.run_ids_ok(data)


func has_run() -> bool:
	return int(run.get("night", 0)) > 1


func run_night() -> int:
	return int(run.get("night", 1))


## 过完一天、进下一天之前调：把 Game 上这一局的状态存下来。
## next_night > 0：一晚刚结束、字卡还没点完时就先存一份，记成下一天开头（警告、硬币、考评奖金都已经算进去了），
## 玩家在交班单上关掉游戏也躲不掉这一晚的警告。
func save_run(next_night := 0) -> void:
	run = {}
	for k: String in RUN_KEYS:
		var val = Game.get(k)
		run[k] = val.duplicate() if val is Dictionary else val
	if next_night > 0:
		run["night"] = next_night
	run["game"] = GAME_ID
	if Game.dev and DevPanel._coins_before >= 0:      # 开发者模式里的 9999 枚硬币别存进去
		run["coins"] = DevPanel._coins_before
	_write_local()
	_cloud_save()


## 夜里开了老员工的箱子（Night._on_box）：只把这件事并进存着的这一局（记成今天开过、硬币加上），别的还是今天开头的样子。
## 不能整份重存：夜里判到一半的硬币、警告存进去，重进时这一晚从头再来，会算两遍。
## 存着的不是今天开头（第 1 天还没存过档）就不存：那样关掉游戏本来就是从头开始。
func save_box(coins_gained: int) -> void:
	if run.is_empty() or int(run.get("night", 0)) != Game.night:
		return
	run["box_night"] = Game.box_night
	run["box_item"] = Game.box_item
	run["coins"] = int(run.get("coins", 0)) + coins_gained
	_write_local()
	_cloud_save()


## 开始菜单「继续」：把存着的一局放回 Game。
func load_run() -> void:
	for k: String in RUN_KEYS:
		if not run.has(k):
			continue
		var val = run[k]
		if k == "visits" and val is Dictionary:      # 来访记录：{梗: {n, last}}（Shared/story.gd）
			var vs := {}
			for key in val:
				if val[key] is Dictionary:
					vs[str(key)] = {"n": int(val[key].get("n", 0)), "last": str(val[key].get("last", ""))}
			Game.visits = vs
		elif val is Dictionary:                      # JSON 读回来数字都是小数：道具、收藏品的个数换回整数
			var d := {}
			for key in val:
				d[str(key)] = int(val[key])
			Game.set(k, d)
		elif val is bool:
			Game.set(k, val)
		elif val is String:                          # 抽牌的 deck 是字符串，别被下面 int() 转坏
			Game.set(k, val)
		else:
			Game.set(k, int(val))
	if not run.has("visits"):                        # 旧版本的存档没有的键：用默认值，别留着内存里上一局的
		Game.visits = {}
	if not run.has("deck"):
		Game.deck = ""
	if not run.has("unwarn_count"):
		Game.unwarn_count = 0
	if not run.has("box_night"):                     # 2.0 以前的存档没有老员工的箱子
		Game.box_night = 0
		Game.box_item = ""
	if not run.has("dayshift_thanked"):              # 2.1 以前买过白班调令的，别再补放一遍感谢
		Game.dayshift_thanked = Game.owned.has("dayshift")
	Game.buffs = {}
	Game.buffs_changed.emit()                        # 监控左上角「已激活」那行跟着清掉
	Game.lens_used = false
	Game.night_changed.emit()
	Game.owned_changed.emit()


func clear_run() -> void:
	run = {}
	_discarded = true            # 云端那份还没读回来时丢掉的存档，读回来以后别又复活
	_write_local()
	_cloud_save()


func _write_local() -> void:
	if not Achievements.persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("run", "data", JSON.stringify(run))
	cfg.save(RUN_PATH)


# ---------------------------------------------------------------------------
# 云存档（合并完之前不写）
# ---------------------------------------------------------------------------

## 云存档分两个键（Toy 一个值最多 1024 字节；一局 + 全部成就 + 来访记录放一起，后期会超，超了就悄悄存不上）：
##   CLOUD_KEY 一局的进度；ACH_KEY 成就和累计数。旧版本只有 CLOUD_KEY（里面也带着 ach、st），读的时候两边都认。
const ACH_KEY := "campus_ach"
## 1.0 用的键（1.1 改名时没迁移，1.0 玩家的云端进度读不回来，1.3 补上）：新键里没记过 legacy 就把旧键并进来一次，之后只写新键。
const OLD_CLOUD_KEY := "meme_save"
const OLD_ACH_KEY := "meme_ach"


func _cloud_data() -> Dictionary:
	return {"run": run, "legacy": true}       # legacy：1.0 的旧键已经并进来过


func _cloud_ach() -> Dictionary:
	var d := {"ach": Achievements.got.keys(), "st": Achievements.stats}
	if not Achievements.special_pass.is_empty() and not Achievements.special_pass.get("dev", false):
		d["pass"] = Achievements.special_pass          # 角色特批（约 120 字节）：跨局的，跟成就放一起
	return d


func _cloud_save() -> void:
	if not OS.has_feature("web") or _cloud == "off" or not Achievements.persist:
		return
	if _cloud == "waiting":
		_cloud_dirty = true
		return
	var data := _cloud_data()
	var a := JSON.stringify(data)
	if a.to_utf8_buffer().size() > 1000:            # Toy 一个值最多 1024 字节，超了整个写不进去：来访记录（只影响进门那句话）先不上云端
		var r: Dictionary = run.duplicate()
		r.erase("visits")
		data["run"] = r
		a = JSON.stringify(data)
		print("Cloud: 一局太长，云端这份去掉来访记录（%d 字节）" % a.to_utf8_buffer().size())
	var b := JSON.stringify(_cloud_ach())
	for s: String in [a, b]:
		if s.to_utf8_buffer().size() > 1000:
			print("Cloud: 云存档的一个值快超 1024 字节了（%d）" % s.to_utf8_buffer().size())
	toy_call("cloud_save", "return toy.setCloudStorage({ %s: %s, %s: %s });"
			% [CLOUD_KEY, JSON.stringify(a), ACH_KEY, JSON.stringify(b)],   # 再 stringify 一次：变成 JS 字符串字面量
			func(answer: Dictionary) -> void:
				if answer.get("status") != "ok":
					print("Cloud: 云存档没存上：", answer.get("error", ""), "，10 秒后再存")
					get_tree().create_timer(10.0, true).timeout.connect(_cloud_save, CONNECT_ONE_SHOT))


func _cloud_load() -> void:
	if not OS.has_feature("web"):
		_cloud = "off"
		return
	toy_call("cloud_load", "return toy.getCloudStorage(['%s', '%s', '%s', '%s']);" % [CLOUD_KEY, ACH_KEY, OLD_CLOUD_KEY, OLD_ACH_KEY],
			_on_cloud_loaded)


## 合并：成就取并集、累计数取大的；一局的进度只有本地没有时才用云端的。
func _on_cloud_loaded(answer: Dictionary) -> void:
	if answer.get("status") != "ok":
		_cloud = "off"              # 没有 SDK、没登录或出错：永远不要覆盖云端
		return
	var stored = answer.get("data")
	if stored is Dictionary and not stored.has(CLOUD_KEY) and stored.get("data") is Dictionary:
		stored = stored.data        # 有的 SDK 版本外面再包一层 {status, data}
	var copy = null
	if stored is Dictionary and stored.has(CLOUD_KEY):
		copy = JSON.parse_string(str(stored[CLOUD_KEY]))
	var ach = null
	if stored is Dictionary and stored.has(ACH_KEY):
		ach = JSON.parse_string(str(stored[ACH_KEY]))
	var legacy_done: bool = copy is Dictionary and bool(copy.get("legacy", false))
	if not legacy_done and stored is Dictionary:    # 1.0 的旧键（手机上云存档按 Toy 分开，旧键里是校园伪人 1.0 自己的）
		var old_copy = JSON.parse_string(str(stored.get(OLD_CLOUD_KEY, "null")))
		var old_ach = JSON.parse_string(str(stored.get(OLD_ACH_KEY, "null")))
		if old_ach is Dictionary:                    # Achievements.merge 只认本游戏成就表里的 id
			Achievements.merge(old_ach.get("ach", []), old_ach.get("st", {}), old_ach.get("pass"))
		if old_copy is Dictionary:
			var r0 = old_copy.get("run")
			var r1 = copy.get("run") if copy is Dictionary else null
			if r0 is Dictionary and r0.has("tutorial_done") and SaveMigrate.run_ids_ok(r0) and int(r0.get("night", 0)) > maxi(int(run.get("night", 0)),
					int(r1.get("night", 0)) if r1 is Dictionary else 0) and not _discarded:
				r0["game"] = GAME_ID
				run = r0
				_write_local()
			if old_copy.has("ach") or old_copy.has("st"):
				Achievements.merge(old_copy.get("ach", []), old_copy.get("st", {}), old_copy.get("pass"))
		_cloud_dirty = true                          # 并完马上写一次新键（带上 legacy），以后不再看旧键
	var changed_any := false
	for src in [copy, ach]:                          # 旧版本的成就在 CLOUD_KEY 里，新版本在 ACH_KEY 里：都并进来
		if src is Dictionary and (src.has("ach") or src.has("st")):
			changed_any = Achievements.merge(src.get("ach", []), src.get("st", {}), src.get("pass")) or changed_any
	if copy is Dictionary:                           # 本地、云端两局取进度最远的那局接着玩（整局拿过来，不混字段；被辞退清掉的是空的，不算）
		var r = copy.get("run")
		if not _discarded and _ours(r) and int(r.get("night", 0)) > maxi(1, int(run.get("night", 0))):
			run = r
			_write_local()
			changed_any = true
	_cloud = "ready"
	if changed_any or _cloud_dirty:
		_cloud_dirty = false
		_cloud_save()
	lift_from_rank(func() -> void:                   # 先拿榜上自己的成绩把最远天数补上，再传（不会拿本地的小数去碰榜）
		submit_ranks()
		changed.emit())
	changed.emit()


## 天数榜上自己的成绩比本地记的最远天数大（本地丢了：1.1 换目录、App 清缓存）：用榜上的补回来。done() 回来以后调。
func lift_from_rank(done: Callable) -> void:
	if not OS.has_feature("web"):
		done.call()
		return
	toy_call("rank_mine", "return toy.getMyRank({ board: %d, period: 'all' });" % BOARD_DAYS, func(answer: Dictionary) -> void:
		var v := _my_score(answer.get("data"))
		var best := int(decode(v)[0]) if v > 0 else 0
		if best > int(Achievements.stats.best_night):
			print("Cloud: 榜上最远第 %d 天，本地只有 %d，补回来" % [best, int(Achievements.stats.best_night)])
			Achievements.merge([], {"best_night": best})
		done.call())


## getMyRank 回来的那一份里自己的分数（有的版本外面再包一层 data）；没有是 0。
static func _my_score(mine) -> int:
	if mine is Dictionary and mine.get("data") is Dictionary:
		mine = mine.data
	return int(mine.get("score", 0)) if mine is Dictionary else 0


# ---------------------------------------------------------------------------
# 玩家昵称（特批函上用）
# ---------------------------------------------------------------------------

## 问 Toy 要玩家自己的昵称，done 收到昵称（拿不到是 ""）。手册里还没有专门拿玩家资料的调用：
## 先试 SDK 上有没有 getUserInfo 这类函数，没有就拿天数榜上自己那一行（getMyRank，买得起特批的人早就上榜了）。
## 回来的东西有哪些字段打在浏览器控制台里，作者以后好确认。
func ask_nickname(done: Callable) -> void:
	toy_call("nickname", """var fns = ['getUserInfo', 'getUserProfile', 'getSelfProfile', 'getMyProfile'];
		for (var i = 0; i < fns.length; i++) {
			if (typeof toy[fns[i]] === 'function') { return toy[fns[i]](); }
		}
		return toy.getMyRank({ board: %d, period: 'all' });""" % BOARD_DAYS,
		func(answer: Dictionary) -> void:
			var nick := ""
			var d = answer.get("data")
			for i in 3:                                  # 有的版本外面包一两层 {status, data} / {user}
				if not (d is Dictionary):
					break
				print("Cloud: 昵称那次调用回来的字段：", d.keys())
				for k in ["nickname", "nickName", "uname", "name"]:
					if str(d.get(k, "")) != "":
						nick = str(d[k])
				if nick != "":
					break
				d = d.get("data", d.get("user", d.get("userInfo")))
			done.call(nick))


# ---------------------------------------------------------------------------
# 排行榜
# ---------------------------------------------------------------------------

## 榜上的分数只有一个整数，所以把「名字镀金」（拿到白班调令那个成就）编进去：
##   分数 = GOLD_BASE + 成绩 × 10 + (1 镀金 / 0 没有)
## 排名还是按成绩，成绩一样时镀金的在前。比 GOLD_BASE 小的是 1.0 以前的旧分数（就是成绩本身、不镀金），
## 服务器会把它们排到后面，排行榜页拿到以后按 decode 出来的成绩自己重排一遍（Toy 手册「旧成绩兼容」）。
const GOLD_BASE := 1000000
const GOLD_ID := "dayshift"


## 自己在这个榜上的成绩：天数榜是最远撑过第几天，成就榜是拿了几个成就。
func value(board: int) -> int:
	return int(Achievements.stats.best_night) if board == BOARD_DAYS else Achievements.count()


## 传给服务器的分数（编进了镀金）；还没有成绩是 0，不上传。
func score(board: int) -> int:
	var v := value(board)
	if v <= 0:
		return 0
	return GOLD_BASE + v * 10 + (1 if Achievements.has(GOLD_ID) else 0)


## 榜上的一个分数 → [成绩, 镀金没有]。
static func decode(s: int) -> Array:
	if s < GOLD_BASE:
		return [s, false]
	return [(s - GOLD_BASE) / 10, (s - GOLD_BASE) % 10 == 1]


func submit_ranks() -> void:
	if not OS.has_feature("web") or not Achievements.persist:
		return
	for board in [BOARD_DAYS, BOARD_ACH]:
		if score(board) > 0:                         # 比榜上自己的分低就不传（本地丢过数据时别把榜上的好成绩盖掉）
			toy_call("rank_submit_%d" % board, """var n = %d;
				return toy.getMyRank({ board: %d, period: 'all' }).catch(function () { return null; }).then(function (m) {
					var d = m && m.data && typeof m.data === 'object' ? m.data : m;
					var s = d && d.score ? Number(d.score) : 0;
					return n > s ? toy.submitScore({ board: %d, score: n }) : 'skip';
				});""" % [score(board), board, board], func(_answer: Dictionary) -> void: pass)


## 拉一个榜：先上传自己的，再拉榜单和自己的名次。done 收到 {status, data: {submit, list, mine}}。
func ask_rank(board: int, done: Callable) -> void:
	var n := score(board)
	toy_call("rank_%d" % board, """var n = %d;
		return toy.getMyRank({ board: %d, period: 'all' }).catch(function () { return null; }).then(function (m0) {
			var d0 = m0 && m0.data && typeof m0.data === 'object' ? m0.data : m0;
			var s0 = d0 && d0.score ? Number(d0.score) : 0;
			var sent = n > s0      // 比榜上自己的分低就不传（本地丢过数据时别盖掉榜上的好成绩）
				? toy.submitScore({ board: %d, score: n }).then(function () { return 'ok'; },
					function (e) { return String((e && (e.message || e.type)) || e); })
				: Promise.resolve(s0 > 0 ? 'ok' : 'none');
			return sent.then(function (submit) {
				return Promise.all([
					toy.getRankList({ board: %d, period: 'all', limit: %d }),
					toy.getMyRank({ board: %d, period: 'all' }).catch(function () { return null; }),
				]).then(function (r) { return { submit: submit, list: r[0], mine: r[1] }; });
			});
		});""" % [n, board, board, board, RANK_ROWS, board], done)
