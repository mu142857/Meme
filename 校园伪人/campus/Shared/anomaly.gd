class_name Anomaly
extends RefCounted

## 把 Data/anomalies.json 里的一条「怪异」套到一位来访者（visitor 字典）身上。
## 一条怪异可能改这几处，cctv_feed / closeup / night 各自去读：
##   fx     → visitor.fx：来访者图上的着色器参数（Shared/visitor_fx.gdshader）
##   act    → visitor.act：监控画面里的动作（飘、抖、没影子、闪……）
##   audio  → visitor.pitch / audio_fx / audio：声音（只有 roster 里 voice_tells 的梗才会抽到）
##   talk   → 改 visitor.answers 的回答；talk_speed / talk_pause：说话的快慢
##   read   → visitor.read：人脸识别读数（闪过「识别到人脸」、卡住、乱码……）；kind_override：类型不对
##   form   → visitor.form：申请单（名字、时间、类型、来历、照片）
##   unit   → 单元：answer（说要去的单元不对）/ form（申请单上写错）/ walk（走错走廊）；
##            answer_f / form_f / walk_f：说要去、写着去、闯进了禁区 F（Game.FORBIDDEN）
##   temp   → visitor.temp：测温枪读数（mode: offset 偏多少 d / room 室温 / jump 乱跳 / none 测不出 / spot 头上烫 / neg 负的）
##   emo    → visitor.emo：情绪扫描仪读数（mode: other 别的梗的 / flat 平直线 / human 人的情绪 / want 渴望被归档 /
##            off 比例偏 d 个点 / panic 一阵阵慌张）。Scenes/scanner_view.gd 读
##   call   → visitor.call：打给档案亲友时那头怎么说（mode: home 本尊在家 / stranger 不认识 / answered 打不通的号码有人接 /
##            date 走红时间不对 / since 好久没见过它）。Scenes/phone_view.gd 读
## 数值写成 {"r": [最小, 最大]} 的，在这里随机取。
##   school → 校园版的「学校问话」「班主任」两类：同桌、学号、第几节课、班主任教什么答不对（Shared/school.gd 的 apply）
##   swap   → 换细节：roster 里的 swaps 是换好的整套图（比如 14 酱的十字架项链换成骷髅头），idle、talk 按 map 换掉
## 改外貌的怪异所有梗都能用（作者 2026-10-12 定）；颜色类要原图有颜色（needs colorful，roster 标了 mono 的不出）。

const Q_NAME := "叫什么名字？哪个班的？"   # 校园版的问法（美术/_工具/生成名单.py 里一起改）
const Q_QUOTE := "叫什么名字？哪个班的？"   # 名字和代表台词合并成一个问题了（2026-10-11 作者定），台词类怪异也改这一句
const Q_DATE := "哪年哪月来这个学校的？"
const Q_FROM := "从哪来的？"
const Q_UNIT := "你要去哪？"
## 外貌问话（作者 2026-10-12）：问话分「身份 / 外貌」两层，外貌按格子问。roster 里每个梗的 looks 写着每一格的真话
## （不会说话的 mute 用动作展示），加进 answers；visitor.look_qs 记下哪几句是外貌问题，监控的问题列表按这个分组。
## 假货身上改了外貌的怪异，问到那一格时三种答法（look_modes）：
##   admit 承认，还当成本来就这样 / dunno 装傻、说不上来 / deny 照档案原样说，和监控画面对不上（越往后越多）
const LOOK_ORDER := ["眼睛", "鼻子", "嘴", "头上", "戴着", "颜色", "身子", "手脚"]
const LOOK_Q := {
	"眼睛": "你的眼睛是什么样的？",
	"鼻子": "你的鼻子是什么颜色的？",
	"嘴": "你的嘴是什么样的？",
	"头上": "你头上有什么？",
	"戴着": "你身上戴着什么？",
	"颜色": "你是什么颜色的？",
	"身子": "你身上有什么特别的？",
	"手脚": "你的手脚是什么样的？",
}
## 怪异的类 → 改的是哪一格（冒牌的换细节看 roster 里那一套的 slot）
const LOOK_SLOT_OF_CAT := {"眼睛": "眼睛", "嘴": "嘴", "颜色": "颜色", "形状": "身子", "表面": "身子"}
const DUNNO := ["……我长什么样，你看不见吗？", "我没照过镜子。", "你说是什么样，就是什么样。", "这个……我想不起来了。"]
const DUNNO_MUTE := ["（一动不动，盯着镜头）", "（像没听见一样）", "（歪了歪头，没有动作）"]
## 不会说话的承认：把改过的那一格大大方方地亮给你看
const SHOW_MUTE := {"眼睛": "把眼睛凑到镜头前", "鼻子": "把鼻子凑到镜头前", "嘴": "张开嘴给你看", "头上": "低下头，让你看头顶",
		"戴着": "把那东西举起来给你看", "颜色": "原地转了一圈给你看", "身子": "挺起身子给你看", "手脚": "抬起来给你看"}
## 形近字：「名字错了一个字」用（找不到就随便换一个常见字）
const LOOKALIKE := {
	"奶": "仍", "龙": "笼", "牛": "午", "来": "未", "大": "太", "狗": "拘", "叫": "叩", "叮": "盯", "咚": "冬",
	"鸡": "鸿", "笑": "关", "袋": "代", "鼠": "窜", "闪": "问", "身": "射", "步": "少", "琵": "琶", "琶": "琵",
	"曲": "由", "子": "孑", "真": "直", "是": "足", "肥": "把", "嘟": "哪", "的": "约", "圆": "园", "头": "买",
	"耄": "耆", "耋": "耄", "酱": "将", "妈": "吗", "团": "因", "六": "大", "木": "本", "小": "少", "名": "各",
}
const FILLER := "口日目田甲申由电白自"


## 这条怪异在这位来访者身上能不能出现。
static func fits(a: Dictionary, v: Dictionary, night_no: int) -> bool:
	if int(a.get("night", 1)) > night_no:
		return false
	if a.has("unit") or str(a.id).contains("unit"):    # 校园版没有单元：走错单元、说错单元、申请单单元这些都不出
		return false
	if a.has("weather") and not Weather.fits(str(a.weather)):   # 天气类：要今天的天气对得上（Shared/weather.gd）
		return false
	for prefix: String in v.get("no_anomaly", []):     # 这个梗身上看着不合理的怪异（roster 里逐个截图看过定的）
		if str(a.id).begins_with(prefix):
			return false
	var pts: Dictionary = v.get("points", {}).get(v.idle, {})
	for need: String in a.get("needs", []):
		match need:
			"eyes":
				if pts.get("eyes", []).is_empty():
					return false
			"eyes2":
				if pts.get("eyes", []).size() < 2:
					return false
			"mouth":
				if pts.get("mouth", []).size() != 4:
					return false
			"voice":
				if not v.get("voice_tells", false) or str(v.get("voice", "")) == "":
					return false
			"fake_voice":
				if not v.get("voice_tells", false) or not v.has("fake_voice"):
					return false
			"fake_pose":
				if not v.has("fake_pose") and v.get("fake_poses", []).is_empty():
					return false
			"loop":
				if not v.has("loop"):
					return false
			"stands":
				if not v.get("stands", false):
					return false
			"colorful":                          # 颜色类：黑白的图（14 酱）偏色、褪色都看不出来
				if v.get("mono", false):
					return false
			"swap":
				if _swaps(v, "obvious").is_empty():
					return false
			"swap_s":
				if _swaps(v, "subtle").is_empty():
					return false
			"still":
				pass
			"people":                            # 校园版：同学、工作人员（有学生卡、工作证的人）
				if not v.has("people"):
					return false
			"schedule":                          # 校园版：今晚安排表上有它的班（普通同学）
				if not v.has("schedule"):
					return false
			"form_sign":                         # 校园版：请假条上有班主任签名（学生）
				if str(v.get("form", {}).get("sign", "")) == "":
					return false
			"friends":                           # 档案里有能打通的亲友（电话用；班主任不算，他说的话不看 visitor.call）
				if not v.get("contacts", []).any(func(c: Dictionary) -> bool: return not c.get("dead", false) and not c.get("teacher", false)):
					return false
			"dead_line":                         # 档案亲友里有一个本来就打不通的（（忙音）、（已注销））
				if not v.get("contacts", []).any(func(c: Dictionary) -> bool: return c.get("dead", false)):
					return false
			"emo_pct":                           # 档案情绪带百分比（「比例差得远」才看得出来）
				if not v.get("emo_base", []).any(func(e: Array) -> bool: return int(e[1]) >= 0):
					return false
			"friend_rel":                        # 档案里写了亲友是什么关系（不然「说错关系」没地方对照）
				if _relations(str(v.get("meme", ""))).is_empty():
					return false
			"friend_q":                          # 有「你认识 ×× 吗？」这个问题
				if not v.get("answers", {}).keys().any(func(q: String) -> bool: return q.begins_with("你认识")):
					return false
			"spoken_quote":                      # 代表台词是一句话（不是「（动作）」）才能改它的字
				if str(v.get("answers", {}).get(Q_QUOTE, "（")).begins_with("（"):
					return false
			"num_date":                          # 申请单上的时间是「年.月」（附条更正类要能写出一个对的时间来比）
				if not num_date(str(v.get("form", {}).get("date", ""))):
					return false
			"asym":                              # 镜像这类：本身左右对称的角色看不出来，不出
				if not v.get("asym", false):
					return false
			"school":                            # 校园版：有「问学校」那几个问题（Shared/school.gd）
				if not v.has("school_qs"):
					return false
			"desk":                              # 学生卡上有同桌
				if str(v.get("desk_id", "")) == "" or not v.get("answers", {}).has(School.Q_DESK):
					return false
			"lesson":                            # 有「今天第几节是什么课」
				if not v.has("lesson_q"):
					return false
			"subj":                              # 有「班主任教什么科」，电话本里有班主任
				if not v.get("answers", {}).has(School.Q_SUBJ) or not v.get("contacts", []).any(func(c: Dictionary) -> bool: return c.get("teacher", false)):
					return false
			"cool":                              # 嘉豪、嘉欣
				if not str(v.get("people", "")) in School.COOL:
					return false
			"twin":                              # 双胞胎（学生卡上写着，问得出「你有兄弟姐妹吗」）
				if not v.get("answers", {}).has(School.Q_TWIN):
					return false
			"event":                             # 只由事件套上（同桌结伴、班主任来电），不随机抽
				return false
			"sports":                            # 特殊日：运动会（别着号码布、有报名）
				if not v.get("sports", false):
					return false
			"exam":                              # 特殊日：月考（带着准考证）
				if not v.get("exam", false):
					return false
			"looks":                             # roster 里写了外貌问答
				if v.get("looks", {}).is_empty():
					return false
			_:
				if need.begins_with("q:") and not v.get("answers", {}).has(need.substr(2)):
					return false
	return true


## 这条怪异会不会改角色的外貌（画）。
static func changes_look(a: Dictionary) -> bool:
	if a.has("fx"):
		return true
	return a.has("form") and str(a.form.get("op", "")) in ["photo_mirror", "photo_hue"]


static func apply(a: Dictionary, v: Dictionary, gen: VisitorGen) -> void:
	var rng := gen.rng
	if a.has("fx"):
		for k: String in a.fx:
			var val = _resolve(a.fx[k], rng)
			match k:
				"tint_a":
					var t: Array = v.fx.get("tint", [1, 1, 1, 0])
					v.fx["tint"] = [t[0], t[1], t[2], val]
				"tint":
					var old: Array = v.fx.get("tint", [1, 1, 1, 0])
					v.fx["tint"] = [val[0], val[1], val[2], old[3]]
				"eye_extra":                          # 位置等换图时再算（见 eye_extra_at）
					v.fx["eye_extra_rel"] = str(a.fx[k].rel)
				"mouth_extra":
					v.fx["mouth_extra_rel"] = str(a.fx[k].rel)
				_:
					v.fx[k] = val
	if a.has("weather"):
		Weather.apply(str(a.weather), v, rng)
	if a.has("card"):                                   # 校园版：冒用学生卡，真身今晚已经刷卡进过校（VisitorGen._roll_swipes 记进刷卡记录）
		v["card_used"] = gen._swipe_time()
	if a.has("schedule"):                               # 校园版：进校理由和今晚安排表对不上
		gen.schedule_lie(v)
	if a.has("school"):                                 # 校园版：问学校答错、答不上、答非所问（Shared/school.gd）
		School.apply(str(a.school), v, gen)
	if a.has("special"):                                # 特殊日：运动会、月考（Shared/special_day.gd）
		SpecialDay.apply(str(a.special), v, gen)
	if a.has("act"):
		for k: String in a.act:
			if k == "fake_pose":                      # 冒牌货的样子：fake_poses 里随机一张（没有就用 fake_pose）
				var poses: Array = v.get("fake_poses", [])
				var pose: String = poses[gen.rng.randi() % poses.size()] if not poses.is_empty() else str(v.fake_pose)
				v.idle = pose
				v.talk = [pose]
				v.erase("loop")
				v["stands"] = false
			elif k == "swap":
				_swap(v, str(a.act[k]), rng)
			else:
				v.act[k] = _resolve(a.act[k], rng)
	if a.has("audio"):
		for k: String in a.audio:
			var val = _resolve(a.audio[k], rng)
			match k:
				"pitch":
					v.pitch = val
				"fx":
					v["audio_fx"] = val
				"other":
					var others := gen.roster.filter(func(r: Dictionary) -> bool:
						return r.meme != v.meme and str(r.get("voice", "")) != "")
					if not others.is_empty():
						v.voice = others[rng.randi() % others.size()].voice
				"fake":
					v.voice = v.fake_voice
				_:
					v.audio[k] = val
	if a.has("temp"):                                 # 测温：读数怎么不对（Scenes/temp_view.gd 读 visitor.temp）
		var tp := {}
		for k: String in a.temp:
			tp[k] = _resolve(a.temp[k], rng)
		v["temp"] = tp
	if a.has("emo"):                                  # 情绪扫描仪（Scenes/scanner_view.gd 读 visitor.emo）
		var em := {}
		for k: String in a.emo:
			em[k] = _resolve(a.emo[k], rng)
		v["emo"] = em
	if a.has("call"):                                 # 电话（Scenes/phone_view.gd 读 visitor.call）
		v["call"] = a.call.duplicate()
	if a.has("talk"):
		_talk(a.talk, v, gen)
	if a.has("read"):
		for k: String in a.read:
			if k == "kind":
				v["kind_override"] = gen.other_kind(gen.true_kind(v))
			else:
				v.read[k] = a.read[k]
	if a.has("form"):
		_form(str(a.form.op), v, gen)
	if a.has("unit"):
		match str(a.unit):
			"answer":
				if v.answers.has(Q_UNIT):
					var u := gen.true_unit(v)
					v.answers[Q_UNIT] = str(v.answers[Q_UNIT]).replace(u, gen.other_unit(u))
			"form":
				v.form["unit"] = gen.other_unit(str(v.form.get("unit", gen.true_unit(v))))
			"walk":
				v["unit_override"] = gen.other_unit(gen.true_unit(v))
			"cam":                                    # 左上角写着对的单元，画面是别的单元的走廊
				v["cam_backdrop_unit"] = gen.other_unit(gen.true_unit(v))
			"walk_f":                                 # 闯进了禁区
				v["unit_override"] = Game.FORBIDDEN
			"answer_f":
				if v.answers.has(Q_UNIT):
					v.answers[Q_UNIT] = str(v.answers[Q_UNIT]).replace(gen.true_unit(v), Game.FORBIDDEN)
			"form_f":
				v.form["unit"] = Game.FORBIDDEN


## roster 里这位能用的换细节：kind = obvious（一眼能看出来的）/ subtle。
static func _swaps(v: Dictionary, kind: String) -> Array:
	return v.get("swaps", []).filter(func(s: Dictionary) -> bool: return bool(s.get("obvious", false)) == (kind == "obvious"))


## 换细节：抽一套，idle、talk 换成换好的图；眼睛、嘴的标注跟着搬过去（换的图和原图一样大，位置不变）。
static func _swap(v: Dictionary, kind: String, rng: RandomNumberGenerator) -> void:
	var pool := _swaps(v, kind)
	if pool.is_empty():
		return
	var s: Dictionary = pool[rng.randi() % pool.size()]
	var m: Dictionary = s.map
	for from: String in m:
		if v.points.has(from):
			v.points[m[from]] = v.points[from]
	v.idle = m.get(v.idle, v.idle)
	v.talk = v.talk.map(func(p: String) -> String: return m.get(p, p))
	if v.has("loop"):                                 # 循环动画（闪身步）每一帧都换
		v.loop = v.loop.map(func(p: String) -> String: return m.get(p, p))
	v["swap_map"] = m                                  # 天气改回不打伞的图时也要照这个换（Weather._dry）
	v["swap_name"] = str(s.name)
	v["swap_slot"] = str(s.get("slot", ""))


static func _resolve(val, rng: RandomNumberGenerator):
	if val is Dictionary and val.has("r"):
		return rng.randf_range(float(val.r[0]), float(val.r[1]))
	return val


# ---------------------------------------------------------------------------
# 五官的位置（多出来的眼睛、嘴放哪）：按当前这张图的标注算，贴图坐标 0～1。
# 说话换图时标注跟着换，所以 apply 只记「放哪个部位」（eye_extra_rel / mouth_extra_rel），
# 真正的位置由 cctv_feed.gd 的 _place 每换一张图算一次。
# ---------------------------------------------------------------------------

## 多出来的眼睛：[x, y, 大小倍数]；这张图没标眼睛就是 [-1, -1, 1]（不画）。asp = 图的高 / 宽。
static func eye_extra_at(pts: Dictionary, asp: float, rel: String) -> Array:
	var eyes: Array = pts.get("eyes", [])
	if eyes.is_empty():
		return [-1.0, -1.0, 1.0]
	var e1: Array = eyes[0]
	var r: float = e1[2]
	var mx: float = e1[0]
	var my: float = e1[1]
	if eyes.size() > 1:
		mx = (e1[0] + eyes[1][0]) * 0.5
		my = (e1[1] + eyes[1][1]) * 0.5
	var p := Vector2(mx, my - 2.2 * r / asp)          # 额头：两眼中间往上（太高会被监控画面上沿切掉）
	match rel:
		"cheek":
			p = Vector2(e1[0], e1[1] + 2.6 * r / asp)
		"chin":
			var m: Array = pts.get("mouth", [])
			p = Vector2(mx, (m[1] + m[3] * 0.5 + 1.6 * r / asp) if m.size() == 4 else my + 5.0 * r / asp)
		"crown":
			p = Vector2(mx, my - 4.0 * r / asp)
	return [clampf(p.x, 0.03, 0.97), clampf(p.y, 0.03, 0.97), 1.0 if rel != "cheek" else 0.85]


## 多出来的嘴：[x, y]；这张图没标嘴就是 [-1, -1]（不画）。
static func mouth_extra_at(pts: Dictionary, asp: float, rel: String) -> Array:
	var m: Array = pts.get("mouth", [])
	if m.size() != 4:
		return [-1.0, -1.0]
	var p := Vector2(m[0], m[1] - m[3] * 3.0)
	var eyes: Array = pts.get("eyes", [])
	if not eyes.is_empty():                       # 额头：眼睛上面
		var my: float = eyes[0][1] if eyes.size() == 1 else (eyes[0][1] + eyes[1][1]) * 0.5
		p.y = my - 2.4 * float(eyes[0][2]) / asp
	match rel:
		"cheek":
			p = Vector2(m[0] + m[2] * 1.5, m[1] - m[3])
		"chin":
			p = Vector2(m[0], m[1] + m[3] * 2.4)
	return [clampf(p.x, 0.05, 0.95), clampf(p.y, 0.05, 0.95)]


# ---------------------------------------------------------------------------
# 问话
# ---------------------------------------------------------------------------

static func _talk(t: Dictionary, v: Dictionary, gen: VisitorGen) -> void:
	var rng := gen.rng
	if t.has("speed"):
		v["talk_speed"] = float(t.speed)
	if t.has("pause"):
		v["talk_pause"] = _resolve(t.pause, rng)
	if t.has("interrupt"):
		v["talk_interrupt"] = true
	if not t.has("op"):
		return
	var ans: Dictionary = v.answers
	var other: Dictionary = gen.other_entry(v)
	match str(t.op):
		"name_other":
			ans[Q_NAME] = "我是" + str(other.get("label", "别人")) + "。"
		"name_typo":
			ans[Q_NAME] = typo(str(ans[Q_NAME]), gen.true_name(v), rng)
		"quote_other":
			ans[Q_QUOTE] = str(other.get("answers", {}).get(Q_QUOTE, "……"))
		"date":
			var wd := gen.wrong_date(gen.true_date(v))
			ans[Q_DATE] = "%d 年 %d 月。" % [wd.x, wd.y]
		"date_near":
			var d := gen.true_date(v)
			ans[Q_DATE] = "%d 年 %d 月。" % [d.x, d.y]
			var near := gen.near_date(d)
			ans[Q_DATE] = "%d 年 %d 月。" % [near.x, near.y]
		"from_other":
			ans[Q_FROM] = str(other.get("form", {}).get("from", "网上")) + "。"
		"garble":                                 # 每句里随机几个字换成乱码
			for q: String in ans:
				var s := str(ans[q])
				var out := ""
				for ch in s:
					out += ["■", "□", "＃", "？"][rng.randi() % 4] if rng.randf() < 0.35 and not ch in "。，！？…—" else ch
				ans[q] = out
		"swallow":                                # 说到一半后面的字都被吞了
			for q: String in ans:
				var s := _bare(str(ans[q]))
				ans[q] = s.substr(0, maxi(1, s.length() / 2)) + "■■■"
		"friend_deny":
			for q: String in ans:
				if q.begins_with("你认识"):
					ans[q] = ["不认识。", "谁？没听说过。", "……不熟。"][rng.randi() % 3]
		"friend_wrong":
			for q: String in ans:
				if q.begins_with("你认识"):
					ans[q] = ["认识，它是我妈妈。", "认识，我们是同一个视频里的。", "认识，它欠我钱。"][rng.randi() % 3]
		"name_half":
			var n := gen.true_name(v)
			ans[Q_NAME] = n.substr(0, maxi(1, n.length() / 2)) + "……"
		"name_suffix":
			ans[Q_NAME] = gen.true_name(v) + "二号。"
		"name_reverse":
			ans[Q_NAME] = _reverse(gen.true_name(v)) + "。"
		"name_dunno":
			ans[Q_NAME] = ["……我叫什么来着？", "名字……忘了。", "你说我叫什么，我就叫什么。"][rng.randi() % 3]
		"quote_typo":
			ans[Q_QUOTE] = typo(str(ans[Q_QUOTE]), "", rng)
		"quote_half":
			var q := str(ans[Q_QUOTE])
			ans[Q_QUOTE] = _bare(q.substr(0, maxi(1, q.length() / 2))) + "……"
		"quote_twice":
			var q := _bare(str(ans[Q_QUOTE]))
			ans[Q_QUOTE] = q + "，" + q + "。对吧？"
		"quote_explain":
			ans[Q_QUOTE] = _bare(str(ans[Q_QUOTE])) + "。这句话的意思是，我很火。"
		"date_future":
			ans[Q_DATE] = "%d 年 %d 月。" % [gen.true_date(v).x + 1, rng.randi_range(1, 12)]
		"date_ancient":
			ans[Q_DATE] = "%d 年。" % rng.randi_range(1998, 2004)
		"date_vague":
			ans[Q_DATE] = ["前几年吧。", "很久以前。", "大概……某个夏天？"][rng.randi() % 3]
		"date_invalid":
			ans[Q_DATE] = "%d 年 %d 月。" % [gen.true_date(v).x, rng.randi_range(13, 15)]
		"from_vague":
			ans[Q_FROM] = "网上。"
		"from_generated":
			ans[Q_FROM] = ["我是被生成出来的。", "从一个对话框里。", "有人输入了一句话，我就出现了。"][rng.randi() % 3]
		"robot":
			for q: String in ans:
				ans[q] = "回答：" + str(ans[q])
		"third":
			for q: String in ans:
				ans[q] = "它说：" + str(ans[q])
		"askback":
			for q: String in ans:
				ans[q] = "你猜？"
		"hehe":
			for q: String in ans:
				ans[q] = "嘿嘿，" + str(ans[q])
		"sigh":
			for q: String in ans:
				ans[q] = "唉……" + str(ans[q])
		"same":
			var first: String = str(ans.values()[0])
			for q: String in ans:
				ans[q] = first
		"unsure":
			for q: String in ans:
				ans[q] = _bare(str(ans[q])) + "……吧？"
		"disclaimer":
			for q: String in ans:
				ans[q] = "作为一个人类，" + str(ans[q])
		"bracket":
			for q: String in ans:
				ans[q] = "【" + str(ans[q]) + "】"
		"polite":
			for q: String in ans:
				ans[q] = "您好，" + _bare(str(ans[q])) + "。感谢您的提问。"
		"counting":
			var i := 1
			for q: String in ans:
				ans[q] = str(ans[q]) + "（%d）" % i
				i += 1
		"whisper":
			var i := 0
			for q: String in ans:
				var s := _bare(str(ans[q]))
				ans[q] = _bare(s.substr(0, maxi(1, s.length() - i * 3))) + "……"
				i += 1
		"echo":
			for q: String in ans:
				ans[q] = q
		"service":
			for q: String in ans:
				ans[q] = "亲，" + _bare(str(ans[q])) + "。有什么可以帮您？"
		"reverse":
			for q: String in ans:
				ans[q] = _reverse(str(ans[q]))
		"insist":
			for q: String in ans:
				ans[q] = _bare(str(ans[q])) + "。我是真的。"
		"dots":
			for q: String in ans:
				ans[q] = "……"
		"shuffle":
			var keys := ans.keys()
			var vals := ans.values()
			vals.push_back(vals.pop_front())          # 整体错开一位：每句都答成了下一句的
			for i in keys.size():
				ans[keys[i]] = vals[i]
		"look_dunno":                             # 外貌一句都说不上来
			for slot: String in v.get("looks", {}):
				ans[LOOK_Q[slot]] = _dunno(v, rng)
		"look_other":                             # 某一格说成了别的梗的（还是那个梗的腔调）
			var slots: Array = v.get("looks", {}).keys()
			slots.shuffle()
			for slot: String in slots:
				var others := gen.roster.filter(func(r: Dictionary) -> bool:
					return r.meme != v.meme and r.get("looks", {}).has(slot))
				if not others.is_empty():
					ans[LOOK_Q[slot]] = str(others[rng.randi() % others.size()].looks[slot])
					break
		"look_extra":                             # 某一格还多一样，「你看不见」
			var slots: Array = v.get("looks", {}).keys()
			var slot: String = slots[rng.randi() % slots.size()]
			var truth := str(v.looks[slot])
			ans[LOOK_Q[slot]] = truth + "（又指了指身后，那里什么也没有）" if v.get("mute", false) \
					else voiced(_bare(truth) + "。还有一个，你看不见", v)
		"look_precise":                           # 精确得不像在说自己
			for slot: String in v.get("looks", {}):
				var truth := str(v.looks[slot])
				ans[LOOK_Q[slot]] = "（掏出一把尺子，一格一格量给你看）" if v.get("mute", false) \
						else _bare(truth) + "。误差不超过 0.01 毫米。"


# ---------------------------------------------------------------------------
# 外貌问话
# ---------------------------------------------------------------------------

## 新来访者：roster 的 looks 按固定顺序加进 answers（排在身份问题后面），look_qs 记下是哪几句。
static func add_looks(v: Dictionary) -> void:
	var looks: Dictionary = v.get("looks", {})
	var qs := []
	for slot: String in LOOK_ORDER:
		if looks.has(slot):
			v.answers[LOOK_Q[slot]] = str(looks[slot])
			qs.append(LOOK_Q[slot])
	v["look_qs"] = qs


## 这条怪异改的是哪一格外貌（不改外貌的是 ""）。换细节要先 apply 过（swap_slot 是那时记的）。
static func slot_of(a: Dictionary, v: Dictionary) -> String:
	if a.get("act", {}).has("swap"):
		return str(v.get("swap_slot", ""))
	return str(LOOK_SLOT_OF_CAT.get(a.cat, ""))


## 假货身上改了外貌的怪异，问到那一格怎么答。在「问话」类怪异之前调用（说话腔调的怪异再套到这些话上）。
static func look_talk(v: Dictionary, picked: Array, gen: VisitorGen, night_no: int) -> void:
	var looks: Dictionary = v.get("looks", {})
	var modes := {}
	for a: Dictionary in picked:
		var slot := slot_of(a, v)
		if slot == "" or not looks.has(slot) or modes.has(slot):
			continue
		var mode := _look_mode(night_no, gen.rng)
		modes[slot] = mode
		match mode:
			"admit":
				v.answers[LOOK_Q[slot]] = "（大大方方地%s）" % SHOW_MUTE[slot] if v.get("mute", false) \
						else voiced("对，" + _look_desc(a, v) + "。一直都是这样的", v)
			"dunno":
				v.answers[LOOK_Q[slot]] = _dunno(v, gen.rng)
			_:                                        # deny：照档案原样说（answers 里本来就是真话，不用改）
				pass
	v["look_modes"] = modes


## 承认 / 装傻 / 照原样说 的机会：前几晚多半一问就露馅，越往后越多「照原样说」（只能对着画面看出来）。
static func _look_mode(night_no: int, rng: RandomNumberGenerator) -> String:
	var w: Array = [0.45, 0.35] if night_no <= 3 else ([0.3, 0.3] if night_no <= 7 else [0.15, 0.25])
	var r := rng.randf()
	if r < w[0]:
		return "admit"
	return "dunno" if r < w[0] + w[1] else "deny"


## 怪异的名字改成它自己说的话：「眼睛比档案里大很多」→「眼睛比以前大很多」，括号里的说明去掉。
static func _look_desc(a: Dictionary, v: Dictionary) -> String:
	var s := str(v.get("swap_name", a.name)) if a.get("act", {}).has("swap") else str(a.name)
	var cut := s.find("（")
	if cut > 0:
		s = s.left(cut)
	return s.replace("比档案里", "比以前")


static func _dunno(v: Dictionary, rng: RandomNumberGenerator) -> String:
	if v.get("mute", false):
		return DUNNO_MUTE[rng.randi() % DUNNO_MUTE.size()]
	return voiced(_bare(DUNNO[rng.randi() % DUNNO.size()]), v)


## 生成的话套上这个梗的口癖（roster 的 tic）：牛来拖长音、14 酱的省略号、叮咚鸡的等通知……
static func voiced(s: String, v: Dictionary) -> String:
	s = _bare(s)
	match str(v.get("tic", "")):
		"——":
			var out := ""
			for ch in s:
				out += ch + ("——" if not ch in "，。？！…、 " else "")
			return out
		"……":
			return "……" + s.lstrip("…").replace("，", "。……") + "。"
		"哈哈哈":
			return s + "……哈哈哈哈"
		"啊":
			return s + "啊。"
		"等通知":
			return s + "。等通知。"
	return s + "。"


## 倒着说：字倒过来，括号、引号换回正确的方向（不然看着像排版坏了）。
static func _reverse(s: String) -> String:
	const PAIRS := {"（": "）", "）": "（", "「": "」", "」": "「", "【": "】", "】": "【"}
	var out := ""
	for i in range(s.length() - 1, -1, -1):
		out += PAIRS.get(s[i], s[i])
	return out


## 去掉句尾的标点（接别的话之前用，免得「！。」叠在一起）。
static func _bare(s: String) -> String:
	while s.length() > 1 and s[s.length() - 1] in "。！？…—，、 ":
		s = s.left(s.length() - 1)
	return s


## 「2026.03」这种年.月格式。
static func num_date(s: String) -> bool:
	return s.length() == 7 and s[4] == "." and s.left(4).is_valid_int() and s.right(2).is_valid_int()


static var _rel_cache := {}


## 档案（Data/memes.json）里这个梗的亲友关系。
static func _relations(meme: String) -> Dictionary:
	if _rel_cache.is_empty():
		for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json")):
			_rel_cache[str(m.id)] = m.get("relations", {}) if m.get("relations") is Dictionary else {}
	return _rel_cache.get(meme, {})


## 把 text 里 name 的某一个字换成形近字（找不到 name 就换 text 里第一个汉字）。
static func typo(text: String, name: String, rng: RandomNumberGenerator) -> String:
	var idx := text.find(name) if name != "" else -1
	var span := name.length() if idx >= 0 else text.length()
	var base := idx if idx >= 0 else 0
	# 先挑出能改的字（标点、破折号不算），再随机一个：牛来、耄耋的报名几乎全是「——」「！」，乱试几次常常一个字都没改
	var ok := []
	for i in range(base, base + span):
		if not text[i] in "。，、？！…—「」 （）～~!?.,":
			ok.append(i)
	if ok.is_empty() and idx >= 0:                    # 名字那几个字都改不了：在整句里找
		for i in text.length():
			if not text[i] in "。，、？！…—「」 （）～~!?.,":
				ok.append(i)
	if not ok.is_empty():
		var i: int = ok[rng.randi() % ok.size()]
		var ch := text[i]
		var rep: String = LOOKALIKE.get(ch, FILLER[rng.randi() % FILLER.length()])
		if rep == ch:
			rep = FILLER[(FILLER.find(ch) + 1) % FILLER.length()]
		return text.substr(0, i) + rep + text.substr(i + 1)
	return text


# ---------------------------------------------------------------------------
# 申请单
# ---------------------------------------------------------------------------

## 名单里别人请假条上的某一栏（和 mine 不一样的），校园版的签名、班级用。
static func _other_value(gen: VisitorGen, key: String, mine: String, rng: RandomNumberGenerator) -> String:
	var pool := []
	for r: Dictionary in gen.roster:
		var s := str(r.get("form", {}).get(key, ""))
		if s != "" and s != mine and not s in pool:
			pool.append(s)
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else mine


static func _form(op: String, v: Dictionary, gen: VisitorGen) -> void:
	var rng := gen.rng
	var f: Dictionary = v.form
	var other: Dictionary = gen.other_entry(v)
	match op:
		"name_typo":
			f.name = typo(str(f.name), str(f.name), rng)
		"name_other":
			f.name = str(other.get("form", {}).get("name", f.name))
		"date":
			var wd := gen.wrong_date(gen.true_date(v))
			f.date = "%d.%02d" % [wd.x, wd.y]
		"date_near":
			var near := gen.near_date(gen.true_date(v))
			f.date = "%d.%02d" % [near.x, near.y]
		"kind":
			f.kind = gen.other_kind(str(f.kind))
		"fix_wrong":                             # 附条更正了时间，可改后的还是错的（真身的附条更正后是对的，见 VisitorGen.EXCUSES）
			var wd := gen.wrong_date(gen.true_date(v))
			f.date = "%d.%02d" % [wd.x, wd.y]
			f["date_struck"] = true
			var near := gen.near_date(gen.true_date(v))
			f["slip"] = ["附条：", "时间填错了，", "应为 %d.%02d。" % [near.x, near.y], "（已盖更正章）"]
		"slip_hot":                              # 附条说体温偏高（这一条同时让测出来的体温偏低：理由对不上）
			if f.has("slip"):                    # 已经有一张（更正时间的）：补一句
				f.slip.append("另：跑来的，体温偏高。")
			else:
				f["slip"] = ["附条：", "一路跑过来的，", "体温可能偏高。"]
		"photo_mirror":
			f["photo_mirror"] = true
		"photo_hue":
			f["photo_hue"] = rng.randf_range(0.18, 0.35) * (1.0 if rng.randf() < 0.5 else -1.0)
		"photo_none":
			f["photo_none"] = true
		"photo_other":
			f["photo_other"] = str(other.get("idle", ""))
		"from_other":
			f["from"] = str(other.get("form", {}).get("from", f.get("from", "")))
		"name_blank":
			f.name = ""
		"name_suffix":
			f.name = str(f.name) + "2"
		"two_names":                                # 两个梗的名字各取两个字拼起来
			f.name = str(other.get("form", {}).get("name", "？？")).left(2) + str(f.name).right(2)
		"date_future":
			f.date = "%d.%02d" % [gen.true_date(v).x + 1, rng.randi_range(1, 12)]
		"date_invalid":
			f.date = "%d.%d" % [gen.true_date(v).x, rng.randi_range(13, 15)]
		"date_blank":
			f.date = ""
		"kind_blank":
			f.kind = ""
		"unit_blank":
			f["unit"] = ""
		"from_blank":
			f["from"] = ""
		"from_vague":
			f["from"] = "网上"
		"plead":
			f["note"] = ["进校事由：", "求求你", "放我进去。"]
		"note_blank":
			f["note"] = ["进校事由：", "", ""]
		"sign_other":                               # 校园版：班主任签名是别班老师的
			f["sign"] = _other_value(gen, "sign", str(f.get("sign", "")), rng)
		"sign_blank":
			f["sign"] = ""
		"cls_other":                                # 校园版：请假条上的班级不对
			f["cls"] = _other_value(gen, "cls", str(f.get("cls", "")), rng)
