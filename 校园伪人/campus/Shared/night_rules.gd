class_name NightRules
extends RefCounted

## 今夜快讯（作者 2026-10-12：要能保证越来越难，后面用各种复杂的规则）。照《Papers, Please》的每日通告：
## 从第 START 天起，每晚开班前贴出几条只在今晚成立的规则，改变今晚什么算「对」。条数随天数一直涨（count_for），
## 所以过了第 14 天也不会停在一个难度上。规则存在 Game.tonight（不进存档：每晚重新抽）。
##
## 每条规则怎么生效：
##   reroute     某一类改走别的单元：真身走廊、说的、申请单都换成新单元；没看快讯的假货还去老单元
##   quarantine  封锁某个梗：今晚它来了一律封存，真的也封（should_seal）
##   hoarse      某个人嗓子哑了：真身报名字时前面带「（小声）」；没看快讯的假货照常大声
##   tamper      档案被人改过：快讯写着某个梗正确的走红时间，档案电脑上显示的是错的；
##               真身的申请单写对的（和档案对不上），没看快讯的假货照抄档案（和快讯对不上）
##   temp        暖气坏了 / 开太大：今晚真身的体温都比档案偏 d℃；没看快讯的假货测出来还是档案里的数
##   flash       人脸识别器在升级：今晚所有读数先闪一下「识别到人脸」，正常（这条怪异今晚不算）
##   lights      某个单元的灯坏了，一直闪，正常（那个单元的「灯乱闪」今晚不算）
## 后两条是第一轮（14 天）以后才有的「合法怪异」：看着像假货的样子，其实今晚是正常的。
## 「没看快讯」本身就是假货的破绽（v.rule_tells），抽到了就少抽一个普通怪异。

const START := 8                      # 第几天开始有快讯（第 7 天电话解锁以后）
const IGNORE := 0.55                  # 和它有关的假货，没看快讯的机会（第 35 天以前）
const IGNORE_LATE := 0.3              # 第 63 天以后：假货越来越会看快讯，只能靠别的破绽认（_ignore）
const KIND_NAMES := {"人类": "人类", "画中人": "画中人", "动物": "动物", "画中兽": "画中兽", "实体": "实体"}


## 第 n 天贴几条：第 8～14 天 1 条，15～21 天 2 条，22～28 天 3 条，29～35 天 4 条，之后 5 条。
## 一周多一条：第 8 天 1 条，15 天 2 条……第 43 天起 6 条（快讯纸放得下的最多条数）。
static func count_for(n: int) -> int:
	if n < START:
		return 0
	return mini(6, (n - 1) / 7)


## 假货「没看快讯」的机会：快讯条数涨满（第 43 天）前后，第 36～63 天慢慢从 IGNORE 降到 IGNORE_LATE，
## 所以条数不涨了难度也还在往上走：越往后，假货越会照着快讯装，破绽只剩那一处要查的。
static func _ignore() -> float:
	return lerpf(IGNORE, IGNORE_LATE, clampf((Game.night - 35) / 28.0, 0.0, 1.0))


## 抽今晚的规则。
static func roll(n: int, gen: VisitorGen) -> Array:
	var out := _roll(n, gen)
	var sp := special_rule(VisitorGen.special_of(n))      # 今天的特殊人物改一条规则（校园版，作者 2026-10-23）
	if not sp.is_empty():
		out = out.filter(func(r: Dictionary) -> bool: return r.type != sp.type)
		out.append(sp)
	return out


## 特殊人物来的那天，当晚的一条规则跟着变（快讯里写明）：
##   kunkun        篮球赛刚散场，大家体温都偏高（temp）
##   zhuangzhuang  教导主任把门卫室的电话也没收了（no_phone）
##   laoda         牢大肘击了刷卡机，刷卡记录全乱（no_swipe）
##   gugu_tomori   来了一只只会说「咕咕嘎嘎」的企鹅（只是预告，问它没用）
static func special_rule(id: String) -> Dictionary:
	match id:
		"kunkun":
			return {"type": "temp", "d": 1.0, "text": "篮球赛刚散场：今晚来的人体温都比学生卡上高 1.0℃。"}
		"zhuangzhuang":
			return {"type": "no_phone", "text": "教导主任查手机，把门卫室的电话也没收了：今晚打不了电话。"}
		"laoda":
			return {"type": "no_swipe", "text": "有人肘击了刷卡机：今晚的刷卡记录全乱了，别信。"}
		"gugu_tomori":
			return {"type": "notice", "text": "今晚会来一只企鹅。它只会说「咕咕嘎嘎」，问了也白问。"}
	return {}


static func _roll(n: int, gen: VisitorGen) -> Array:
	var count := count_for(n)
	if count <= 0:
		return []
	var rng := gen.rng
	var types := ["quarantine", "hoarse", "tamper"]       # 校园版没有单元，不出「改走别的单元」
	if Game.unlocked(&"thermometer"):
		types.append("temp")
	if n > Game.CYCLE:
		types += ["flash", "lights"]
	_shuffle(types, rng)
	var used_memes := {}
	var out := []
	for t: String in types:
		if out.size() >= count:
			break
		var r := _make(t, gen, used_memes)
		if not r.is_empty():
			out.append(r)
	return out


static func _make(t: String, gen: VisitorGen, used: Dictionary) -> Dictionary:
	var rng := gen.rng
	var drawn := gen.deck_load()                    # 抽牌（1.1）：快讯点名也只点这一轮还没来过的普通同学、工作人员（点了名的今晚一定来）
	var pick_meme := func(ok: Callable) -> Dictionary:
		var pool := gen.roster.filter(func(r: Dictionary) -> bool:
			return not used.has(r.meme) and ok.call(r) and r.has("people") and not r.get("special", false) \
					and not drawn.has(VisitorGen.card_of(r)) and not str(r.get("people", "")) in ["嘉豪", "嘉欣"])
		if pool.is_empty():
			return {}
		var r: Dictionary = pool[rng.randi() % pool.size()]
		used[r.meme] = true
		return r
	match t:
		"reroute":
			var kinds := {}
			for r: Dictionary in gen.roster:
				kinds[gen.true_kind(r)] = true
			var ks := kinds.keys()
			var kind: String = ks[rng.randi() % ks.size()]
			var from: String = Game.UNITS[kind]
			var to := gen.other_unit(from)
			return {"type": t, "kind": kind, "from": from, "to": to,
				"text": "%s 单元检修：今晚「%s」一律改走 %s 单元。" % [from, kind, to]}
		"quarantine":
			var r: Dictionary = pick_meme.call(func(_r: Dictionary) -> bool: return true)
			if r.is_empty():
				return {}
			return {"type": t, "meme": r.meme, "text": "「%s」今天请假在家：来了一律拦下，真的也要拦。" % r.label}
		"hoarse":
			var r: Dictionary = pick_meme.call(func(x: Dictionary) -> bool:     # 报名字是一句话的（不是「（动作）」）
				return not str(x.answers.get(Anomaly.Q_QUOTE, "（")).begins_with("（"))
			if r.is_empty():
				return {}
			return {"type": t, "meme": r.meme, "text": "「%s」今晚嗓子哑了：报名字只能小声说。" % r.label}
		"tamper":
			var r: Dictionary = pick_meme.call(func(x: Dictionary) -> bool: return _numeric_date(str(x.form.get("date", ""))))
			if r.is_empty():
				return {}
			var d: String = str(r.form.date)
			var y := int(d.get_slice(".", 0)) - rng.randi_range(1, 3)
			var wrong := "%d.%02d" % [y, rng.randi_range(1, 12)]
			return {"type": t, "meme": r.meme, "right": d, "wrong": wrong,
				"text": "学生卡被人改过：「%s」来学校的时间应该是 %s，电脑上写的不对。" % [r.label, d]}
		"temp":
			var d := (0.5 * rng.randi_range(3, 6)) * (-1.0 if rng.randf() < 0.5 else 1.0)
			return {"type": t, "d": d,
				"text": ("门卫室暖气坏了：今晚测出来的体温，都比学生卡上低 %.1f℃。" if d < 0 else "门卫室暖气开太大：今晚测出来的体温，都比学生卡上高 %.1f℃。") % absf(d)}
		"flash":
			return {"type": t, "text": "识别器在升级：今晚读数会先闪「识别到人脸」，正常。"}
		"lights":
			return {"type": t, "unit": "A", "text": "校门口的灯坏了，今晚一直在闪，不算异常。"}
	return {}


static func _numeric_date(d: String) -> bool:
	var parts := d.split(".")
	return parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int()


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp


# ---------------------------------------------------------------------------
# 查今晚的规则
# ---------------------------------------------------------------------------

static func find(t: String, key := "", val = null) -> Dictionary:
	for r: Dictionary in Game.tonight:
		if r.type == t and (key == "" or r.get(key) == val):
			return r
	return {}


## 第一条永远是今天的天气（校园版）；特殊日再排在天气前面（Shared/special_day.gd）。
static func lines() -> Array:
	return SpecialDay.bulletin() + [Weather.bulletin()] + Game.tonight.map(func(r: Dictionary) -> String: return str(r.text))


## 某一类今晚该去哪个单元（改道了就是新单元）。
static func unit_for(kind: String, normal: String) -> String:
	var r := find("reroute", "kind", kind)
	return str(r.to) if not r.is_empty() else normal


static func quarantined(meme: String) -> bool:
	return not find("quarantine", "meme", meme).is_empty()


static func temp_shift() -> float:
	var r := find("temp")
	return float(r.d) if not r.is_empty() else 0.0


## 档案电脑上显示的字段（被改过的那一条换成错的）。
static func archive_field(meme: String, i: int, text: String) -> String:
	var r := find("tamper", "meme", meme)
	return str(r.wrong) if i == 1 and not r.is_empty() else text


## 这一位该不该封存：假货要封；今晚封锁的梗也要封（木木永远通过）。
static func should_seal(v: Dictionary) -> bool:
	if v.get("always_pass", false):
		return false
	return v.get("fake", false) or quarantined(str(v.get("meme", "")))


## 今晚要保证出现的梗（规则点了名的）。
static func memes_needed() -> Array:
	var out := []
	for r: Dictionary in Game.tonight:
		if r.has("meme"):
			out.append(r.meme)
	return out


## 这条怪异今晚算不算数（合法怪异：快讯说了正常的，就不拿它当破绽抽）。
static func excluded(a: Dictionary, v: Dictionary, unit: String) -> bool:
	if not find("no_phone").is_empty() and (a.cat in ["关系", "班主任"] or "friends" in a.get("needs", []) or "dead_line" in a.get("needs", [])):
		return true                                     # 今晚电话被没收了：要打电话才查得出的破绽不出
	if (not find("no_swipe").is_empty() or Game.special_day == "blackout") and a.has("card"):
		return true                                     # 今晚刷卡记录乱了：冒用学生卡的破绽不出
	if a.id == "read_flash" and not find("flash").is_empty():
		return true
	if a.id == "lights_flicker" and not find("lights", "unit", unit).is_empty():
		return true
	return false


## 今晚的规则落到每一位身上（真身、假货都先按规则来；假货之后再看要不要「没看快讯」）。
static func apply_all(v: Dictionary, gen: VisitorGen) -> void:
	var kind := gen.true_kind(v)
	var rr := find("reroute", "kind", kind)
	if not rr.is_empty():
		_set_unit(v, str(rr.from), str(rr.to))
	if not find("hoarse", "meme", v.meme).is_empty() and v.answers.has(Anomaly.Q_QUOTE):
		v.answers[Anomaly.Q_QUOTE] = "（小声）" + str(v.answers[Anomaly.Q_QUOTE])
	if not find("flash").is_empty():
		v.read["flash"] = true
	if not find("lights", "unit", gen.true_unit(v)).is_empty():
		v.act["lights_flicker"] = true


## 假货：和它有关的规则，有 _ignore() 的机会「没看快讯」——照老样子来，这就是它的破绽。返回没看的条数。
static func ignore_some(v: Dictionary, gen: VisitorGen) -> int:
	var rng := gen.rng
	var ignore := _ignore()
	var tells: Array = v.get("rule_tells", [])
	var kind := gen.true_kind(v)
	var rr := find("reroute", "kind", kind)
	if not rr.is_empty() and rng.randf() < ignore:
		_set_unit(v, str(rr.to), str(rr.from))
		v["unit_override"] = str(rr.from)
		tells.append("没看快讯：还去老的 %s 单元" % rr.from)
	if not find("hoarse", "meme", v.meme).is_empty() and rng.randf() < ignore:
		v.answers[Anomaly.Q_QUOTE] = str(v.answers[Anomaly.Q_QUOTE]).trim_prefix("（小声）")
		tells.append("没看快讯：嗓子哑了还大声报名字")
	var tp := find("tamper", "meme", v.meme)
	if not tp.is_empty() and rng.randf() < ignore:
		v.form["date"] = str(tp.wrong)
		tells.append("没看快讯：请假条照抄了被改错的学生卡时间")
	if not find("temp").is_empty() and not v.has("temp") and rng.randf() < ignore * 0.6:
		v["temp"] = {"mode": "noshift"}
		tells.append("没看快讯：体温还是学生卡上的数，没按快讯偏")
	v["rule_tells"] = tells
	return tells.size()


static func _set_unit(v: Dictionary, from: String, to: String) -> void:
	v.form["unit"] = to
	if v.answers.has(Anomaly.Q_UNIT):
		v.answers[Anomaly.Q_UNIT] = str(v.answers[Anomaly.Q_UNIT]).replace(from, to)
