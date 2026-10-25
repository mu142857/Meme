class_name School
extends RefCounted

## 校园版才有的玩法（作者 2026-10-23：核心玩法和热梗伪人太像，要差异化，问话也要差异化）。
## 1. 问学校：问话列表多一组「问学校 →」，四个问题都能和学生卡、课表、班主任互相核对：
##    同桌叫什么（学生卡「档案」页）、学号（学生卡左上角 No.）、今天第几节什么课（学生卡「备注」页的今天课表）、
##    班主任教什么科（打给班主任，他一开口先报自己教什么）。假货的破绽在怪异目录的「学校问话」「班主任」两类。
## 2. 像假的真人（Game.cases）：转学生（学生卡写今天转入、卡还没开通、答不上同桌学号）、
##    请病假回来拿东西（说的和今晚安排表对不上，可班主任签了病假条、打过去也对得上）。
## 3. 班主任来电：夜里电话响，某班主任说「我们班 XX 今天请病假 / 住院 / 转走了」，XX 之后会来：
##    真人说得出正当理由（和班主任说的对得上，带着证明），假货不知道这回事，照平常的理由说。
## 4. 同桌结伴：一对同桌前后脚进校门，前一个说「同桌在后面」，后一个说「跟前面那个一起来的」，
##    两边说的名字都要和学生卡上的同桌对得上。

const Q_DESK := "你同桌叫什么？"
const Q_NO := "学号多少？"
const Q_LESSON := "今天第%s节是什么课？"
const Q_SUBJ := "班主任教什么科？"
const Q_TWIN := "你有兄弟姐妹吗？"         # 只有双胞胎（学生卡上写着 twin）问得出来
const Q_EVENT := "你报了什么项目？"      # 特殊日：运动会（Shared/special_day.gd）
const Q_BIB := "号码布几号？"
const Q_ROOM := "考场在哪？座位几号？"   # 特殊日：月考
const NUM := ["一", "二", "三", "四", "五", "六", "七", "八"]
const SUBJECTS := {"语": "语文", "数": "数学", "英": "英语", "物": "物理", "化": "化学", "生": "生物",
		"史": "历史", "地": "地理", "政": "政治", "体": "体育"}
## 班主任教什么（每个年级同一个班号的班主任是同一位，见 生成名单.py 的 TEACHERS）
const TEACHER_SUBJECT := {"王老师": "语文", "李老师": "数学", "张老师": "英语", "刘老师": "物理", "陈老师": "化学",
		"周老师": "生物", "孙老师": "历史", "胡老师": "地理", "郑老师": "政治"}
const GRADES := ["高一", "高二", "高三"]
## 一个年级几个班：高三多一个 9 班（久玲芭那个班）
const CLASSES := {"高一": 8, "高二": 8, "高三": 9}
const ITEMS := ["数学作业", "英语卷子", "物理练习册", "语文默写本", "药", "校服外套", "饭卡"]
const COOL := ["嘉豪", "嘉欣"]


# ---------------------------------------------------------------------------
# 课表：每晚给每个班排今天的 8 节课（学生卡「备注」页显示）
# ---------------------------------------------------------------------------

static func roll_lessons(rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var keys := SUBJECTS.keys()
	for g: String in GRADES:
		var row := []
		for c in int(CLASSES[g]):
			var day := ["语", "数", "英"]                   # 语数英天天有
			for i in 5:
				day.append(keys[rng.randi() % keys.size()])
			for i in range(day.size() - 1, 0, -1):          # 打乱（用 rng，重跑一样）
				var j := rng.randi_range(0, i)
				var t: String = day[i]
				day[i] = day[j]
				day[j] = t
			row.append("".join(day))
		out[g] = row
	return out


## 这个班今天的课（8 个字）；没排的返回 ""。
static func lessons_of(gc: Array) -> String:
	if gc.is_empty():
		return ""
	var row: Array = Game.lessons.get(gc[0], [])
	return str(row[gc[1] - 1]) if gc[1] - 1 < row.size() else ""


## 学生卡「备注」页的两行课表。
static func card_lines(m: Dictionary) -> Array:
	var gc := class_of_card(m)
	var day := lessons_of(gc)
	if day.length() < 8:
		return []
	return ["上午课：" + " ".join(day.left(4).split("")), "下午课：" + " ".join(day.right(4).split(""))]


## 学生卡上的班级（fields[3]「高一(3)班」「高一(3)班 · 新生」）→ ["高一", 3]。
static func class_of_card(m: Dictionary) -> Array:
	var c := str(m.get("fields", ["", "", "", ""])[3]) if m.get("fields", []).size() > 3 else ""
	var a := c.find("(")
	var b := c.find(")")
	if a != 2 or b <= a + 1 or not c.substr(a + 1, b - a - 1).is_valid_int():
		return []
	return [c.left(2), int(c.substr(a + 1, b - a - 1))]


static func teacher_of(m: Dictionary) -> String:
	for l: String in m.get("file", []):
		if l.begins_with("班主任："):
			return l.trim_prefix("班主任：")
	return ""


## 工作人员的进校登记归后勤处管（请假条上签的也是「后勤处」）。玩家报「不是学生的，打电话时学生卡上面没有电话」：
## 工作人员没有同桌、班主任，电话本是空的。现在电话本里能打给后勤处的何主任，工作证「档案」页第四行写「登记：后勤处（何主任）」
## （Scenes/archive_ui.gd）。保安、老师也归这里登记，不分部门：分了就和请假条上「后勤处」的签名对不上，真的也像假的。
const STAFF_DEPT := ["后勤处", "何主任"]


## 工作人员的 [部门, 领导]；不是工作人员返回 []。
static func staff_dept(m: Dictionary) -> Array:
	return STAFF_DEPT if str(m.get("people", "")) == "工作人员" else []


static func staff_dept_line(m: Dictionary) -> String:
	var d := staff_dept(m)
	return "%s（%s）" % d if not d.is_empty() else ""


## 部门领导接电话：先报部门，再说这人今晚进校登记过没有。假货看 visitor.call（和亲友电话同一套破绽，说法换成单位里的）。
static func dept_line(v: Dictionary, c: Dictionary, gen: VisitorGen) -> Array:
	var name := str(gen.meme_of(v).get("name", v.get("label", "")))
	var head := "%s，我姓%s。" % [str(c.get("rel", "")), str(c.name).left(1)]
	match str(v.get("call", {}).get("mode", "")):
		"home":
			return [head, "%s？就在我办公室呢，" % name, "刚还跟我说话。", "校门口那个是谁？"]
		"stranger":
			return [head, "%s？" % name, "名单上没这个人啊。", "你打错了吧。"]
		"date":
			var wrong := gen.true_date(v).x - gen.rng.randi_range(2, 4)
			if v.has("call_year"):
				wrong = int(v.call_year)
			v["call_year"] = wrong
			return [head, "%s？名单上有，" % name, "%d年来的学校。" % wrong, "工作证上没写？"]
		"since":
			return [head, "%s？" % name, "好久没来上班了，", "早就不干了啊。"]
	return [head, "%s？名单上有，" % name, "今晚进校登记过。"]


## 学生卡上的同桌（friends 里关系是「同桌」的那位）的 id。
static func desk_id(m: Dictionary) -> String:
	for f: String in m.get("friends", []):
		if str(m.get("relations", {}).get(f, "")) == "同桌":
			return f
	return ""


static func name_of(gen: VisitorGen, id: String) -> String:
	for x: Dictionary in gen.memes:
		if x.id == id:
			return str(x.name)
	return ""


# ---------------------------------------------------------------------------
# 问学校
# ---------------------------------------------------------------------------

## 新来访者：同学（和嘉豪嘉欣）加四个学校问题，school_qs 记下是哪几句（监控的问题列表单独一组）。
static func add_answers(v: Dictionary, gen: VisitorGen) -> void:
	if not str(v.get("people", "")) in ["学生"] + COOL:
		return
	var m := gen.meme_of(v)
	var gc := VisitorGen.class_of(v)
	if m.is_empty() or gc.is_empty():
		return
	var cool := str(v.people) in COOL
	var qs := []
	var desk := name_of(gen, desk_id(m))
	v["desk_id"] = desk_id(m)
	v.answers[Q_DESK] = (desk + ("。问这个干嘛。" if cool else "。")) if desk != "" else "没有同桌，我一个人坐。"
	if desk == "" and m.has("twin"):
		v.answers[Q_DESK] = "没有同桌，坐我%s后面。" % str(m.twin_word)
	qs.append(Q_DESK)
	if m.has("twin"):                              # 双胞胎：学生卡备注页互相写着
		v.answers[Q_TWIN] = "有，双胞胎%s%s，跟我一个班。" % [str(m.twin_word), name_of(gen, str(m.twin))]
		qs.append(Q_TWIN)
	v.answers[Q_NO] = str(m.no) + ("。记住了吗。" if cool else "。")
	qs.append(Q_NO)
	var day := lessons_of(gc)
	if day.length() == 8:
		var p := gen.rng.randi() % 8
		var q := Q_LESSON % NUM[p]
		v["lesson_q"] = q
		v["lesson_p"] = p
		v["lesson_s"] = str(day[p])             # 这节真正的课（请假条班级被怪异改掉以后，不能再按请假条去查课表）
		v.answers[q] = "第%s节是%s。" % [NUM[p], SUBJECTS[day[p]]] + ("睡过去了。" if cool else "")
		qs.append(q)
	var t := teacher_of(m)
	if TEACHER_SUBJECT.has(t):
		v.answers[Q_SUBJ] = "%s。" % TEACHER_SUBJECT[t] + ("管得可宽了。" if cool else "")
		qs.append(Q_SUBJ)
	v["school_qs"] = qs


## 怪异目录里「学校问话」类（anomalies.json 的 school）。
static func apply(op: String, v: Dictionary, gen: VisitorGen) -> void:
	var rng := gen.rng
	var ans: Dictionary = v.answers
	var m := gen.meme_of(v)
	match op:
		"desk_wrong":                                # 同桌说成了别人（学生卡「档案」页对得上）
			var pool := gen.memes.filter(func(x: Dictionary) -> bool:
				return str(x.get("people", "")) == "学生" and x.id != v.meme and x.id != str(v.get("desk_id", "")))
			if not pool.is_empty():
				ans[Q_DESK] = str(pool[rng.randi() % pool.size()].name) + "。"
		"desk_dunno":
			ans[Q_DESK] = ["同桌？……想不起来了。", "坐我旁边那个……那个谁。", "我同桌……姓什么来着？"][rng.randi() % 3]
		"desk_odd":                                  # 答非所问
			ans[Q_DESK] = ["同桌是一张木头桌子。", "我坐在每个人旁边。", "我的同桌，就是你啊。"][rng.randi() % 3]
		"no_wrong":                                  # 学号错一位
			var no := str(m.get("no", "0000"))
			var i := rng.randi_range(0, no.length() - 1)
			var d := (int(no[i]) + rng.randi_range(1, 9)) % 10
			ans[Q_NO] = no.substr(0, i) + str(d) + no.substr(i + 1) + "。"
		"no_dunno":
			ans[Q_NO] = ["学号……我没有号。", "……多少来着？", "学号是什么？"][rng.randi() % 3]
		"no_odd":
			ans[Q_NO] = ["我是第 %d 个进校门的。" % rng.randi_range(100, 999), "学号是我的名字。", "一、二、三、四……"][rng.randi() % 3]
		"lesson_wrong":                              # 今天第几节说成了别的课（学生卡「备注」页的课表对得上）
			if v.has("lesson_q"):
				var p := int(v.lesson_p)
				var others := SUBJECTS.keys().filter(func(k: String) -> bool: return k != str(v.get("lesson_s", "")) and k != "体")
				ans[str(v.lesson_q)] = "第%s节是%s。" % [NUM[p], SUBJECTS[others[rng.randi() % others.size()]]]
		"lesson_dunno":
			if v.has("lesson_q"):
				ans[str(v.lesson_q)] = ["今天……上课了吗？", "什么课都上了。", "课？什么课？"][rng.randi() % 3]
		"subj_wrong":                                # 班主任教什么说错（打给班主任，他自己会报）
			var t := teacher_of(m)
			var others := TEACHER_SUBJECT.values().filter(func(s: String) -> bool: return s != TEACHER_SUBJECT.get(t, ""))
			ans[Q_SUBJ] = "%s。" % others[rng.randi() % others.size()]
		"subj_odd":
			ans[Q_SUBJ] = ["教我们怎么做人。", "什么都不教，就站在讲台上看着我们。", "教我们安静。"][rng.randi() % 3]
		"transfer_lie":                              # 说自己今天刚转来，躲开同桌、学号这些问题（学生卡上早就入学了，也有同桌）
			ans[Q_DESK] = "我今天刚转来的，还没排座位。"
			ans[Q_NO] = "刚转来，学号还没下来。"
			ans[Anomaly.Q_DATE] = "今天刚转来的。"
		"twin_deny":                                 # 双胞胎：说自己没有兄弟姐妹（学生卡上写着）
			ans[Q_TWIN] = ["没有，我是独生子女。", "兄弟姐妹？……没有吧。", "就我一个。"][rng.randi() % 3]
		"twin_wrong":                                # 双胞胎：说错对方的名字
			ans[Q_TWIN] = "有，双胞胎%s%s。" % [str(m.get("twin_word", "姐姐")), _other_student(gen, [str(v.meme), str(m.get("twin", ""))])]
		"in_class":                                  # 嘉豪嘉欣专属：本人此刻就在班里（作者 2026-10-24 宣传视频：「老师说嘉豪已经在班里打碟」）
			v["in_class"] = "打碟" if str(v.get("people", "")) == "嘉豪" else "照镜子"
		"practice_lie":                              # 坤坤专属：说在学校练了两年半（学生卡上 2026.09 入学，才来一个月）
			ans["你在学校练了多久了？"] = "两年半，一直在咱们学校体育馆练。"
		"leave_lie":                                 # 说自己今天请病假、回来拿东西（班主任说他没请假）
			var item: String = ITEMS[rng.randi() % ITEMS.size()]
			v["claims_leave"] = item
			ans[VisitorGen.Q_WHY] = "今天请病假了，回来拿%s。" % item
			if v.has("form"):
				v.form["note"] = ["进校事由：", "病假，回来拿%s。" % item]


# ---------------------------------------------------------------------------
# 像假的真人（Game.cases：学生卡 id → {kind, item}）
#   transfer 今天转入 / sick 请病假 / hospital 住院 / moved 转走了
# 班主任知道这几件事（打过去会说）；学生卡上看得出来的（转入、卡停用）在 archive_ui 里改。
# ---------------------------------------------------------------------------

## 真人带着这件事来：答话、请假条、附条都对得上。
static func apply_case(v: Dictionary, kind: String, gen: VisitorGen) -> void:
	var item: String = ITEMS[gen.rng.randi() % ITEMS.size()]
	Game.cases[str(v.meme)] = {"kind": kind, "item": item}
	v["case"] = kind
	var m := gen.meme_of(v)
	var t := teacher_of(m)
	var ans: Dictionary = v.answers
	var why := ""
	var slip := []
	match kind:
		"transfer":
			ans[Q_DESK] = "还没排座位，我今天刚来。"
			ans[Q_NO] = "学号还没下来，卡是今天下午才办的。"
			ans[Anomaly.Q_DATE] = "今天刚转来的。"
			why = "今天转学报到，%s。" % ("回宿舍放行李" if "住校" in str(m.get("file", ["", ""])[1]) else "回教室拿新发的书")
			slip = ["转学报到单：", "今日转入，", "卡还没开通。", "%s（签）" % t]
			v.form["date"] = "今天转入"
			v["contacts"] = v.get("contacts", []).filter(func(c: Dictionary) -> bool: return c.get("teacher", false))
		"sick":
			why = "今天请病假了，回来拿%s，明天要交。" % item
			slip = ["病假条：", "今日病假一天，", "晚上回校取物。", "%s（签）" % t]
		"hospital":
			why = "今天下午出院了，回来拿%s。" % item
			slip = ["出院证明：", "今日出院。", "（市医院盖章）"]
		"moved":
			why = "我转学了，回来把剩下的东西搬走。卡停了。"
			slip = ["转出证明：", "准许今晚", "进校取物。", "（教务处盖章）"]
	ans[VisitorGen.Q_WHY] = why
	v.form["note"] = ["进校事由：", {"transfer": "转学报到。", "sick": "病假，回来拿%s。" % item, "hospital": "出院了，回来拿%s。" % item,
			"moved": "转走了，回来搬东西。"}[kind]]   # 请假条上写短的（一行放不下整句）
	v.form["slip"] = slip
	v["excuse"] = "%s，带着%s" % [{"transfer": "今天刚转来", "sick": "请病假回来拿东西", "hospital": "刚出院回来拿东西",
			"moved": "转走了回来搬东西"}[kind], str(slip[0]).trim_suffix("：")]
	if Game.night < VisitorGen.SLIP_HINT_UNTIL:
		v["slip_hint"] = true


## 冒充一个「班主任说今天不在」的人：它不知道这回事，照平常的理由说（破绽 status_unaware）。
static func fake_unaware(v: Dictionary, kind: String, gen: VisitorGen) -> void:
	var item: String = ITEMS[gen.rng.randi() % ITEMS.size()]
	Game.cases[str(v.meme)] = {"kind": kind, "item": item}
	v["fake"] = true
	v["case"] = kind
	v["tells"] = v.get("tells", []) + ["status_unaware"]
	v["lies"] = true


## 班主任电话那头怎么说（电话页一行放 12 个字左右，挂断键上面最多 5 行，所以句子都切短）。
static func teacher_line(v: Dictionary, gen: VisitorGen) -> Array:
	var m := gen.meme_of(v)
	var t := teacher_of(m)
	var name := str(m.get("name", v.get("label", "")))
	var head := "我是%s，教%s的。" % [t, TEACHER_SUBJECT.get(t, "语文")]
	if "休学" in " ".join(m.get("file", [])):     # 高小星：真的那个从不来学校
		return [head, "%s？休学在家呢，" % name, "一次也没来过学校。"]
	var c: Dictionary = Game.cases.get(str(v.meme), {})
	var real: bool = not v.get("fake", false)
	match str(c.get("kind", "")):
		"transfer":
			return [head, "%s？今天刚转来，" % name, "手续是我签的。", "卡明天才开通。"]
		"sick":
			return [head, "%s今天请病假了。" % name] + (["说晚上回来拿%s，" % c.item, "跟我说过。"] if real else ["人在家躺着呢。"])
		"hospital":
			return [head, "%s住院了，" % name, "这几天不来。"] + (["今天出院？家长是说过", "这两天能出院。"] if real else ["还在医院呢，", "下午我刚去看过。"])
		"moved":
			return [head, "%s转学走了。" % name] + (["说今晚回来搬东西，", "教务处开了证明。"] if real else ["东西上周就搬完了。"])
	if v.has("claims_leave"):
		return [head, "%s？没请假啊，" % name, "今晚%s呢。" % str(v.get("schedule", "晚自习"))]
	var act := str(v.get("schedule", ""))
	if v.has("in_class"):                            # 假嘉豪 / 假嘉欣：本人这会儿就在教室里
		return [head, "%s？在班里%s呢，" % [name, str(v.in_class)], "刚还看见。", "校门口那个是谁？"]
	if str(v.get("people", "")) in COOL:              # 嘉豪嘉欣：「想来就来」，班主任早就习惯了
		return [head, "%s？我们班的，" % name, "口罩从来不摘那个。", "又这么晚往学校跑？"]
	if v.get("exam", false):
		return [head, "%s？我们班的。" % name, "今晚月考，", "应该在考场。"]
	if act == "":
		return [head, "%s？我们班的。" % name, "这么晚还在学校？"]
	return [head, "%s？我们班的。" % name, "今晚%s，" % act, "应该刚结束。"]


## 学生卡上被今晚的事改掉的地方（archive_ui 显示用）：入学时间、同桌、刷卡记录。没改返回 ""。
static func card_override(id: String, what: String) -> String:
	var kind := str(Game.cases.get(id, {}).get("kind", ""))
	match what:
		"date":
			return "今天转入" if kind == "transfer" else ""
		"desk":
			return "还没排" if kind == "transfer" else ""
		"swipe":
			if kind == "transfer":
				return "新卡还没开通，刷不开"
			if kind == "moved":
				return "卡已停用（转出）"
	return ""


# ---------------------------------------------------------------------------
# 一晚的安排：像假的真人、班主任来电、同桌结伴（VisitorGen.night 调）
# ---------------------------------------------------------------------------

## 新机制一天只上一样，而且上的那天一定出现（发版前复查 2026-10-23：原来第 3、4 天按概率挤着出，
## 第 3 天测温枪、转学生、同桌、天气、刷卡、高小星全在一起）。之后各按 *_CHANCE 出。
## 第 1 同桌同框 · 3 测温枪 · 5 停电 + 扫描仪 + 木木 · 6 班主任来电 · 7 电话 · 8 快讯 · 9 转学生 · 10 运动会 + 透镜 · 11 双胞胎 · 12 请病假回来拿东西
const CASE_FROM := 9          # 转学生
const SICK_FROM := 12         # 请病假回来拿东西（要打电话问班主任，电话第 7 天解锁）
const CALL_FROM := 6          # 班主任来电
const PAIR_FROM := 1          # 同桌结伴（作者 2026-10-23：第 1 天就来，和前作一眼不一样；第 3、4 位，一真一假）
const CASE_CHANCE := 0.35
const CALL_CHANCE := 0.5
const PAIR_CHANCE := 0.4
## 同桌结伴两个人同时站在画面里（作者 2026-10-23）；false 退回前后脚来的那版（前一个说同桌在后面，后一个说跟前面那个一起来的）
const PAIR_TOGETHER := true


static func _debug(flag: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + flag:
			return "1"
		if a.begins_with("--" + flag + "="):
			return a.get_slice("=", 1)
	return ""


## 能拿来当「事件主角」的随机同学（不是今天的特殊人物、有班级、有学生卡）。
static func _student(v: Dictionary) -> bool:
	return str(v.get("people", "")) == "学生" and not VisitorGen.class_of(v).is_empty() and v.has("school_qs")


## 普通的人排好以后（out 还没加特殊人物）：挑一位当像假的真人；挑一位当班主任来电的主角。
static func plan_cases(out: Array, night_no: int, gen: VisitorGen) -> void:
	Game.cases = {}
	Game.calls = []
	if _debug("video") != "":                     # 录宣传视频（Night.start 的 --video）：今晚什么事件都不出
		return
	var rng := gen.rng
	var no_phone := not NightRules.find("no_phone").is_empty()
	# 像假的真人
	var force := _debug("case")
	var kinds := []
	if night_no >= CASE_FROM or force != "":
		kinds.append("transfer")
	if (night_no >= SICK_FROM or force != "") and not no_phone:
		kinds.append("sick")
	if force in ["transfer", "sick"]:
		kinds = [force]
	elif night_no == CASE_FROM or night_no == SICK_FROM:   # 第一次出现的那天：一定来，而且是当天新上的那一种
		kinds = ["transfer" if night_no == CASE_FROM else "sick"].filter(func(k: String) -> bool: return k in kinds)
		force = "first_day" if not kinds.is_empty() else ""
	if not kinds.is_empty() and (rng.randf() < CASE_CHANCE or force != ""):
		var pool := out.filter(func(v: Dictionary) -> bool:
			return _student(v) and not v.fake and not v.form.has("slip") and int(Story.record(str(v.meme)).n) == 0)
		if not pool.is_empty():
			var v: Dictionary = pool[rng.randi() % pool.size()]
			apply_case(v, kinds[rng.randi() % kinds.size()], gen)
			if force in ["transfer", "sick", "1"]:   # 调试 --case=transfer / sick：排到第一位（截图用）
				out.erase(v)
				out.push_front(v)
	# 班主任来电：主角不排第一位（电话在他来之前响）
	var call := _debug("call")
	if call != "off" and ((night_no >= CALL_FROM and rng.randf() < CALL_CHANCE) or night_no == CALL_FROM or call != ""):   # 第一次那天一定响；调试 --call=off：今晚不来电
		var idx := []
		for i in range(1, out.size()):
			if _student(out[i]) and not out[i].has("case") and not out[i].has("pair"):
				idx.append(i)
		if not idx.is_empty():
			var i: int = idx[rng.randi() % idx.size()]
			var kind: String = ["sick", "hospital", "moved"][rng.randi() % 3]
			var fake := rng.randf() < 0.5 if call in ["", "1"] else call == "fake"
			var v: Dictionary = gen._fresh(gen.find_base(str(out[i].meme)))
			if fake:
				fake_unaware(v, kind, gen)
			else:
				apply_case(v, kind, gen)
			out[i] = v
			var m := gen.meme_of(v)
			var t := teacher_of(m)
			var cls := str(m.fields[3])
			var said: String = {"sick": "今天请病假回家了", "hospital": "住院了，这几天都不来学校", "moved": "今天转学走了，学生卡已经停了"}[kind]
			Game.calls.append({"meme": str(v.meme),
					"lines": ["电话响了。", "%s（%s的班主任）：" % [t, cls], "「我们班%s%s。」" % [str(m.name), said], "「跟你们门卫说一声。」"],
					"short": "%s来电：%s%s。" % [t, str(m.name), said]})


## 班主任来电在哪一位来之前响：主角之前（含主角）随便一位。同桌结伴排完再定，位置才不会变。
static func place_calls(out: Array, rng: RandomNumberGenerator) -> void:
	for c: Dictionary in Game.calls:
		for i in out.size():
			if str(out[i].meme) == c.meme:
				c["before"] = str(out[0 if _debug("call") not in ["", "off"] else rng.randi_range(0, i)].meme)   # 调试 --call：第一位来之前就响


## 双胞胎（作者 2026-10-23「双胞胎要」，学生卡是 生成名单.py 的 TWINS 复制出来的）：第 4 天起偶尔两个人同一晚都来，
## 同一张脸来两次。两个都真（学生卡、刷卡、「你有兄弟姐妹吗」都对得上），或者其中一个是假的冒充（照常带破绽，六成再说错双胞胎）。
const TWIN_FROM := 11         # 一天只上一样新机制（见上面 CASE_FROM）
const TWIN_CHANCE := 0.3


static func plan_twins(out: Array, people: Array, night_no: int, gen: VisitorGen) -> void:
	var force := _debug("twins")
	if _debug("video") != "":
		return
	if out.size() < 3 or (force == "" and night_no != TWIN_FROM and (night_no < TWIN_FROM or gen.rng.randf() >= TWIN_CHANCE)):   # 第一次那天一定来
		return
	var coming := out.map(func(v: Dictionary) -> String: return str(v.meme))
	var pairs := []
	for r: Dictionary in people:
		var t := str(gen.meme_of(r).get("twin", ""))
		if t != "" and str(r.meme) < t and not coming.has(str(r.meme)) and not coming.has(t):
			var other := gen.find_base(t)
			if not other.is_empty() and people.has(other):
				pairs.append([r, other])
	var slots := []
	for i in out.size():
		if not out[i].has("case") and not out[i].has("pair"):
			slots.append(i)
	if pairs.is_empty() or slots.size() < 2:
		return
	pairs = pairs.filter(func(p: Array) -> bool: return not gen.drawn(str(p[0].meme)) and not gen.drawn(str(p[1].meme)))
	if pairs.is_empty():                          # 抽牌（1.1）：这一轮双胞胎来过了就不再来
		return
	var pick: Array = pairs[gen.rng.randi() % pairs.size()]
	if gen.rng.randf() < 0.5:
		pick.reverse()
	var mode: String = force if force in ["real", "first", "second"] else ["real", "real", "first", "second"][gen.rng.randi() % 4]
	slots.shuffle()
	if force != "":                               # 调试 --twins：排在最前面两位
		slots = [0, 1]
	slots = slots.slice(0, 2)
	slots.sort()
	for k in 2:
		var fake: bool = mode == ["first", "second"][k]
		var v := gen.make(pick[k], fake, night_no)
		if fake and gen.rng.randf() < 0.6:
			var a := gen.find(["school_twin_deny", "school_twin_wrong"][gen.rng.randi() % 2])
			if not a.is_empty() and not v.tells.any(func(t: String) -> bool: return t.begins_with("school_twin")):   # 一句话只能说错一种
				Anomaly.apply(a, v, gen)
				v.tells.append(str(a.id))
				v["lies"] = true
		v["twin_event"] = true
		out[slots[k]] = v


## 同桌结伴：随机两位里换成一对同桌，前后脚来（out 已经打乱、还没加特殊人物）。
## 两个都真，或者一真一假；假的那个说的和学生卡、和另一个说的对不上（pair_alone / pair_wrong）。
static func plan_pair(out: Array, people: Array, night_no: int, gen: VisitorGen) -> void:
	var force := _debug("pair")
	if _debug("video") != "":
		return
	if out.size() < 3 or (force == "" and night_no != PAIR_FROM and (night_no < PAIR_FROM or gen.rng.randf() >= PAIR_CHANCE)):   # 第一次那天一定来
		return
	var coming := out.map(func(v: Dictionary) -> String: return str(v.meme))
	var pairs := []
	for r: Dictionary in people:                  # 两个人今晚都还没排上的同桌
		var d := desk_id(gen.meme_of(r))
		if str(r.get("people", "")) != "学生" or d == "" or str(r.meme) > d or coming.has(str(r.meme)) or coming.has(d):
			continue
		var other := gen.find_base(d)
		if not other.is_empty() and people.has(other):
			pairs.append([r, other])
	var slots := []                               # 换掉的两位：不动已经是事件主角的
	for i in out.size():
		if not out[i].has("case"):
			slots.append(i)
	if pairs.is_empty() or slots.size() < 2:
		return
	pairs = pairs.filter(func(p: Array) -> bool: return not gen.drawn(str(p[0].meme)) and not gen.drawn(str(p[1].meme)))
	if pairs.is_empty():                          # 抽牌（1.1）：两个人都要这一轮还没来过；牌里没有合适的一对就不结伴，不硬塞
		return
	var pick: Array = pairs[gen.rng.randi() % pairs.size()]
	if gen.rng.randf() < 0.5:
		pick.reverse()
	var mode: String = force if force in ["real", "first", "second"] else ["real", "real", "first", "second"][gen.rng.randi() % 4]
	var intro := force == "" and night_no == PAIR_FROM   # 第一次（第 1 天）：一定一真一假，排在第 3、4 位（前两位先熟悉一下）
	if intro:
		mode = ["first", "second"][gen.rng.randi() % 2]
	var a := gen.make(pick[0], mode == "first", night_no)
	var b := gen.make(pick[1], mode == "second", night_no)
	var k := 0 if force != "" else (mini(2, slots.size() - 2) if intro else gen.rng.randi() % (slots.size() - 1))   # 调试 --pair：排在最前面
	var i: int = slots[k]
	out.remove_at(slots[k + 1])
	out[i] = a
	out.insert(i + 1, b)
	var an := str(gen.meme_of(a).name)
	var bn := str(gen.meme_of(b).name)
	a["pair"] = "first"
	b["pair"] = "second"
	var wrong := _other_student(gen, [str(a.meme), str(b.meme)])
	if PAIR_TOGETHER:                             # 两人同框：一人一句
		a["pair_greet"] = "我跟同桌%s一起来的。" % bn
		b["pair_greet"] = "对，我们俩是同桌。"
	else:
		a["pair_greet"] = "我同桌%s在后面，马上到。" % bn
		b["pair_greet"] = "我跟%s一起来的，前面那个就是。" % an
	if mode == "first":                           # 前一个是假的：说的「同桌」不是学生卡上那位
		a["pair_greet"] = ("我同桌是%s，今天没来。" if PAIR_TOGETHER else "我同桌%s在后面，马上到。") % wrong
		a.answers[Q_DESK] = wrong + "。"           # 「问学校」问同桌也对不上（不然进门说一个、问起来又说对的）
		a.tells.append("pair_wrong")
		a["lies"] = true
	elif mode == "second":                        # 后一个是假的：说不认识旁边这个 / 自己一个人来的，或者说同桌是别人
		if gen.rng.randf() < 0.5:
			b["pair_greet"] = "旁边这个我不认识，碰巧一起到的。" if PAIR_TOGETHER else "我一个人来的。"
			b.tells.append("pair_alone")
		else:
			b["pair_greet"] = ("我同桌是%s。" if PAIR_TOGETHER else "我跟%s一起来的。") % wrong
			b.tells.append("pair_wrong")
		b.answers[Q_DESK] = wrong + "。"
		b["lies"] = true


static func _other_student(gen: VisitorGen, not_ids: Array) -> String:
	var pool := gen.memes.filter(func(x: Dictionary) -> bool: return str(x.get("people", "")) == "学生" and not str(x.id) in not_ids)
	return str(pool[gen.rng.randi() % pool.size()].name) if not pool.is_empty() else "王浩然"

