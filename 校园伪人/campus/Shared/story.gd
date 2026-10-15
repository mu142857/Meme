class_name Story
extends RefCounted

## 来访剧情（Data/story.json）：按真身第几次来、上次是放行还是封存，挑它进门时主动说的那句。
## 来访记录在 Game.visits：{梗: {"n": 真身来过几次, "last": "pass" / "seal"}}，只记真身（假货来不算真身来过），跟着存档走。
## 假货不知道真身的来访记录：真身来过的话，它有 FAKE_SLIP 的机会说错——说成第一次来（不记得），
## 或者提前说了还没发生的事（编的）。说错的写进 rule_tells，「看看错在哪」里能看到。

const FAKE_SLIP := 0.5

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://Data/story.json"))
		_data = d if d is Dictionary else {}
	return _data


## 真身来过几次、上次怎么样。
static func record(meme: String) -> Dictionary:
	return Game.visits.get(meme, {"n": 0, "last": ""})


## 第 visit 次来（从 1 数）说什么。last：上一次是 "pass" / "seal" / ""。
static func line(meme: String, visit: int, last: String, rng: RandomNumberGenerator) -> String:
	var d: Dictionary = data().get(meme, {})
	if d.is_empty():
		return ""
	var stages: Array = d.get("stages", d.get("lines", []))
	if visit - 1 < stages.size():
		var s = stages[visit - 1]
		if s is Dictionary:
			if last == "seal" and s.has("after_sealed"):
				return str(s.after_sealed)
			return str(s.line)
		return str(s)
	var idle: Array = d.get("idle", [])
	return str(idle[rng.randi() % idle.size()]) if not idle.is_empty() else ""


## 生成来访者时调：写上这是第几次来、它该说的那句（v.visit、v.greet）。
static func assign(v: Dictionary, rng: RandomNumberGenerator) -> void:
	var rec := record(str(v.meme))
	var visit := int(rec.n) + 1
	v["visit"] = visit
	v["greet"] = line(str(v.meme), visit, str(rec.last), rng)


## 假货：真身来过的话，有一半机会说错（返回 1 = 多了一处破绽）。只是额外的破绽，VisitorGen 不拿它抵正常的怪异。
static func fake_slip(v: Dictionary, rng: RandomNumberGenerator) -> int:
	var visit := int(v.get("visit", 1))
	if visit <= 1 or str(v.get("greet", "")) == "" or rng.randf() >= FAKE_SLIP:
		return 0
	var meme := str(v.meme)
	var tells: Array = v.get("rule_tells", [])
	var d: Dictionary = data().get(meme, {})
	var stages: Array = d.get("stages", [])
	if not stages.is_empty() and visit + 1 < stages.size() and rng.randf() < 0.4:
		v.greet = line(meme, visit + 2, "", rng)          # 编的：提前说了还没发生的事
		tells.append("说了还没发生的事（真身这是第 %d 次来）" % visit)
	else:
		v.greet = line(meme, 1, "", rng)                  # 不记得：说成第一次来
		tells.append("不记得来过（真身这是第 %d 次来）" % visit)
	v["rule_tells"] = tells
	return 1


## 判完一位真身：记一次来访。走完剧情线最后一句拿成就。
static func note_visit(v: Dictionary, sealed: bool) -> void:
	if v.get("fake", false) or v.get("always_pass", false):
		return
	var meme := str(v.get("meme", ""))
	var rec := record(meme)
	var n := int(rec.n) + 1
	Game.visits[meme] = {"n": n, "last": "seal" if sealed else "pass"}
	var d: Dictionary = data().get(meme, {})
	if d.has("done") and n == d.get("stages", []).size():
		Achievements.unlock(str(d.done))


## 档案电脑「数值」页最后一行。
static func archive_line(meme: String) -> String:
	var rec := record(meme)
	if int(rec.n) <= 0:
		return "来访：还没来过"
	return "来访 %d 次，上次%s" % [int(rec.n), "放行" if rec.last == "pass" else "封存"]
