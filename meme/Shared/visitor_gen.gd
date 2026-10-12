class_name VisitorGen
extends RefCounted

## 生成一位来访者：从 Data/roster.json 里一个梗的真身资料出发。
## - 真身：原样，只加一点「正常的变化」（站的位置、大小、呼吸快慢、污渍斑纹的随机种子），
##   所以同一个梗第二次来也不会一模一样，玩家只能对照档案，不能凭印象认。
## - 假货：再从 Data/anomalies.json（怪异目录，美术/_工具/怪异目录.py 生成）里抽 1～3 种怪异套上去
##   （Shared/anomaly.gd）。同一个互斥组（group）最多抽一个；需要的东西（眼睛标注、嘴、声音、站着……）
##   这个梗没有就不抽；每种怪异有「最早第几晚」，越往后能抽到的越隐蔽。
## - 单元：申请单、回答、走廊这三处单元不会同时出错（同属 unit 组，一个假货最多一处），至少留两处对的。
## 难度：第一晚 2～3 种，第二、三晚 1～2 种，之后 1 种（隐蔽的那些从第三晚开始出现）。

## 前几晚（含）每个假货必须带一个 obvious 的怪异（怪异目录里标了 obvious：倒挂、两个、飘着、乱码说话……）
const OBVIOUS_UNTIL := 2
const KINDS := ["人类", "画中人", "动物", "画中兽", "实体"]   # 见 设计/角色设定.md「类型」

var roster: Array = []
var memes: Array = []
var catalog: Array = []
var rng := RandomNumberGenerator.new()


func _init() -> void:
	roster = JSON.parse_string(FileAccess.get_file_as_string("res://Data/roster.json"))
	memes = JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json"))
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://Data/anomalies.json"))
	rng.randomize()


## 一晚的来访者：count 位，不重复的梗，至少一个假的。
func night(count: int, night_no: int) -> Array:
	var pool := roster.duplicate()
	pool.shuffle()
	var out := []
	var any_fake := false
	for i in mini(count, pool.size()):
		var fake := rng.randf() < 0.5
		if i == count - 1 and not any_fake:
			fake = true
		any_fake = any_fake or fake
		out.append(make(pool[i], fake, night_no))
	return out


func make(base: Dictionary, fake: bool, night_no := 1) -> Dictionary:
	var v := _fresh(base)
	if not fake:
		return v
	v["fake"] = true
	var n := 3 if night_no <= 1 else (2 if night_no <= 3 else 1)
	n = rng.randi_range(maxi(1, n - 1), n)
	var options := catalog.filter(func(a: Dictionary) -> bool: return Anomaly.fits(a, v, night_no))
	var picked := []
	var groups := {}
	if night_no <= OBVIOUS_UNTIL:                # 前几晚：每个假货至少带一个一眼就能看出来的怪异
		var easy := options.filter(func(a: Dictionary) -> bool: return a.get("obvious", false))
		if not easy.is_empty():
			var first := _pick_by_category(easy)
			groups[first.group] = true
			picked.append(first)
			n = maxi(0, n - 1)
	for i in n:
		var pool := options.filter(func(a: Dictionary) -> bool: return not groups.has(a.group))
		if pool.is_empty():
			break
		var a := _pick_by_category(pool)
		groups[a.group] = true
		picked.append(a)
	for a: Dictionary in picked:
		Anomaly.apply(a, v, self)
	v["tells"] = picked.map(func(a: Dictionary) -> String: return a.id)
	_mark(v, picked)
	return v


## 记下这个假货「说话有没有在骗你」「样子有没有不对」：商店里的测谎服务、外貌检测仪看这两个。
static func _mark(v: Dictionary, picked: Array) -> void:
	v["lies"] = picked.any(func(a: Dictionary) -> bool: return a.cat == "问话")
	v["looks_odd"] = picked.any(func(a: Dictionary) -> bool:
		return a.cat in ["动作", "监控", "眼睛", "嘴", "颜色", "形状", "表面", "冒牌"])


## 指定怪异造一个假货（测试场景、怪异总览用）：ids 是 anomalies.json 里的 id。
func make_with(base: Dictionary, ids: Array) -> Dictionary:
	var v := _fresh(base)
	v["fake"] = true
	var used := []
	for id: String in ids:
		var a := find(id)
		if a.is_empty():
			continue
		if Anomaly.changes_look(a) and not v.get("own_art", false):
			continue                          # 改外貌的只给原创角色，指定了也不套
		Anomaly.apply(a, v, self)
		used.append(id)
	v["tells"] = used
	_mark(v, used.map(func(id: String) -> Dictionary: return find(id)))
	return v


func find(id: String) -> Dictionary:
	for a: Dictionary in catalog:
		if a.id == id:
			return a
	return {}


## 一份新的来访者：真身资料 + 正常的变化。
func _fresh(base: Dictionary) -> Dictionary:
	var v := base.duplicate(true)
	v["fake"] = false
	v["tells"] = []
	v["fx"] = {"seed": rng.randf() * 100.0}
	v["act"] = {
		"offset_x": rng.randf_range(-16.0, 16.0),   # 站的位置
		"scale_mul": rng.randf_range(0.94, 1.06),   # 离镜头远近
		"breath": rng.randf_range(0.75, 1.3),       # 呼吸快慢
	}
	v["audio"] = {}
	v["read"] = {}
	v["pitch"] = 1.0
	return v


## 先按「类」抽（每类机会差不多，条目多的问话类不会把别的类挤掉），再在类里按权重抽。
## CATEGORY_WEIGHT 里没写的类按 1.0。
const CATEGORY_WEIGHT := {"读数": 0.7, "单元": 0.6, "监控": 0.5, "冒牌": 1.5}


func _pick_by_category(pool: Array) -> Dictionary:
	var cats := {}
	for a: Dictionary in pool:
		cats[a.cat] = true
	var names := cats.keys()
	var total := 0.0
	for c: String in names:
		total += float(CATEGORY_WEIGHT.get(c, 1.0))
	var r := rng.randf() * total
	var chosen: String = names.back()
	for c: String in names:
		r -= float(CATEGORY_WEIGHT.get(c, 1.0))
		if r <= 0.0:
			chosen = c
			break
	return _weighted(pool.filter(func(a: Dictionary) -> bool: return a.cat == chosen))


func _weighted(pool: Array) -> Dictionary:
	var total := 0.0
	for a: Dictionary in pool:
		total += float(a.get("weight", 1.0))
	var r := rng.randf() * total
	for a: Dictionary in pool:
		r -= float(a.get("weight", 1.0))
		if r <= 0.0:
			return a
	return pool.back()


# ---------------------------------------------------------------------------
# 查档案：给 Anomaly 用
# ---------------------------------------------------------------------------

func meme_of(v: Dictionary) -> Dictionary:
	for m: Dictionary in memes:
		if m.id == v.meme:
			return m
	return {}


func true_kind(v: Dictionary) -> String:
	return str(meme_of(v).get("kind", "人类"))


func other_kind(k: String) -> String:
	var others := KINDS.filter(func(x: String) -> bool: return x != k)
	return others[rng.randi() % others.size()]


## 它本该去的单元：档案类型对应的单元。
func true_unit(v: Dictionary) -> String:
	return Game.unit_of(true_kind(v))


func other_unit(u: String) -> String:
	var others := Array(Game.UNITS.values()).filter(func(x: String) -> bool: return x != u)
	return others[rng.randi() % others.size()]


func true_name(v: Dictionary) -> String:
	return str(meme_of(v).get("name", v.get("label", "")))


## 档案里的走红时间（年, 月）；没写清楚的（问号）当作 2026 年 1 月。
func true_date(v: Dictionary) -> Vector2i:
	var s := str(meme_of(v).get("fields", ["", "2026.01"])[1])
	var parts := s.split(".")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return Vector2i(int(parts[0]), int(parts[1]))
	return Vector2i(2026, 1)


## 差一点的时间：前后差一个月，或者差一年。
func near_date(d: Vector2i) -> Vector2i:
	match rng.randi() % 3:
		0:
			return Vector2i(d.x - 1, d.y)
		1:
			return Vector2i(d.x, d.y + 1) if d.y < 12 else Vector2i(d.x + 1, 1)
	return Vector2i(d.x, d.y - 1) if d.y > 1 else Vector2i(d.x - 1, 12)


## 档案里写的热度范围（数值页「热度：37.0~38.0℃」）；只写了一个数的上下各放 0.2；没写的当 36.5～37.5。
func heat_range(meme_id: String) -> Vector2:
	var s := ""
	for m: Dictionary in memes:
		if m.id == meme_id:
			for line: String in m.get("stats", []):
				if line.begins_with("热度"):
					s = line
	var nums := []
	var re := RegEx.new()
	re.compile("\\d+(\\.\\d+)?")
	for r in re.search_all(s):
		nums.append(float(r.get_string()))
	if nums.size() >= 2:
		return Vector2(nums[0], nums[1])
	if nums.size() == 1:
		return Vector2(nums[0] - 0.2, nums[0] + 0.2)
	return Vector2(36.5, 37.5)


## 随便另一个梗（「名字是别的梗」「来历是别的梗」用）。
func other_entry(v: Dictionary) -> Dictionary:
	var others := roster.filter(func(r: Dictionary) -> bool: return r.meme != v.meme)
	return others[rng.randi() % others.size()] if not others.is_empty() else {}


## 这位来访者身上有哪些怪异（中文，写报告和调试用；游戏里一晚结束只报数字，不说是哪个）。
func describe(v: Dictionary) -> String:
	var parts := []
	for id: String in v.get("tells", []):
		parts.append(str(find(id).get("name", id)))
	return "、".join(parts)
