extends Node

## 自动加载「Achievements」：成就（作者 2026-10-12：来一点成就，配合无尽夜班反复玩）。
## - LIST：每个成就的 id、名字、怎么拿。图标统一一朵小红花（Art/achieve/flower.png，校园伪人/美术/_工具/小红花图标.py；热梗伪人用的是金奖章）。
## - 拿到了 → unlock(id)：记进 user://achievements.cfg（跨局保留，被辞退也不清），屏幕顶上滑下来一条「成就解锁」。
## - stats：跨局的累计数（一共封存了几个假货、在小铺买了几样、最远到第几天、被辞退几次），也存在同一个文件里。
## - 什么时候拿，由各处调 note_*：Night（一晚结束、判一位）、商店（下单）、各个仪器页（测温、扫描、电话、透镜）。
## 查看：开始菜单「成就」→ Scenes/achievement_page.gd。以后接 Toy 云存档时把这个文件的内容一起存（见 Toy 手册第四节）。

signal unlocked(id: String)
signal pass_changed      # 角色特批变了（买下、拿到昵称）：Cloud 跟着存云端

const PATH := "user://achievements.cfg"
const LIST := [
	{"id": "tutorial", "name": "入职培训", "desc": "跟着老员工学完教学。"},
	{"id": "first_night", "name": "第一晚", "desc": "熬过第一个正式值班的晚上。"},
	{"id": "mumu", "name": "AI 时代的开发者", "desc": "第 5 天，木木被 AI 姐姐们送来上学，还帮你撤了一次警告。"},
	{"id": "perfect", "name": "火眼金睛", "desc": "一晚全部判对。"},
	{"id": "perfect3", "name": "一个都跑不了", "desc": "连续三晚全部判对。"},
	{"id": "week", "name": "一周", "desc": "撑到第 7 天结束。"},
	{"id": "cycle1", "name": "两周考核", "desc": "撑过第一轮（14 天）。"},
	{"id": "cycle2", "name": "值班老手", "desc": "撑过第二轮（28 天）。"},
	{"id": "cycle4", "name": "门卫之神", "desc": "撑过第四轮（56 天）。"},
	{"id": "seal10", "name": "拦下十个", "desc": "一共拦下 10 个假货。"},
	{"id": "seal100", "name": "一百个伪人", "desc": "一共拦下 100 个假货。"},
	{"id": "thermo", "name": "量一量", "desc": "用测温枪测过的假货，被你拦下了。"},
	{"id": "scanner", "name": "读心", "desc": "用情绪扫描仪扫过的假货，被你拦下了。"},
	{"id": "phone_home", "name": "本尊在家", "desc": "打电话发现本尊就在亲友身边。"},
	{"id": "lens", "name": "原形毕露", "desc": "用原图透镜照出一个假货的真身。"},
	{"id": "buy1", "name": "第一单", "desc": "在校门口小卖部下第一单。"},
	{"id": "buy10", "name": "剁手", "desc": "在校门口小卖部一共买 10 样。"},
	{"id": "melon", "name": "保熟吗", "desc": "买个瓜，发现瓜粒子真是金子做的。"},
	{"id": "melon_raw", "name": "生瓜蛋子", "desc": "又买了一个瓜，这回是生的。"},
	{"id": "nailong_photo", "name": "真香", "desc": "买下奶龙写真。"},
	{"id": "rich", "name": "小金库", "desc": "手里攒到 40 枚硬币。"},
	{"id": "close", "name": "悬崖边上", "desc": "校长警告只差一次的时候，又撑过一晚。"},
	{"id": "wrong3", "name": "宁可错杀", "desc": "一晚拦错 3 个真人。"},
	{"id": "miss3", "name": "睁一只眼", "desc": "一晚放走 3 个假货。"},
	{"id": "fired", "name": "卷铺盖", "desc": "被校长辞退。"},
	{"id": "last_chance", "name": "续命", "desc": "警告攒满的那一晚，花钱撤销了一次。"},
	{"id": "story_main", "name": "学校的秘密", "desc": "读完老员工留下的最后一张便利贴（第 56 天）。"},
	{"id": "dayshift", "name": "镀金", "desc": "买下转正通知。最高的成就：两个排行榜上，你的名字是金色的。"},
	{"id": "mumu_pass", "name": "钦定", "desc": "在小卖部买下「木木新作·角色特批」。下一部游戏里，有一个角色是你的。"},
]
const GOLD := Color8(244, 206, 110)
const INK := Color(0.9, 0.88, 0.85)
const FONT: FontFile = preload("res://Shared/PixelFont.ttf")

var got := {}            # id -> true
## 调试截图（--shot=）和自动测试（soak）不写存档，免得把测试里拿到的成就混进真存档。
var persist := not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--shot="))
var stats := {"sealed": 0, "bought": 0, "best_night": 0, "fired": 0}
## 小卖部的角色特批（Game.SHOP 的 mumu_pass）：一辈子一张，跨局留着，被辞退也不清，和成就存在一起（本地 + 云端 ACH_KEY）。
## 空 = 没买过；买过是 {day 第几天买的, date 买入日期, judged, correct 当时一共判了几位、判对几位, name 玩家昵称（拿不到是空）, code 核对编号}。
## 开发者模式里买的多一个 dev: true：特批函上写「样张」、没有编号，也不存（开发者模式手机上连点版本号就能开）。
var special_pass := {}
var _layer: CanvasLayer
var _queue: Array = []
var _showing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if persist and cfg.load(PATH) == OK:
		for id: String in cfg.get_value("got", "ids", []):
			got[id] = true
		for k: String in stats.keys():
			stats[k] = int(cfg.get_value("stats", k, stats[k]))
		special_pass = _clean_pass(cfg.get_value("pass", "data", {}))
	_layer = CanvasLayer.new()
	_layer.layer = 210                    # 在设置菜单之上
	add_child(_layer)


func has(id: String) -> bool:
	return got.has(id)


func count() -> int:
	return got.size()


func info(id: String) -> Dictionary:
	for a: Dictionary in LIST:
		if a.id == id:
			return a
	return {}


func unlock(id: String) -> void:
	if got.has(id) or info(id).is_empty():
		return
	got[id] = true
	_save()
	unlocked.emit(id)
	_queue.append(id)
	if not _showing:
		_show_next()


## 云存档读回来的那份并进来：成就取并集、累计数取大的；角色特批本地没有就用云端的。有变化返回 true。
func merge(ids: Array, st: Dictionary, pass_data = null) -> bool:
	var changed := false
	var p := _clean_pass(pass_data)
	if special_pass.is_empty() and not p.is_empty():
		special_pass = p
		changed = true
	for id in ids:
		if not got.has(str(id)) and not info(str(id)).is_empty():
			got[str(id)] = true
			changed = true
	for k: String in stats.keys():
		if int(st.get(k, 0)) > int(stats[k]):
			stats[k] = int(st[k])
			changed = true
	if changed:
		_save()
	return changed


func _save() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("got", "ids", got.keys())
	for k: String in stats.keys():
		cfg.set_value("stats", k, stats[k])
	if not special_pass.is_empty() and not special_pass.get("dev", false):
		cfg.set_value("pass", "data", special_pass)
	cfg.save(PATH)


## 存档、云存档读回来的特批：类型理一遍（JSON 里数字是小数）；不像样的当没有。
static func _clean_pass(p) -> Dictionary:
	if not (p is Dictionary) or int(p.get("day", 0)) <= 0 or str(p.get("code", "")) == "":
		return {}
	return {"day": int(p.day), "date": str(p.get("date", "")), "judged": int(p.get("judged", 0)),
		"correct": int(p.get("correct", 0)), "name": str(p.get("name", "")), "code": str(p.code)}


## 特批函上的核对编号：「MC-」+ md5("mucheng|第几天|日期|判了几位|判对几位") 的前 8 位，大写、4 位一组。
## 作者收到截图，拿函上写的这几样照算一遍（设计/改动清单.md「角色特批」有一行 Python），对得上就是游戏里买的。
static func pass_code(day: int, date: String, judged: int, correct: int) -> String:
	var h := ("mucheng|%d|%s|%d|%d" % [day, date, judged, correct]).md5_text().substr(0, 8).to_upper()
	return "MC-%s-%s" % [h.substr(0, 4), h.substr(4, 4)]


## 刚在小卖部买下角色特批：记下这一张（开发者模式里的是样张，不存）。
func grant_pass() -> void:
	var date := Time.get_date_string_from_system()
	special_pass = {"day": Game.night, "date": date, "judged": Game.judged, "correct": Game.correct, "name": "",
		"code": pass_code(Game.night, date, Game.judged, Game.correct)}
	if Game.dev:
		special_pass["dev"] = true
	_save()
	pass_changed.emit()


## 特批函上的昵称拿到了（Cloud.ask_nickname）：记进去，下次打开还在。
func set_pass_name(nick: String) -> void:
	if special_pass.is_empty() or nick == "" or special_pass.get("name", "") == nick:
		return
	special_pass["name"] = nick
	_save()
	pass_changed.emit()


# ---------------------------------------------------------------------------
# 什么时候拿（各处调）
# ---------------------------------------------------------------------------

## 判完一位。tools：判之前对它用过哪些仪器（visitor.used）。
func note_judged(v: Dictionary, sealed: bool) -> void:
	if not (sealed and v.get("fake", false)):
		return
	stats.sealed += 1
	_save()
	if stats.sealed >= 10:
		unlock("seal10")
	if stats.sealed >= 100:
		unlock("seal100")
	var used: Dictionary = v.get("used", {})
	if used.has("thermometer") and v.has("temp"):
		unlock("thermo")
	if used.has("scanner") and v.has("emo"):
		unlock("scanner")


## 一晚结束（没被辞退）。night_no：刚结束的是第几天。
func note_night(night_no: int, missed: int, wrong: int, judged: int) -> void:
	stats.best_night = maxi(int(stats.best_night), night_no)
	_save()
	unlock("first_night")
	if missed == 0 and wrong == 0 and judged > 0:
		unlock("perfect")
		if Game.perfect_streak >= 3:
			unlock("perfect3")
	if wrong >= 3:
		unlock("wrong3")
	if missed >= 3:
		unlock("miss3")
	if Game.warnings == Game.MAX_WARNINGS - 1 and missed + wrong == 0:
		unlock("close")
	if night_no >= 7:
		unlock("week")
	if night_no >= Game.CYCLE:
		unlock("cycle1")
	if night_no >= Game.CYCLE * 2:
		unlock("cycle2")
	if night_no >= Game.CYCLE * 4:
		unlock("cycle4")
	if Game.coins >= 40:                   # 判对一位发 2 枚以后，20 枚第二天就有了
		unlock("rich")


func note_fired() -> void:
	stats.fired += 1
	_save()
	unlock("fired")


## 在小铺下了一单。id：买的哪样（瓜、奶龙写真、白班调令各有一个成就）。
func note_bought(id: String) -> void:
	stats.bought += 1
	_save()
	unlock("buy1")
	if stats.bought >= 10:
		unlock("buy10")
	unlock(id)


# ---------------------------------------------------------------------------
# 顶上滑下来的「成就解锁」
# ---------------------------------------------------------------------------

func _show_next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	var a := info(str(_queue.pop_front()))
	var box := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.05, 0.1, 0.94)
	st.set_content_margin_all(4)
	st.content_margin_left = 6
	st.content_margin_right = 8
	st.anti_aliasing = false
	box.add_theme_stylebox_override("panel", st)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	box.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load("res://Art/achieve/flower.png")
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)
	for part: Array in [["成就解锁", GOLD], [str(a.name), INK]]:
		var l := Label.new()
		l.text = part[0]
		l.add_theme_font_override("font", FONT)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", part[1])
		row.add_child(l)
	_layer.add_child(box)
	box.reset_size()
	var w := box.get_combined_minimum_size().x
	box.position = Vector2(roundf((480 - w) * 0.5), -30)
	var tw := box.create_tween()
	tw.tween_property(box, "position:y", 6.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(box, "position:y", -30.0, 0.3)
	tw.tween_callback(box.queue_free)
	tw.tween_callback(_show_next)
	Sfx.play(self, &"achieve")
