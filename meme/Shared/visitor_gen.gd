class_name VisitorGen
extends RefCounted

## 生成一位来访者：从 Data/roster.json 里一个梗的真身资料出发，真的原样给，假的挑 1～3 个破绽改掉。
## 破绽分几类，各有一句「露馅在哪」（判错以后告诉玩家）：
##   画面  左右反了 / 颜色偏了 / 太对称 / 身上有污渍 / 眼睛发红 / 眼睛是黑洞 / 眼睛太大 / 嘴没了 / 换成了冒牌的样子
##   声音  声音尖了或闷了（变调）/ 换成了别人的声音
##   读数  识别类型对不上
##   问话  走红时间答错
##   申请单 走红时间写错 / 识别类型写错 / 前往单元写错
##   单元  问「你要去哪？」说错单元 / 走错单元（监控里是别的单元的走廊）。
##         申请单、回答、走廊这三处单元不会同时出错，至少留一处对的（设计草案 5.7）。
## 画面破绽有的要知道眼睛、嘴在哪（roster 的 points），没标的图就不出这几种。
## 难度：第几晚越往后，假货的破绽越少、越不明显（第一晚 2～3 个，后面 1 个）。

const KINDS := ["人类", "画中人", "动物", "画中兽", "实体"]   # 见 设计/角色设定.md「类型」
const UNIT_TELLS := ["form_unit", "answer_unit", "wrong_unit"]
const TELLS := {
	"mirror": "左右反了",
	"hue": "颜色不对",
	"symmetric": "左右完全对称，太完美了",
	"stain": "身上有来路不明的污渍",
	"eye_glow": "眼睛在发红光",
	"eye_hollow": "眼睛是两个黑洞",
	"eye_big": "眼睛比档案里的大",
	"mouth_gone": "嘴不见了",
	"fake_pose": "长得不对，是冒牌的",
	"pitch": "声音的音调不对",
	"fake_voice": "声音是别人的",
	"kind": "识别类型和档案对不上",
	"answer_date": "回答的走红时间不对",
	"form_date": "申请单上的走红时间不对",
	"form_kind": "申请单上的类型不对",
	"form_unit": "申请单上的前往单元不对",
	"answer_unit": "说要去的单元不对",
	"wrong_unit": "走错了单元",
}

var roster: Array = []
var memes: Array = []
var rng := RandomNumberGenerator.new()


func _init() -> void:
	roster = JSON.parse_string(FileAccess.get_file_as_string("res://Data/roster.json"))
	memes = JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json"))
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
	var v := base.duplicate(true)
	v["fake"] = fake
	v["tells"] = []
	v["fx"] = {}
	v["pitch"] = 1.0
	if not fake:
		return v
	var options := ["mirror", "hue", "symmetric", "stain", "pitch", "kind", "answer_date", "form_date", "form_kind"] + UNIT_TELLS
	var pts: Dictionary = v.get("points", {}).get(v.idle, {})
	if pts.has("eyes"):
		options += ["eye_glow", "eye_hollow", "eye_big"]
	if pts.has("mouth"):
		options.append("mouth_gone")
	if v.has("fake_pose"):
		options += ["fake_pose", "fake_pose"]          # 有现成的冒牌货，多给点机会
	if v.has("fake_voice"):
		options += ["fake_voice", "fake_voice"]
	if str(v.voice) == "":
		options.erase("pitch")
	var n := 3 if night_no <= 1 else (2 if night_no <= 3 else 1)
	n = rng.randi_range(maxi(1, n - 1), n)
	options.shuffle()
	var picked := []
	for t: String in options:
		if picked.size() >= n:
			break
		if t in picked:
			continue
		if t == "mirror" and "symmetric" in picked or t == "symmetric" and "mirror" in picked:
			continue
		if t in UNIT_TELLS and UNIT_TELLS.filter(func(u: String) -> bool: return u in picked).size() >= 2:
			continue
		picked.append(t)
	for t: String in picked:
		_apply(v, t)
	v["tells"] = picked
	return v


## 指定破绽造一个假货（测试场景看效果用）。
func make_with(base: Dictionary, tells: Array) -> Dictionary:
	var v := base.duplicate(true)
	v["fake"] = true
	v["fx"] = {}
	v["pitch"] = 1.0
	for t: String in tells:
		_apply(v, t)
	v["tells"] = tells
	return v


func _apply(v: Dictionary, t: String) -> void:
	match t:
		"mirror": v.fx["mirror"] = true
		"hue": v.fx["hue_shift"] = rng.randf_range(0.12, 0.3) * (1 if rng.randf() < 0.5 else -1)
		"symmetric": v.fx["symmetric"] = 1.0
		"stain": v.fx["stain"] = rng.randf_range(0.5, 1.0)
		"eye_glow": v.fx["eye_glow"] = 1.0
		"eye_hollow": v.fx["eye_hollow"] = 1.0
		"eye_big": v.fx["eye_big"] = 0.8
		"mouth_gone": v.fx["mouth_gone"] = 1.0
		"fake_pose":
			v.idle = v.fake_pose
			v.talk = [v.fake_pose]
			v.erase("loop")
		"pitch": v.pitch = 0.78 if rng.randf() < 0.5 else 1.3
		"fake_voice": v.voice = v.fake_voice
		"kind":
			var others := KINDS.filter(func(k: String) -> bool: return k != v.form.kind)
			v["kind_override"] = others[rng.randi() % others.size()]
		"answer_date":
			var q := "你是哪年哪月火的？"
			if v.answers.has(q):
				v.answers[q] = "%d 年 %d 月。" % [rng.randi_range(2019, 2025), rng.randi_range(1, 12)]
		"form_date":
			v.form.date = "%d.%02d" % [rng.randi_range(2019, 2025), rng.randi_range(1, 12)]
		"form_kind":
			var others := KINDS.filter(func(k: String) -> bool: return k != v.form.kind)
			v.form.kind = others[rng.randi() % others.size()]
		"form_unit":
			v.form.unit = _other_unit(v.form.unit)
		"answer_unit":
			# 话还是它的腔调，只把单元字母换掉
			var q := "你要去哪？"
			if v.answers.has(q):
				v.answers[q] = str(v.answers[q]).replace(_true_unit(v), _other_unit(_true_unit(v)))
		"wrong_unit":
			v["unit_override"] = _other_unit(_true_unit(v))


## 它本该去的单元：档案类型对应的单元。
func _true_unit(v: Dictionary) -> String:
	for m: Dictionary in memes:
		if m.id == v.meme:
			return Game.unit_of(str(m.get("kind", "")))
	return "A"


func _other_unit(u: String) -> String:
	var others := Array(Game.UNITS.values()).filter(func(x: String) -> bool: return x != u)
	return others[rng.randi() % others.size()]


static func describe(v: Dictionary) -> String:
	var parts := []
	for t: String in v.get("tells", []):
		parts.append(TELLS.get(t, t))
	return "、".join(parts)
