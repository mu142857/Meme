class_name SaveMigrate
extends RefCounted

## 把 1.0 存在旧目录 meme_bilibili 里的校园伪人存档并进新目录 campus_bilibili（1.3，2026-10-24）。
## 1.1 把 project.godot 的 custom_user_dir_name 从 meme_bilibili 改成 campus_bilibili（和寻找伪人分开），却没迁移：
## 1.0 的玩家一更新，本地进度、成就、最高记录全读不到了。手机 B 站 App 里每个 Toy 的存储隔开，旧目录里只有校园伪人自己的；
## 电脑浏览器（所有 Toy 同一个源）里旧目录可能是寻找伪人写的，所以每个文件先认一认是不是校园伪人的（1.4 加了 id 校验）：
##   run.cfg          校园伪人 1.0 的一局一定有 tutorial_done 这个键（Cloud.RUN_KEYS），寻找伪人没有；来访记录里的人都得在本游戏名单里。
##   achievements.cfg 有校园版才有的成就、或者有特批（[pass]），并且没有寻找伪人才有的成就；或者同一个目录的 run.cfg 已经认出来了。
##                    成就只认本游戏成就表里的 id：Achievements 读档、合并时都滤一遍，个数封顶（Achievements.count）。
##   settings.cfg     目录认出来是校园伪人的、新目录里又还没有，才拷。
## 合并：成就取并集、累计数取大的、特批新目录没有才用旧的；一局取夜数大的那份。
## 只做一次（新目录里记 migrate.cfg）。旧目录的文件不删：寻找伪人可能还要用。
## 网页上 user:// 全在内存里（启动时 /userfs 整个读进来了），这里读写都是同步的，不会卡住。Settings._ready 第一行调（在读设置、成就之前）。

const OLD_DIR := "meme_bilibili"
const MARK := "user://migrate.cfg"
const CAMPUS_ONLY := ["blackout", "call_fake", "exam", "icetea", "icetea_blank", "jiahao_photo", "jiulingba", "mumu_pass", "pair",
	"shuang", "sick", "sports", "transfer", "twins_fake", "twins_real", "zhangwei"]
const OLD_ONLY := ["melon", "melon_raw", "nailong_photo", "story_kangaroo", "story_niulai", "story_shisan"]

static var _ids := {}


static func run() -> void:
	if FileAccess.file_exists(MARK):
		return
	var old := OS.get_user_data_dir().get_base_dir().path_join(OLD_DIR)
	var log := []
	if old != OS.get_user_data_dir() and DirAccess.dir_exists_absolute(old):
		var run_ok := _merge_run(old.path_join("run.cfg"), log)
		var ach_ok := _merge_ach(old.path_join("achievements.cfg"), run_ok, log)
		if (run_ok or ach_ok) and not FileAccess.file_exists("user://settings.cfg") and FileAccess.file_exists(old.path_join("settings.cfg")):
			DirAccess.copy_absolute(old.path_join("settings.cfg"), ProjectSettings.globalize_path("user://settings.cfg"))
			log.append("settings")
	var mark := ConfigFile.new()
	mark.set_value("migrate", "from", OLD_DIR)
	mark.set_value("migrate", "took", log)
	mark.save(MARK)
	print("SaveMigrate: 从 %s 并进来：%s" % [OLD_DIR, log])


## 本游戏名单里所有人的 id（roster 的 meme、学生卡的 id）。一局的来访记录里有别的 id（寻找伪人的梗角色），这一局就不是校园伪人的。
static func known_ids() -> Dictionary:
	if _ids.is_empty():
		for path_key: Array in [["res://Data/roster.json", "meme"], ["res://Data/memes.json", "id"]]:
			var d = JSON.parse_string(FileAccess.get_file_as_string(path_key[0]))
			if d is Array:
				for e in d:
					if e is Dictionary and e.has(path_key[1]):
						_ids[str(e[path_key[1]])] = true
		_ids["mumu_event"] = true
	return _ids


## 一局里的人物 id 都在本游戏名单里（来访记录）。
static func run_ids_ok(r) -> bool:
	if not (r is Dictionary):
		return false
	var v = r.get("visits", {})
	if not (v is Dictionary):
		return false
	var known := known_ids()
	return v.keys().all(func(k) -> bool: return known.has(str(k)))


## 旧的一局：是校园伪人的、夜数比新目录里的大，就换成它（记上 game = campus）。返回认没认出来。
static func _merge_run(path: String, log: Array) -> bool:
	var old_run := _read_run(path)
	if not (old_run.has("tutorial_done") or str(old_run.get("game", "")) == "campus") or not run_ids_ok(old_run):
		return false
	var mine := _read_run("user://run.cfg")
	if int(old_run.get("night", 0)) > int(mine.get("night", 0)):
		old_run["game"] = "campus"
		var cfg := ConfigFile.new()
		cfg.set_value("run", "data", JSON.stringify(old_run))
		cfg.save("user://run.cfg")
		log.append("run 第 %d 天" % int(old_run.night))
	return true


static func _read_run(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	var d = JSON.parse_string(str(cfg.get_value("run", "data", "{}")))
	return d if d is Dictionary else {}


## 旧的成就：认出来是校园伪人的，和新目录里的合并（并集、取大、特批补上）。
static func _merge_ach(path: String, run_ok: bool, log: Array) -> bool:
	var old := ConfigFile.new()
	if old.load(path) != OK:
		return false
	var ids: Array = old.get_value("got", "ids", [])
	var campus := run_ok or old.has_section("pass") or ids.any(func(i) -> bool: return str(i) in CAMPUS_ONLY)
	if not campus or ids.any(func(i) -> bool: return str(i) in OLD_ONLY):
		return false
	var mine := ConfigFile.new()
	mine.load("user://achievements.cfg")
	var got: Array = mine.get_value("got", "ids", [])
	for i in ids:
		if not str(i) in got:                        # 不认识的 id 这里先留着，Achievements 读档时只认成就表里的（Achievements._ready）
			got.append(str(i))
	mine.set_value("got", "ids", got)
	if old.has_section("stats"):
		for k: String in old.get_section_keys("stats"):
			mine.set_value("stats", k, maxi(int(mine.get_value("stats", k, 0)), int(old.get_value("stats", k, 0))))
	if old.has_section("pass") and not mine.has_section("pass"):
		mine.set_value("pass", "data", old.get_value("pass", "data", {}))
	mine.save("user://achievements.cfg")
	log.append("成就 %d 个、最远第 %d 天" % [got.size(), int(mine.get_value("stats", "best_night", 0))])
	return true
