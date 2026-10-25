class_name VisitorGen
extends RefCounted

## 生成一位来访者：从 Data/roster.json 里一个梗的真身资料出发。
## - 真身：原样，只加一点「正常的变化」（站的位置、大小、呼吸快慢、污渍斑纹的随机种子），
##   所以同一个梗第二次来也不会一模一样，玩家只能对照档案，不能凭印象认。
## - 假货：再从 Data/anomalies.json（怪异目录，美术/_工具/怪异目录.py 生成）里抽 1～3 种怪异套上去
##   （Shared/anomaly.gd）。同一个互斥组（group）最多抽一个；需要的东西（眼睛标注、嘴、声音、站着……）
##   这个梗没有就不抽；每种怪异有「最早第几晚」，越往后能抽到的越隐蔽。
## - 单元：申请单、回答、走廊这三处单元不会同时出错（同属 unit 组，一个假货最多一处），至少留两处对的。
## 难度曲线（作者 2026-10-12）：夜班是无尽的，14 天一轮（Game.CYCLE）。一轮里从「一眼假、好几处不对、外貌为主」
## 慢慢变成「只有一处、要拿工具查」（关系要打电话、情绪要扫描、体温要测）。第 14 天以后一直停在最难的那一档。
## 见下面 tells_count / obvious_chance / _cat_weight。2026-10-12 复查：破绽数和「一眼外貌」都改成按天平滑往下走，
## 不再在第 4、7、10、11 天一下子掉一大截。第一轮以后的难度靠今夜快讯接着往上涨（Shared/night_rules.gd）。

## 前几晚（含）每个假货必须带一个一眼能看出来的「外貌」怪异（怪异目录里标了 obvious_look：眼睛发光、多一张嘴、
## 化掉、污渍、14 酱的骷髅头项链……）。作者 2026-10-12：前两晚只靠问话、走廊、时间露馅太难看出来，伪人就要长得诡异。
## 其余的怪异（第二、三个）照常随便抽，可能还是问话、乱码说话这些。
const OBVIOUS_UNTIL := 3
## 外貌一类（看监控就能发现）和要查的一类（问话、申请单、测温、情绪、关系……）。一轮里前者越来越少，后者越来越多。
const LOOK_CATS := ["眼睛", "嘴", "颜色", "形状", "表面", "冒牌", "动作", "监控"]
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


## 一晚的来访者：count 位，不重复的梗，至少一个假的。must：今夜快讯点了名的梗，保证今晚会来（顺序照样打乱）。
## 校园版：今晚各班安排（第二页「今晚安排表」）。同学说的进校理由要和自己班的安排对得上（假货可能说成别的，见 schedule_lie）。
const ACTS := {
	"晚自习": ["晚自习落了东西，回来拿。", "晚自习上完，作业本忘在教室了。"],
	"竞赛": ["竞赛加训，刚结束。", "物理竞赛加训，老师拖堂了。"],
	"校队": ["校队训练完了。", "篮球队加练，刚散。"],
	"模考": ["模考刚考完。", "模考考完了，脑子是空的。"],
	"实验": ["化学实验拖堂了。", "实验课做完了才让走。"],
}
const ACT_WEIGHT := {"晚自习": 6, "竞赛": 1, "校队": 1, "模考": 1, "实验": 1}
const GRADES := ["高一", "高二", "高三"]


func roll_timetable() -> Dictionary:
	var t := {}
	for g: String in GRADES:
		var row := []
		for i in int(School.CLASSES[g]):            # 高三多一个 9 班
			var w := ACT_WEIGHT.duplicate()
			if g == "高三":
				w["模考"] = 4                        # 高三三天两头模考
			var total := 0
			for k: String in w:
				total += int(w[k])
			var r := rng.randi_range(1, total)
			for k: String in w:
				r -= int(w[k])
				if r <= 0:
					row.append(k)
					break
		t[g] = row
	return t


## 「高二(4)班」→ ["高二", 4]；不是这个格式的（工作人员、木木）返回空。
static func class_of(v: Dictionary) -> Array:
	var c := str(v.get("form", {}).get("cls", ""))
	var a := c.find("(")
	var b := c.find(")")
	if a != 2 or b <= a + 1 or not c.substr(a + 1, b - a - 1).is_valid_int():
		return []
	return [c.left(2), int(c.substr(a + 1, b - a - 1))]


## 同学的进校理由：按今晚自己班的安排说（问话「这么晚来学校干什么？」和请假条事由一起改）。
func _schedule_reason(v: Dictionary) -> void:
	if str(v.get("people", "")) != "学生" or Game.timetable.is_empty() or v.get("exam", false):   # 月考那天是来考试的（SpecialDay.dress）
		return
	var gc := class_of(v)
	if gc.is_empty():
		return
	var act: String = Game.timetable[gc[0]][gc[1] - 1]
	v["schedule"] = act
	_say_why(v, act)


func _say_why(v: Dictionary, act: String) -> void:
	var lines: Array = ACTS[act]
	var why: String = lines[rng.randi() % lines.size()]
	v.answers[Q_WHY] = why
	if v.has("form"):
		v.form["note"] = ["进校事由：", why]


## 假货：说的是别的安排（自己班今晚没有这个）。
func schedule_lie(v: Dictionary) -> void:
	var mine := str(v.get("schedule", "晚自习"))
	var others := ACTS.keys().filter(func(k: String) -> bool: return k != mine)
	_say_why(v, others[rng.randi() % others.size()])


const Q_WHY := "这么晚来学校干什么？"
const SQUAT_CHANCE := 0.5


## 每天最后一位：固定的特殊人物（作者 2026-10-23）。值是 roster 里的 meme id；
## "jiahao" / "jiaxin" 是从 4 个嘉豪 / 嘉欣里随便挑一个（他们之后进随机池），"mumu_event" 是木木和 AI 姐姐（Night._mumu）。
## 前 14 天照 SCHEDULE。第 15 天以后（作者 2026-10-23：「只要是学生都可以进入循环……之前的伪人游戏被玩到 70 多天」）
## 只轮学生身份的特殊角色（ROTATION 的顺序，再加上 roster 里别的学生特殊角色，按 id 排在后面）；
## 木木那种一次性事件、工作人员和校外的不进。图还没到的（roster 里没有，比如 zhangwei）自动跳过，
## 一圈里人都不一样，所以同一个人不会连着两天来（第 14 天说的道理不在圈里）。
## 图还没画好的（roster 里没有）那天就没有特殊人物，多来一个随机同学（只会出在前 14 天）。
const SCHEDULE := {
	1: "jiahao", 2: "jiaxin", 3: "gaoxiaoxing", 4: "gugu_tomori", 5: "mumu_event", 6: "kunkun", 7: "laoda",
	8: "zhuangzhuang", 9: "gugu_admin", 10: "chengjisiji", 11: "wangqing", 12: "qianlong", 13: "tianluo", 14: "daoli",
}
const ROTATION := ["jiahao", "gaoxiaoxing", "jiaxin", "kunkun", "ousikai", "gugu_tomori", "jiulingba", "oyeye", "zhangwei"]

static var _rotation: Array = []


## 第 15 天以后轮的人：ROTATION 里 roster 有的 + roster 里别的学生身份特殊角色（学生卡上写着「高X(N)班」）。
static func rotation() -> Array:
	if not _rotation.is_empty():
		return _rotation
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://Data/roster.json"))
	var cards := {}
	for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json")):
		cards[str(m.id)] = m
	var have := {}
	for r: Dictionary in roster:
		have[str(r.meme)] = true
		have[str(r.get("people", ""))] = true            # 「嘉豪」「嘉欣」：有人就算有
	for id: String in ROTATION:
		if have.has(id) or (id == "jiahao" and have.has("嘉豪")) or (id == "jiaxin" and have.has("嘉欣")):
			_rotation.append(id)
	var extra := []
	for r: Dictionary in roster:
		var id := str(r.meme)
		var f: Array = cards.get(id, {}).get("fields", [])
		var c := str(f[3]) if f.size() > 3 else ""
		if r.get("special", false) and not id in _rotation and c.contains("高") and c.contains("班"):   # 「转校生 · 高一(3)班」也算学生
			extra.append(id)
	extra.sort()
	_rotation += extra
	return _rotation


static func special_of(night_no: int) -> String:
	if SCHEDULE.has(night_no):
		return str(SCHEDULE[night_no])
	var rot := rotation()
	if night_no <= Game.CYCLE or rot.is_empty():
		return ""
	return str(rot[(night_no - Game.CYCLE - 1) % rot.size()])


## 今天最后一位的 roster 资料（mumu_event 返回 {"meme": "mumu_event"}）；没有就返回空。
func special_base(night_no: int) -> Dictionary:
	var id := special_of(night_no)
	if id == "mumu_event":
		return {"meme": "mumu_event"}
	if id == "jiahao" or id == "jiaxin":
		var t := "嘉豪" if id == "jiahao" else "嘉欣"
		var pool := roster.filter(func(r: Dictionary) -> bool: return str(r.get("people", "")) == t)
		if id == "jiaxin" and night_no == 2:          # 第 2 天来的就是教学关里被冒充的那位嘉欣（Tutorial.TUT_ID），前后对得上
			var same := pool.filter(func(r: Dictionary) -> bool: return r.meme == Tutorial.TUT_ID)
			if not same.is_empty():
				return same[0]
		return pool[rng.randi() % pool.size()] if not pool.is_empty() else {}
	for r: Dictionary in roster:
		if r.meme == id:
			return r
	return {}


func night(count: int, night_no: int, must: Array = []) -> Array:
	Game.timetable = roll_timetable()                # 先排好今晚的安排，同学照着说进校理由
	Game.lessons = School.roll_lessons(rng)          # 今天各班的课（「问学校」的第几节课对它）
	SpecialDay.roll(self)                            # 特殊日：运动会的报名表
	var sp := special_base(night_no)
	# 随机的：普通同学、工作人员（特殊人物不进；嘉豪第 2 天起、嘉欣第 3 天起才进；热梗伪人的老梗角色不来了）
	var people := roster.filter(func(r: Dictionary) -> bool:
		if r.get("meme_cameo", false) or r.get("special", false):
			return false
		var t := str(r.get("people", ""))
		return not (t == "嘉豪" and night_no < 2) and not (t == "嘉欣" and night_no < 3))
	if Weather.raining():                          # 还没有下雨版立绘的人（Codex 没画完）下雨天不来，免得淋着雨又没理由
		people = people.filter(func(r: Dictionary) -> bool: return not r.has("people") or r.has("rain_art"))
	if not sp.is_empty():
		people = people.filter(func(r: Dictionary) -> bool: return r.meme != sp.meme)
	# 抽牌（1.1，测试玩家：「前期遇到的就那几个」）：这一轮还没来过的先来，都来过一遍再洗牌；嘉豪、嘉欣各自 4 个算 1 张牌。
	# 下雨天没有下雨版的人这晚不来，牌留着下次抽。
	_drawn = deck_load()
	var by_card := {}
	for r: Dictionary in people:
		var c := card_of(r)
		if not by_card.has(c):
			by_card[c] = []
		by_card[c].append(r)
	var cards := by_card.keys()
	cards.shuffle()
	var order := cards.filter(func(c: String) -> bool: return not _drawn.has(c)) + cards.filter(func(c: String) -> bool: return _drawn.has(c))
	var picks: Array = order.map(func(c: String) -> Dictionary: return by_card[c][rng.randi() % by_card[c].size()])
	var musts := roster.filter(func(r: Dictionary) -> bool: return r.meme in must)
	var pool := musts + picks.filter(func(r: Dictionary) -> bool: return not r.meme in must)
	var n := count - (0 if sp.is_empty() else 1)
	var out := []
	var any_fake := false
	for i in mini(n, pool.size()):
		var fake := rng.randf() < 0.5
		if i == n - 1 and not any_fake:
			fake = true
		any_fake = any_fake or fake
		out.append(make(pool[i], fake, night_no))
	out.shuffle()
	School.plan_cases(out, night_no, self)          # 校园版：像假的真人、班主任来电（Shared/school.gd）
	School.plan_pair(out, people, night_no, self)   # 校园版：同桌结伴（两人同框）
	School.plan_twins(out, people, night_no, self)  # 校园版：双胞胎同一晚都来
	if not out.any(func(v: Dictionary) -> bool: return v.get("fake", false)):   # 结伴、来电换掉了唯一的假货：再挑一位普通的换成假的
		var plain := []
		for i in out.size():
			if not out[i].has("case") and not out[i].has("pair") and not out[i].get("twin_event", false):
				plain.append(i)
		if not plain.is_empty():
			var k: int = plain[rng.randi() % plain.size()]
			out[k] = make(find_base(str(out[k].meme)), true, night_no)
	_deck_mark(out)
	School.place_calls(out, rng)
	if not sp.is_empty():                           # 最后一位：今天的特殊人物
		if sp.meme == "mumu_event":
			out.append(sp)
		elif sp.get("always_fake", false):          # 高小星：门口这个一定是假的，破绽只在学生卡上
			var v := _fresh(sp)
			v["fake"] = true
			v["tells"] = []
			v["rule_tells"] = v.get("rule_tells", []) + [str(sp.get("fake_tell", "学生卡对不上"))]
			v["lies"] = true
			v["call"] = {"mode": "since"}           # 打给同桌奥斯卡：「好几年没见过他了」（真的高小星从不来学校）
			out.append(v)
		else:
			var v := make(sp, rng.randf() < 0.5, night_no)
			if night_no == 2 and sp.meme == Tutorial.TUT_ID and Game.tutorial_done:   # 真假都一样开口：教学关昨晚拦下的就是冒充她的
				v["greet"] = "……听说昨晚有人冒充我？口罩都没摘，它学得像吗。"
			out.append(v)
	for v: Dictionary in out:                       # 下雨天没打伞的：理由写在申请单第三行（等进校事由、怪异都改完了再写，免得被盖掉）
		Weather.write_note(v)
	_roll_swipes(out.filter(func(v: Dictionary) -> bool: return v.has("idle")))
	return out


# ---------------------------------------------------------------------------
# 抽牌（1.1）：随机来访的普通同学、工作人员是一副牌，一轮里每张抽一次，抽完重洗。
# 状态存在 Game.deck（字符串「牌数:十六进制位图」，按 deck_cards() 的顺序，这一轮来过的那位置 1），跟着当局进度存档；
# 被辞退、重开一局清空。牌数和现在的名单对不上（加了新人）就当新的一轮。Game 上还没有 deck 时先记在内存里（_deck_mem）。
# ---------------------------------------------------------------------------

static var _deck_cards: Array = []
static var _deck_mem := ""
var _drawn := {}                 # 这一晚开班时，这一轮已经来过的牌（事件挑人时优先挑没来过的，见 School.plan_pair / plan_twins）


## 一张牌：嘉豪、嘉欣的 4 个变体各算一张（牌名就是「嘉豪」「嘉欣」），别人是自己的 id。
static func card_of(r: Dictionary) -> String:
	var t := str(r.get("people", ""))
	return t if t in ["嘉豪", "嘉欣"] else str(r.get("meme", ""))


## 整副牌（排好序）：名单里有 people 的、不是特殊角色的人。
func deck_cards() -> Array:
	if _deck_cards.is_empty():
		var d := {}
		for r: Dictionary in roster:
			if r.has("people") and not r.get("special", false) and not r.get("meme_cameo", false):
				d[card_of(r)] = true
		_deck_cards = d.keys()
		_deck_cards.sort()
	return _deck_cards


## 这一轮已经来过的牌。
func deck_load() -> Dictionary:
	var s := str(Game.get("deck")) if Game.get("deck") != null else _deck_mem
	var cards := deck_cards()
	var out := {}
	if Game.night <= 1 and Game.judged == 0:           # 新开一局（被辞退、重新开始）：牌全部收回重洗
		return out
	if s.get_slice(":", 0) != str(cards.size()):
		return out
	var hex := s.get_slice(":", 1)
	for i in cards.size():
		var ch := i / 4
		if ch < hex.length() and ("0x" + hex[ch]).hex_to_int() & (1 << (i % 4)):
			out[cards[i]] = true
	return out


func deck_save(drawn: Dictionary) -> void:
	var cards := deck_cards()
	var hex := ""
	for ch in ceili(cards.size() / 4.0):
		var v := 0
		for b in 4:
			var i: int = ch * 4 + b
			if i < cards.size() and drawn.has(cards[i]):
				v |= 1 << b
		hex += "%x" % v
	var s := "%d:%s" % [cards.size(), hex]
	if Game.get("deck") != null:
		Game.set("deck", s)
	else:
		_deck_mem = s


## 重开一局：牌全部收回重洗。
static func reset_deck() -> void:
	_deck_mem = ""
	if Game.get("deck") != null:
		Game.set("deck", "")


## 这一晚定下来的人记成来过；这一轮的牌都抽完了，就从今晚新一轮抽到的开始记。
func _deck_mark(out: Array) -> void:
	var fresh_round := {}
	for v: Dictionary in out:
		if v.get("special", false) or not v.has("people"):
			continue
		var c := card_of(v)
		if _drawn.has(c):
			fresh_round[c] = true
		else:
			_drawn[c] = true
	if deck_cards().all(func(c: String) -> bool: return _drawn.has(c)):
		_drawn = fresh_round
	deck_save(_drawn)


## 这张牌这一轮来过没有（事件挑人用）。
func drawn(meme_id: String) -> bool:
	return _drawn.has(card_of(find_base(meme_id)))


## 今晚的刷卡记录：几位不来门口的同学早就刷卡进校了（凑数，让记录不是空的）；
## 冒用学生卡的假货（怪异 card_used），它的卡今晚已经被真身刷过一次。
func _roll_swipes(tonight: Array) -> void:
	Game.swipes = {}
	var coming := tonight.map(func(v: Dictionary) -> String: return str(v.meme))
	var others := roster.filter(func(r: Dictionary) -> bool: return r.has("people") and not str(r.meme) in coming)
	others.shuffle()
	for r: Dictionary in others.slice(0, 8):
		Game.swipes[str(r.meme)] = _swipe_time()
	for v: Dictionary in tonight:
		if v.has("card_used"):
			Game.swipes[str(v.meme)] = str(v.card_used)


func _swipe_time() -> String:
	var m := rng.randi_range(21 * 60, 25 * 60 + 59)      # 21:00 ～ 次日 01:59（监控是凌晨两点多）
	return "%02d:%02d" % [(m / 60) % 24, m % 60]


func make(base: Dictionary, fake: bool, night_no := 1) -> Dictionary:
	var v := _fresh(base)
	if not fake:
		_excuse(v, night_no, excuse_chance(night_no))   # 真身也会「看着不对」，可附条写明了理由
		return v
	v["fake"] = true
	var n := tells_count(night_no)
	n = maxi(0, n - NightRules.ignore_some(v, self))     # 没看今夜快讯本身就是破绽：少抽一个普通怪异
	Story.fake_slip(v, rng)                         # 不知道真身来过几次、说错开场白：额外的破绽，不抵掉正常的怪异
	                                                # （以前会抵掉一个，第 11 天起每晚约半个假货只剩一句看不出错的开场白）
	var unit := true_unit(v)
	var options := catalog.filter(func(a: Dictionary) -> bool:
		if not Anomaly.fits(a, v, night_no) or NightRules.excluded(a, v, unit):
			return false
		if a.has("unit") and v.has("unit_override"):      # 已经因为没看快讯走错单元了，不再叠单元的怪异
			return false
		return not (a.has("temp") and v.has("temp")))
	if v.get("small_face", false):               # 全身入镜的脸太小：眼睛、嘴的怪异在监控里看不出来，哪一处都不抽
		options = options.filter(func(a: Dictionary) -> bool: return not a.cat in ["眼睛", "嘴"])
	if Game.special_day == "blackout":          # 停电：黑里看不见的外貌破绽不抽
		options = options.filter(func(a: Dictionary) -> bool: return not a.cat in SpecialDay.DARK_HIDDEN)
	var picked := []
	var groups := {}
	var day_cat := str(SpecialDay.CAT.get(Game.special_day, ""))   # 运动会、月考：先带一处当天的破绽（月考的伪人都是来替考的）
	var day_pool := options.filter(func(a: Dictionary) -> bool: return a.cat == day_cat)
	if not day_pool.is_empty() and rng.randf() < float(SpecialDay.FIRST_CHANCE.get(Game.special_day, 0.0)):
		var first := _weighted(day_pool, night_no)
		_take(first, groups)
		picked.append(first)
		n = maxi(0, n - 1)
	if rng.randf() < obvious_chance(night_no) and Game.special_day != "blackout":   # 前几晚：每个假货至少带一个一眼就能看出来的外貌怪异（往后机会越来越小）
		var easy := options.filter(func(a: Dictionary) -> bool: return a.get("obvious_look", false))
		if v.get("small_face", false):           # 全身入镜的（奶龙、闪身步、叮咚鸡）脸太小，眼睛嘴巴的怪异在监控里看不出来
			easy = easy.filter(func(a: Dictionary) -> bool: return not a.cat in ["眼睛", "嘴"])
		if easy.is_empty():                      # 万一这个梗一条外貌的都用不上，退回到别的明显怪异
			easy = options.filter(func(a: Dictionary) -> bool: return a.get("obvious", false))
		if not easy.is_empty():
			# 一半的机会先换角色的招牌特征（14 酱的项链、牛来的角、叮咚鸡的鸡冠……），不然全是眼睛嘴巴
			var sig := easy.filter(func(a: Dictionary) -> bool: return a.id == "detail_swap")
			var first: Dictionary = sig[0] if not sig.is_empty() and rng.randf() < 0.5 else _pick_by_category(easy, night_no)
			_take(first, groups)
			picked.append(first)
			n = maxi(0, n - 1)
	for i in n:
		var pool := options.filter(func(a: Dictionary) -> bool: return not _clash(a, groups))
		if Game.special_day == "blackout" and picked.is_empty() and n == 1:   # 停电：只有一处破绽的话，多半落在问话上（看不清脸）
			var talk := pool.filter(func(a: Dictionary) -> bool: return a.cat in ["问话", "学校问话", "班主任"])
			if not talk.is_empty() and rng.randf() < 0.7:
				pool = talk
		if pool.is_empty():
			break
		var a := _pick_by_category(pool, night_no)
		_take(a, groups)
		picked.append(a)
	var must := find(str(v.get("must_tell", "")))      # 特殊人物的招牌破绽（坤坤「两年半」）：假的一定带上
	if not must.is_empty() and not picked.has(must) and Anomaly.fits(must, v, night_no):
		picked.push_front(must)
	_apply_all(v, picked, night_no)
	v["tells"] = picked.map(func(a: Dictionary) -> String: return a.id)
	if night_no >= DISGUISE_FROM:                  # 后期假货也带一张对得上的附条当掩护（不算破绽，它身上照样有别的破绽）
		_excuse(v, night_no, excuse_chance(night_no) * 0.5)
	_mark(v, picked)
	return v


## 先套改样子的、改别处的，再定外貌问题怎么答（Anomaly.look_talk），最后套「问话」类：
## 说话腔调（加「回答：」、倒着说……）也要套到外貌的回答上。
func _apply_all(v: Dictionary, picked: Array, night_no: int) -> void:
	for a: Dictionary in picked:
		if a.cat != "问话":
			Anomaly.apply(a, v, self)
	Anomaly.look_talk(v, picked, self, night_no)
	for a: Dictionary in picked:
		if a.cat == "问话":
			Anomaly.apply(a, v, self)


## 互斥：同组只抽一个；换成冒牌图（fake_pose）以后原来的眼睛、嘴标注就对不上了，所以冒牌和眼睛、嘴类不同时出；
## 冒牌图和换招牌特征（swap）都是整张换图，也只能出一个。
static func _clash(a: Dictionary, groups: Dictionary) -> bool:
	if groups.has(a.group):
		return true
	if _swaps_image(a) and groups.has("_img"):
		return true
	if _on_face(a) and groups.has("_pose"):
		return true
	return a.get("act", {}).has("fake_pose") and groups.has("_face")


static func _take(a: Dictionary, groups: Dictionary) -> void:
	groups[a.group] = true
	if _on_face(a):
		groups["_face"] = true
	if a.get("act", {}).has("fake_pose"):
		groups["_pose"] = true
	if _swaps_image(a):
		groups["_img"] = true


static func _swaps_image(a: Dictionary) -> bool:
	return a.get("act", {}).has("fake_pose") or a.get("act", {}).has("swap")


static func _on_face(a: Dictionary) -> bool:
	return a.get("needs", []).any(func(x: String) -> bool: return x in ["eyes", "eyes2", "mouth"])


## 记下这个假货「说话有没有在骗你」「样子有没有不对」：商店里的测谎服务、外貌检测仪看这两个。
static func _mark(v: Dictionary, picked: Array) -> void:
	v["lies"] = picked.any(func(a: Dictionary) -> bool: return a.cat in ["问话", "安排表", "学校问话", "班主任", "运动会"]) \
			or v.get("rule_tells", []).any(func(t: String) -> bool: return "大声" in t or "老的" in t or "来过" in t or "还没发生" in t) \
			or v.get("look_modes", {}).values().any(func(m: String) -> bool: return m != "admit")   # 外貌照原样说、装傻
	# 读数也算（作者 2026-10-12：比如没经过「未识别到人脸」直接出类型，外貌检测仪要报异常）。
	# 只看挑中的怪异：今夜规则让所有人都闪一下「识别到人脸」那种不算。
	v["looks_odd"] = picked.any(func(a: Dictionary) -> bool:
		return a.cat in ["动作", "监控", "眼睛", "嘴", "颜色", "形状", "表面", "冒牌", "读数"])


## 指定怪异造一个假货（测试场景、怪异总览用）：ids 是 anomalies.json 里的 id。
func make_with(base: Dictionary, ids: Array) -> Dictionary:
	var v := _fresh(base)
	v["fake"] = true
	var used := []
	for id: String in ids:
		if not find(id).is_empty():
			used.append(id)
	_apply_all(v, used.map(func(id: String) -> Dictionary: return find(id)), 7)
	v["tells"] = used
	_mark(v, used.map(func(id: String) -> Dictionary: return find(id)))
	return v


## roster 里这位的资料（没有返回空）。
func find_base(id: String) -> Dictionary:
	for r: Dictionary in roster:
		if r.meme == id:
			return r
	return {}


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
	var m := meme_of(v)
	v["contacts"] = contacts_of(m)                  # 电话本：档案里的亲友（Scenes/phone_view.gd）
	v["emo_base"] = emotions_of(m)                  # 档案里的情绪（Scenes/scanner_view.gd）
	Anomaly.add_looks(v)                            # 外貌问话：looks 加进 answers，排在身份问题后面
	School.add_answers(v, self)                     # 校园版：问学校（同桌、学号、第几节课、班主任教什么）
	SpecialDay.dress(v, self)                       # 特殊日：号码布、准考证
	v.get("answers", {}).erase(Anomaly.Q_UNIT)      # 校园版没有单元，不问「你要去哪」
	NightRules.apply_all(v, self)                   # 今夜快讯：嗓子哑、灯坏了……真身假货都先照规则来
	if v.has("squat") and (rng.randf() < SQUAT_CHANCE or "--squat" in OS.get_cmdline_user_args()):   # 嘉豪经典蹲姿（调试 --squat 必蹲）：全身入镜蹲在地上，脸小（不出眼睛、嘴的怪异）
		v.idle = str(v.squat)
		v.talk = [str(v.squat)]
		if v.has("squat_rain"):
			v["rain_art"] = str(v.squat_rain)
		else:
			v.erase("rain_art")
		v["squat_pose"] = true
		v["small_face"] = true
	Weather.dress(v, rng)                           # 下雨天：打伞，或者没打伞但说得出理由（Shared/weather.gd）
	_schedule_reason(v)                             # 校园版：进校理由跟着今晚安排表
	Story.assign(v, rng)                            # 来访剧情：第几次来、进门说什么（Data/story.json）
	if v.has("greet_fixed"):                        # 特殊人物：进门固定先说这一句（高小星「爽啊！」）
		v["greet"] = str(v.greet_fixed)
	return v


## 档案亲友 → 电话本：[{name, id?, rel?, dead?}]。亲友是梗 id 的换成它的名字和关系；
## 「（忙音）」「（已注销）」这种本来就打不通（dead）；别的（「那位商家」）原样当名字。
func contacts_of(m: Dictionary) -> Array:
	var out := []
	for f: String in m.get("friends", []):
		var other := {}
		for x: Dictionary in memes:
			if x.id == f:
				other = x
		if not other.is_empty():
			out.append({"id": f, "name": str(other.name), "rel": str(m.get("relations", {}).get(f, ""))})
		else:
			out.append({"name": f, "dead": f.begins_with("（")})
	var t := School.teacher_of(m)                   # 校园版：同学的电话本里还有班主任（Shared/school.gd 的 teacher_line）
	if t != "":
		out.append({"name": t, "rel": "班主任", "teacher": true})
	var d := School.staff_dept(m)                   # 工作人员：打给部门领导（保卫处、教务处、后勤处）
	if not d.is_empty():
		out.append({"name": str(d[1]), "rel": str(d[0]), "dept": true})
	return out


## 档案情绪「情绪：憋97% 凶3%」→ [["憋", 97], ["凶", 3]]；没写比例的（「A得意 B自信」）比例记 -1。
func emotions_of(m: Dictionary) -> Array:
	var line := ""
	for l: String in m.get("stats", []):
		if l.begins_with("情绪"):
			line = l.substr(3)
	var out := []
	for tok in line.replace("·", " ").split(" ", false):
		var name := ""
		var num := ""
		for ch in tok:
			if ch.is_valid_int():
				num += ch
			elif ch != "%":
				name += ch
		if name != "":
			out.append([name, int(num) if num != "" else -1])
		elif num != "" and not out.is_empty() and int(out.back()[1]) < 0:
			out.back()[1] = int(num)            # 「狂喜 100%」：名字和比例中间隔了空格
	return out


## 先按「类」抽（每类机会差不多，条目多的问话类不会把别的类挤掉），再在类里按权重抽。
## CATEGORY_WEIGHT 里没写的类按 1.0；再乘上这一天的曲线（_cat_weight）。
## 校园版的「学校问话」「班主任」单独成类、分量大一点（作者 2026-10-23：问话要和热梗伪人不一样，新怪异别被老类稀释）。
const CATEGORY_WEIGHT := {"读数": 0.7, "单元": 0.6, "监控": 0.5, "冒牌": 1.5, "学校问话": 2.0, "班主任": 1.4, "运动会": 2.0, "月考": 2.0}


const CHECKLIST_CATS := ["问话", "测温", "情绪"]
const DEEP_CATS := ["请假条", "关系", "声音", "读数", "单元", "冒牌"]


# ---------------------------------------------------------------------------
# 看着不对、其实有合理理由（作者 2026-10-13：要有「对的但看着像错的」，理由合理；太简单就逐渐往后加，不要突然很难）
# 真身也会「看着不对」：申请单上夹一张附条写明原因（Scenes/closeup.gd 画在申请单右边）。馆规写着「照附条算」。
# 第 5 天起慢慢出现，第 28 天约三成真身带一个，第 56 天四成；第 26 天起假货也会带一张对得上的附条当掩护。
# 假货那边对应的破绽在怪异目录里：附条更正了时间、改后的还是错的（form_fix_wrong）；附条说体温偏高、测出来偏低（temp_slip_lie）。
# ---------------------------------------------------------------------------

const DISGUISE_FROM := 26
const SLIP_HINT_UNTIL := 14
const EXCUSES := {
	"temp_hot": {"from": 5, "slip": ["附条：", "一路跑过来的，", "体温可能偏高。"], "why": "体温偏高，附条写了一路跑过来的"},
	"emo_panic": {"from": 7, "slip": ["附条：", "刚在校门口", "被吓了一跳，", "可能有点慌。"], "why": "一阵阵慌张，附条写了刚被吓到"},
	"date_fix": {"from": 9, "slip": ["附条：", "时间填错了，", "应为 %s。", "（已盖更正章）"], "why": "请假条时间填错过，附条更正后是对的"},
}


## 一位真身带「合理的异常」的机会：第 5 天 5% → 第 28 天 30% → 第 56 天 40%。
static func excuse_chance(night_no: int) -> float:
	if night_no < 5:
		return 0.0
	if night_no <= 28:
		return lerpf(0.05, 0.30, (night_no - 5) / 23.0)
	return lerpf(0.30, 0.40, clampf((night_no - 28) / 28.0, 0.0, 1.0))


func _excuse(v: Dictionary, night_no: int, chance: float) -> void:
	if rng.randf() >= chance:
		return
	var kinds := EXCUSES.keys().filter(func(k: String) -> bool: return night_no >= int(EXCUSES[k].from) and _excuse_fits(k, v))
	if kinds.is_empty():
		return
	apply_excuse(v, kinds[rng.randi() % kinds.size()])
	if night_no < SLIP_HINT_UNTIL:                 # 刚出现那几天它进门会提一句，之后就得自己翻申请单
		v["slip_hint"] = true


func _excuse_fits(k: String, v: Dictionary) -> bool:
	if v.get("form", {}).has("slip"):
		return false
	match k:
		"temp_hot":
			return not v.has("temp") and not v.get("rule_tells", []).any(func(t: String) -> bool: return "体温" in t)
		"emo_panic":
			return not v.has("emo") and not v.get("emo_base", []).is_empty()
		"date_fix":                                  # 申请单上的时间还是档案里那个（假货改过时间的不用）
			return Anomaly.num_date(str(v.form.get("date", ""))) and str(v.form.date) == str(meme_of(v).get("fields", ["", ""])[1]) \
					and NightRules.find("tamper", "meme", v.meme).is_empty()
	return false


func apply_excuse(v: Dictionary, k: String) -> void:
	var e: Dictionary = EXCUSES[k]
	var slip: Array = e.slip.duplicate()
	match k:
		"temp_hot":
			v["temp"] = {"mode": "offset", "d": rng.randf_range(0.9, 1.5)}
		"emo_panic":
			v["emo"] = {"mode": "panic"}
		"date_fix":
			var right := str(v.form.date)
			var wd := wrong_date(true_date(v))
			v.form["date"] = "%d.%02d" % [wd.x, wd.y]
			v.form["date_struck"] = true
			slip[2] = str(slip[2]) % right
	v.form["slip"] = slip
	v["excuse"] = str(e.why)


## 一个假货身上几处破绽：第三处的机会前三天一半、第 6 天降到 0；第二处到第 6 天一直有、第 12 天降到 0。
## 平均：第 1～3 天 2.5 处 → 第 6 天 2 处 → 第 9 天 1.5 处 → 第 12 天起 1 处，每天少一点，不跳。
func tells_count(night_no: int) -> int:
	var second := clampf(1.0 - (night_no - 6) / 6.0, 0.0, 1.0)
	var third := clampf(0.5 * (6 - night_no) / 3.0, 0.0, 0.5)
	return 1 + int(rng.randf() < second) + int(rng.randf() < third)


## 第一处破绽一定是「一眼能看出来的外貌」的机会：前三天必定，之后每天少一点（第 7 天一半），第 11 天起不再保证。
static func obvious_chance(night_no: int) -> float:
	return clampf(1.0 - (night_no - OBVIOUS_UNTIL) / 8.0, 0.0, 1.0)


## 这一天在一轮里走到哪了：0（第 1 天）→ 1（第 14 天及以后）。
static func _progress(night_no: int) -> float:
	return clampf((night_no - 1) / float(Game.CYCLE - 1), 0.0, 1.0)


## 第一轮以后又走了多远：0（第 14 天）→ 1（第 28 天及以后）。外貌一类、一眼看得出的再往下压一截。
static func _late(night_no: int) -> float:
	return clampf((night_no - Game.CYCLE) / float(Game.CYCLE), 0.0, 1.0)


## 这一天某一类的分量：外貌类从 1.6 降到 0.3，要查的类从 0.5 升到 1.5。
static func _cat_weight(cat: String, night_no: int) -> float:
	var t := _progress(night_no)
	var curve := lerpf(1.6, 0.3, t) * lerpf(1.0, 0.5, _late(night_no)) if cat in LOOK_CATS else lerpf(0.5, 1.5, t)
	# 第 10～40 天：破绽慢慢从「问几句、测体温、扫情绪」挪到申请单细节、打电话、声音、读数这些要另外查的地方
	# （作者 2026-10-13：同学只问名字时间去哪、看温度情绪就能一直过关）
	var shift := clampf((night_no - 10) / 30.0, 0.0, 1.0)
	if cat in CHECKLIST_CATS:
		curve *= lerpf(1.0, 0.55, shift)
	elif cat in DEEP_CATS:
		curve *= lerpf(1.0, 1.4, shift)
	return float(CATEGORY_WEIGHT.get(cat, 1.0)) * curve


func _pick_by_category(pool: Array, night_no := 1) -> Dictionary:
	var cats := {}
	for a: Dictionary in pool:
		cats[a.cat] = true
	var names := cats.keys()
	var total := 0.0
	for c: String in names:
		total += _cat_weight(c, night_no)
	var r := rng.randf() * total
	var chosen: String = names.back()
	for c: String in names:
		r -= _cat_weight(c, night_no)
		if r <= 0.0:
			chosen = c
			break
	return _weighted(pool.filter(func(a: Dictionary) -> bool: return a.cat == chosen), night_no)


## 类里按权重抽；越往后，标了 obvious 的（一眼看出来的）分量越小。
func _weighted(pool: Array, night_no := 1) -> Dictionary:
	var fade := lerpf(1.0, 0.25, _progress(night_no)) * lerpf(1.0, 0.35, _late(night_no))
	var w := func(a: Dictionary) -> float:
		return float(a.get("weight", 1.0)) * (fade if a.get("obvious", false) else 1.0)
	var total := 0.0
	for a: Dictionary in pool:
		total += w.call(a)
	var r := rng.randf() * total
	for a: Dictionary in pool:
		r -= w.call(a)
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
	if parts.size() >= 1 and parts[0].is_valid_int():   # 「2022.??」只知道年份：月份记 0（哪个月都算对）
		return Vector2i(int(parts[0]), 0)
	return Vector2i(2026, 1)


## 随便一个时间，但一定和档案对不上（不会凑巧抽中对的；档案只写了年份的，年份就要不一样）。
func wrong_date(d: Vector2i) -> Vector2i:
	for i in 50:
		var r := Vector2i(rng.randi_range(2019, 2025), rng.randi_range(1, 12))
		if r.x != d.x or (d.y != 0 and r.y != d.y):
			return r
	return Vector2i(d.x - 3, 6)


## 差一点的时间：前后差一个月，或者差一年。
func near_date(d: Vector2i) -> Vector2i:
	if d.y == 0:                                       # 档案只写了年份：差一年才算差
		return Vector2i(d.x + (1 if rng.randf() < 0.5 else -1), rng.randi_range(1, 12))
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
	# 挑出里面的数字（网页版的精简引擎没有 RegEx，手动扫）
	var nums := []
	var cur := ""
	for ch in s + " ":
		if ch.is_valid_int() or (ch == "." and cur != "" and not "." in cur):
			cur += ch
		elif cur != "":
			nums.append(float(cur))
			cur = ""
	if nums.size() >= 2:
		return Vector2(nums[0], nums[1])
	if nums.size() == 1:
		return Vector2(nums[0] - 0.2, nums[0] + 0.2)
	return Vector2(36.5, 37.5)


## 随便另一个梗（「名字是别的梗」「来历是别的梗」用）。
## 同学、工作人员只从同一类人（不含特殊角色）里挑：1.0 测试时同框的第二个同学被问名字答「我是滚木」，玩家以为人变成了滚木（2026-10-24）。
func other_entry(v: Dictionary) -> Dictionary:
	var others := roster.filter(func(r: Dictionary) -> bool: return r.meme != v.meme)
	var t := str(v.get("people", ""))
	if t != "" and t != "特殊":
		var same := others.filter(func(r: Dictionary) -> bool:
			return not r.get("special", false) and (str(r.get("people", "")) == t or (t != "工作人员" and str(r.get("people", "")) in ["学生", "嘉豪", "嘉欣"])))
		if not same.is_empty():
			others = same
	return others[rng.randi() % others.size()] if not others.is_empty() else {}


## 这位来访者身上有哪些怪异（中文，写报告和调试用；游戏里一晚结束只报数字，不说是哪个）。
func describe(v: Dictionary) -> String:
	var parts := []
	for id: String in v.get("tells", []):
		if id.begins_with("detail_swap") and v.has("swap_name"):
			parts.append(str(v.swap_name))          # 换细节：说清楚换了什么（「十字架项链变成了骷髅头」）
		else:
			parts.append(str(find(id).get("name", id)))
	for t: String in v.get("rule_tells", []):      # 没看今夜快讯
		parts.append(t)
	return "、".join(parts)
