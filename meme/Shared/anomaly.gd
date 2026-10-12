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
##   swap   → 换细节：roster 里的 swaps 是换好的整套图（比如 14 酱的十字架项链换成骷髅头），idle、talk 按 map 换掉
## 改外貌的怪异所有梗都能用（作者 2026-10-12 定）；颜色类要原图有颜色（needs colorful，roster 标了 mono 的不出）。

const Q_NAME := "报上名来。"
const Q_QUOTE := "报上名来。"   # 名字和代表台词合并成一个问题了（2026-10-11 作者定），台词类怪异也改这一句
const Q_DATE := "你是哪年哪月火的？"
const Q_FROM := "你从哪来？"
const Q_UNIT := "你要去哪？"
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
			"friends":                           # 档案里有能打通的亲友（电话用）
				if not v.get("contacts", []).any(func(c: Dictionary) -> bool: return not c.get("dead", false)):
					return false
			"dead_line":                         # 档案亲友里有一个本来就打不通的（（忙音）、（已注销））
				if not v.get("contacts", []).any(func(c: Dictionary) -> bool: return c.get("dead", false)):
					return false
			"emo_pct":                           # 档案情绪带百分比（「比例差得远」才看得出来）
				if not v.get("emo_base", []).any(func(e: Array) -> bool: return int(e[1]) >= 0):
					return false
			"friend_q":                          # 有「你认识 ×× 吗？」这个问题
				if not v.get("answers", {}).keys().any(func(q: String) -> bool: return q.begins_with("你认识")):
					return false
			"spoken_quote":                      # 代表台词是一句话（不是「（动作）」）才能改它的字
				if str(v.get("answers", {}).get(Q_QUOTE, "（")).begins_with("（"):
					return false
			"asym":                              # 镜像这类：本身左右对称的角色看不出来，不出
				if not v.get("asym", false):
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
	v["swap_name"] = str(s.name)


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
			ans[Q_DATE] = "%d 年 %d 月。" % [rng.randi_range(2019, 2025), rng.randi_range(1, 12)]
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
				ans[q] = "作为一个梗，" + str(ans[q])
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


## 把 text 里 name 的某一个字换成形近字（找不到 name 就换 text 里第一个汉字）。
static func typo(text: String, name: String, rng: RandomNumberGenerator) -> String:
	var idx := text.find(name) if name != "" else -1
	var span := name.length() if idx >= 0 else text.length()
	var base := idx if idx >= 0 else 0
	for tries in 8:
		var i := base + rng.randi_range(0, maxi(0, span - 1))
		var ch := text[i]
		if ch in "。，、？！…—「」 ":
			continue
		var rep: String = LOOKALIKE.get(ch, FILLER[rng.randi() % FILLER.length()])
		return text.substr(0, i) + rep + text.substr(i + 1)
	return text


# ---------------------------------------------------------------------------
# 申请单
# ---------------------------------------------------------------------------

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
			f.date = "%d.%02d" % [rng.randi_range(2019, 2025), rng.randi_range(1, 12)]
		"date_near":
			var near := gen.near_date(gen.true_date(v))
			f.date = "%d.%02d" % [near.x, near.y]
		"kind":
			f.kind = gen.other_kind(str(f.kind))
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
			f["note"] = ["申请事由：", "求求你", "放我进去。"]
		"note_blank":
			f["note"] = ["申请事由：", "", ""]
