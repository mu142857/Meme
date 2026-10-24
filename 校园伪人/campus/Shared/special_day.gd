class_name SpecialDay
extends RefCounted

## 特殊日（作者 2026-10-23：每 5 天来一个特殊日，玩法和平常很不一样，让玩家有期待；只做不太要新素材的三种，轮着来）。
## 第 5、10、15……天，按 KINDS 的顺序轮：停电晚自习 → 运动会 → 月考 → 停电晚自习……（无尽，第 70 天以后照样轮）。
## Night.start 开班先定 Game.special_day，再抽快讯、生成来访者；快讯第一条写今天是什么特殊日、规则哪里不一样。
## 交班单（EndCard._show_sheet）最下面写下一个特殊日是哪天、是什么。
##   blackout 停电晚自习：监控只剩手电筒照到的一小块（CctvFeed.set_blackout），刷卡机断电没有记录；
##            假货身上看外貌的破绽少一大半（黑里看不见），多靠问话。
##   sports   运动会：同学胸前别着号码布（CctvFeed 叠一块，不重画立绘），学生卡「备注」页是报名表（项目、号码）；
##            「问学校」多两句「你报了什么项目？」「号码布几号？」。假货报错项目、号码对不上、别着别人的号码布。
##   exam     月考（抓替考）：同学的请假条左边夹着准考证（照片、考号、考场、座位），要和学生卡对上（照片、No.、班级、座号）；
##            伪人这一天都是来替考的：每个假货准考证上至少一处对不上。
## 第 5 天的木木和 AI 姐姐照样是最后一位（不用判，特殊日不影响他）。
## 调试：--special-day=blackout / sports / exam 当天就是这种特殊日。

const EVERY := 5
const KINDS := ["blackout", "sports", "exam"]
const NAMES := {"blackout": "停电晚自习", "sports": "运动会", "exam": "月考"}
## 快讯第一条（开班字卡、夹子上的快讯都是它打头）
const BULLETIN := {
	"blackout": "今天是特殊日：停电晚自习。全校停电，监控只剩手电筒照着的一小块；刷卡机断电，今晚没有刷卡记录。多问几句。",
	"sports": "今天是特殊日：运动会。同学胸前都别着号码布，学生卡「备注」页是报名表。问问报了什么项目、几号，对不上的拦下。",
	"exam": "今天是特殊日：月考。考生进校门要出示准考证（请假条左边），照片、考号、考场、座位要和学生卡对上。今晚有人来替考。",
}
const EVENTS := ["100米", "200米", "400米", "800米", "跳远", "跳高", "铅球", "接力", "拔河", "跳绳"]
const CAT := {"sports": "运动会", "exam": "月考"}
## 这一天每个假货先带一处特殊日的破绽的机会（月考：伪人都是来替考的）
const FIRST_CHANCE := {"sports": 0.6, "exam": 1.0}
## 停电：这些类的外貌破绽在黑里看不出来，不抽（眼睛发光、动作照样有）
const DARK_HIDDEN := ["颜色", "表面", "形状", "冒牌", "监控", "嘴"]
## 特殊日全对奖励（作者 2026-10-24：「每 5 天特殊日全对额外给硬币，让正常花钱的玩家大约第 25～30 天也能买到特批和光荣榜，价格不变」）：
## 第 k 个特殊日（第 5k 天）当晚一个都没判错（检讨书、道歉信兜住的不算错），交班多发 4k² 枚，封顶 150：
## 4、16、36、64、100、144、150、150……前面少后面多，高手不会太早攒够（模拟见 设计/改动清单.md）。
const BONUS_K := 4
const BONUS_CAP := 150


static func bonus(night_no: int) -> int:
	if of(night_no) == "":
		return 0
	var k := maxi(1, night_no / EVERY)
	return mini(BONUS_CAP, BONUS_K * k * k)


static func of(night_no: int) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--special-day="):
			return a.get_slice("=", 1)
	if night_no < EVERY or night_no % EVERY != 0:
		return ""
	return str(KINDS[(night_no / EVERY - 1) % KINDS.size()])


## 第 night_no 天以后的下一个特殊日：[第几天, 名字]。
static func next_after(night_no: int) -> Array:
	var n := (night_no / EVERY + 1) * EVERY
	return [n, str(NAMES[KINDS[(n / EVERY - 1) % KINDS.size()]])]


static func today() -> String:
	return Game.special_day


static func bulletin() -> Array:
	if not BULLETIN.has(Game.special_day):
		return []
	return [str(BULLETIN[Game.special_day]) + "今晚全部判对，交班多发 %d 枚硬币。" % bonus(Game.night)]


## 开班：今天各同学的运动会报名（项目、号码布），学生卡和来访者都照这个。
static func roll(gen: VisitorGen) -> void:
	Game.sports = {}
	if Game.special_day != "sports":
		return
	var used := {}
	for m: Dictionary in gen.memes:
		if not str(m.get("people", "")) in ["学生"] + School.COOL:
			continue
		var bib := gen.rng.randi_range(101, 399)
		while used.has(bib):
			bib += 1
		used[bib] = true
		Game.sports[str(m.id)] = {"event": EVENTS[gen.rng.randi() % EVENTS.size()], "bib": str(bib)}


## 学生卡上的座号（「走读 · 29 号」→ "29"）。
static func seat_of(m: Dictionary) -> String:
	var f: Array = m.get("file", [])
	var s := str(f[1]) if f.size() > 1 else ""
	var i := s.find("·")
	return s.substr(i + 1).replace("号", "").strip_edges() if i >= 0 else ""


## 新来访者（同学）：今天的特殊日要的东西。School.add_answers 之后调。
static func dress(v: Dictionary, gen: VisitorGen) -> void:
	if not v.has("school_qs"):
		return
	var m := gen.meme_of(v)
	match Game.special_day:
		"sports":
			var s: Dictionary = Game.sports.get(str(v.meme), {})
			if s.is_empty():
				return
			v["sports"] = true
			v["bib"] = str(s.bib)                      # 胸前别着的号码（CctvFeed 画）
			_swap_lesson(v, [[School.Q_EVENT, "报了%s。" % s.event], [School.Q_BIB, "%s 号。" % s.bib]])
		"exam":
			var seat := seat_of(m)
			if seat == "":
				return
			v["exam"] = true
			v.form["exam"] = {"photo": str(v.idle), "name": str(m.name), "no": str(m.no), "room": str(m.fields[3]), "seat": seat}
			if not v.has("case"):                      # 今天来学校就是来考试的
				v.answers[VisitorGen.Q_WHY] = "今晚月考，来考试的。"
				v.form["note"] = ["进校事由：", "参加月考。"]
			_swap_lesson(v, [[School.Q_ROOM, "%s，%s 号座位。" % [str(m.fields[3]), seat]]])


## 特殊日不上课：「今天第几节是什么课」换成当天的问题。
static func _swap_lesson(v: Dictionary, qa: Array) -> void:
	var qs: Array = v.school_qs
	if v.has("lesson_q"):
		v.answers.erase(v.lesson_q)
		qs.erase(v.lesson_q)
		v.erase("lesson_q")
	for p: Array in qa:
		v.answers[p[0]] = p[1]
		qs.insert(mini(2, qs.size()), p[0])


## 怪异目录「运动会」「月考」两类（anomalies.json 的 special）。
static func apply(op: String, v: Dictionary, gen: VisitorGen) -> void:
	var rng := gen.rng
	var ans: Dictionary = v.answers
	match op:
		"event_wrong":                               # 报的项目说错（学生卡「备注」页的报名表对得上）
			var mine := str(Game.sports.get(str(v.meme), {}).get("event", ""))
			var others := EVENTS.filter(func(e: String) -> bool: return e != mine)
			ans[School.Q_EVENT] = "报了%s。" % others[rng.randi() % others.size()]
		"event_dunno":
			ans[School.Q_EVENT] = ["项目？……什么项目？", "今天有运动会？", "我报了……跑步？"][rng.randi() % 3]
		"bib_say":                                   # 号码说的和胸前、报名表都不一样
			ans[School.Q_BIB] = "%d 号。" % (int(v.bib) + rng.randi_range(1, 40))
		"bib_other":                                 # 胸前别的是别人的号码布（嘴上也照着说）
			var pool := Game.sports.keys().filter(func(k: String) -> bool: return k != str(v.meme))
			if not pool.is_empty():
				var other := str(Game.sports[pool[rng.randi() % pool.size()]].bib)
				v["bib"] = other
				ans[School.Q_BIB] = "%s 号。" % other
		"bib_none":                                  # 胸前没有号码布，问起来说丢了（报名表上有它）
			v["bib"] = ""
			ans[School.Q_BIB] = ["号码布？……丢了。", "我没有号码。", "什么号码布？"][rng.randi() % 3]
		"exam_photo":                                # 准考证照片是别人
			var other := gen.other_entry(v)
			v.form.exam["photo"] = str(other.get("idle", v.form.exam.photo))
		"exam_no":                                   # 考号错一位
			var no := str(v.form.exam.no)
			var i := rng.randi_range(0, no.length() - 1)
			v.form.exam["no"] = no.substr(0, i) + str((int(no[i]) + rng.randi_range(1, 9)) % 10) + no.substr(i + 1)
		"exam_seat":
			v.form.exam["seat"] = str(int(v.form.exam.seat) + rng.randi_range(1, 12))
		"exam_room":                                 # 考场是别的班
			var cls := str(v.form.exam.room)
			v.form.exam["room"] = cls.replace("(%s)" % cls.get_slice("(", 1).get_slice(")", 0), "(%d)" % ((int(cls.get_slice("(", 1).get_slice(")", 0)) % 8) + 1))
		"exam_name":
			v.form.exam["name"] = Anomaly.typo(str(v.form.exam.name), str(v.form.exam.name), rng)
		"exam_say":                                  # 说的考场座位和准考证、学生卡都不一样
			ans[School.Q_ROOM] = "%s，%d 号座位。" % [str(v.form.exam.room), int(v.form.exam.seat) + rng.randi_range(1, 9)]
