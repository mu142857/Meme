class_name Weather
extends RefCounted

## 天气（校园版）：每天开班先定今天的天气，来访者照着天气穿戴，快讯第一条写今天的天气。
##   晴、阴：没人打伞
##   小雨、大雨：正常的人打着伞（雨衣、拉起帽子以后有图再分）；少数没打伞的，问「怎么没打伞？」说得出理由
## 天气类怪异（Data/anomalies.json 里带 weather 的）：
##   no_reason      下雨天没打伞，问起来说不出像样的理由
##   sunny_umbrella 大晴天打着伞，问起来答非所问
## 画面（雨丝、地面变暗、伞）在 Scenes/cctv_feed.gd 的 set_weather / _place_umbrella；雨声在 Shared/room_tone.gd。

const SUNNY := "晴"
const CLOUDY := "阴"
const RAIN := "小雨"
const HEAVY := "大雨"
const CLEAR_NIGHTS := 2          # 头两天都是晴天：先学会别的
const RAIN_CHANCE := 0.35
const HEAVY_SHARE := 0.3         # 下雨的日子里，大雨占多少
const CLOUDY_CHANCE := 0.25
const NO_UMBRELLA := 0.25        # 下雨天正常的人没打伞（有理由）的机会

const Q_RAIN := "怎么没打伞？"
const Q_SUN := "大晴天怎么打着伞？"

## 正常的人没打伞的理由（问起来说的）；NOTES 是同一条写在申请单上的（一一对应，最多 9 个字，一行横线就这么长；排不下的挪到附条，Scenes/closeup.gd 的 _note_rows）。
## 没打伞的真身画面上是干的（没换下雨版），所以不能说「有帽子，拉起来就行」，跟画面对不上。
## 作者 2026-10-24：「档案要写为什么不打伞，要不然天气系统就没意义了」——真身纸上写了、问起来对得上；
## 假货（no_reason）纸上没写，问起来也答不上。
const REASONS := [
	"伞借给同桌了，他住得远。",
	"出门的时候还没下，走到半路才下的。",
	"我家就在马路对面，跑两步就到了。",
	"伞落在教室了，所以才回来拿啊。",
	"早上我妈塞我书包里了……啊，书包也忘带了。",
	"雨不大，懒得打。",
	"伞被风吹翻了，扔了。",
]
const NOTES := [
	"没打伞：伞借同桌了",
	"没打伞：出门时没下",
	"没打伞：家就在对面",
	"没打伞：伞落教室了",
	"没打伞：书包忘带了",
	"没打伞：雨不大",
	"没打伞：伞被吹坏了",
]
const COOL_NOTE := "没打伞：打伞不酷"          # 嘉豪

## 假货没打伞时的回答：答不上来、答非所问
const FAKE_REASONS := [
	"雨？什么雨？",
	"伞……是什么？",
	"我喜欢水落在脸上的感觉。很凉。很好。",
	"雨不会落在我身上。",
	"我是从雨里走出来的。",
	"打伞的话，就看不清你们了。",
	"……（抬头看着雨，一直不说话）",
]

## 假货大晴天打伞时的回答
const SUN_REASONS := [
	"要下雨了。马上。",
	"太阳会看见我。",
	"今天在下雨啊，你那边没下吗？",
	"……（把伞压低，挡住脸）",
	"伞是借的，要还的。",
]

static var today := SUNNY


## 定今天的天气。
static func roll(night: int, rng: RandomNumberGenerator) -> String:
	if night <= CLEAR_NIGHTS:
		return SUNNY
	var r := rng.randf()
	if r < RAIN_CHANCE:
		return HEAVY if rng.randf() < HEAVY_SHARE else RAIN
	if r < RAIN_CHANCE + CLOUDY_CHANCE:
		return CLOUDY
	return SUNNY


static func raining() -> bool:
	return today == RAIN or today == HEAVY


## 快讯第一条。
static func bulletin() -> String:
	if raining():
		return "今日天气：%s。下雨天进校门的人都会打伞；没打伞的，申请单上要写明理由，问问对不对得上。" % today
	return "今日天气：%s。" % today


## 天气类怪异今天能不能出。
static func fits(kind: String) -> bool:
	match kind:
		"no_reason":
			return raining()
		"sunny_umbrella":
			return today == SUNNY
	return false


## 正常的穿戴：下雨打伞；少数没打伞，问起来说得出理由。真身假货都先这样穿，假货的天气怪异再改（Anomaly.apply）。
## 有下雨版立绘的（同学、工作人员，roster 里 rain_art）：打伞时直接换成那张（伞、雨衣、拉起帽子都算），不叠通用的伞；
## rain_gear「淋湿」的（嘉豪）不打伞，换成淋湿的那张，问起来说打伞不酷。
static func dress(v: Dictionary, rng: RandomNumberGenerator) -> void:
	v["umbrella"] = false
	v["umbrella_art"] = false
	v.erase("rain_note")
	v.get("answers", {}).erase(Q_RAIN)
	v.get("answers", {}).erase(Q_SUN)
	if not v.has("dry_idle"):
		v["dry_idle"] = v.idle
	if not raining():
		return
	if v.has("rain_lines"):                        # 特殊人物：下雨就穿下雨版，问起来说自己的台词（高小星「淋雨，爽啊！」）
		_wear_rain_art(v)
		var ls: Array = v.rain_lines
		v.answers[Q_RAIN] = str(ls[rng.randi() % ls.size()])
		return
	if not v.has("rain_art"):                       # 梗角色没有下雨版：不打伞（叠一把通用的伞像飘在头上，一看就是假的）
		if v.has("people"):                         # 同学、工作人员还没有下雨版（Codex 没画完，快讯点名硬来的）：没打伞，说得出正常理由
			_no_umbrella(v, rng)
			return
		v.answers[Q_RAIN] = ["……梗是淋不湿的。", "雨落在梗身上，会自己滑走。", "我在网上，网上不下雨。"][rng.randi() % 3]
		return
	if str(v.get("rain_gear", "")) == "淋湿":
		_wear_rain_art(v)
		v.answers[Q_RAIN] = ["打伞？不酷。", "淋点雨怎么了，帅就行。", "伞会挡住我的发型。"][rng.randi() % 3]
		v["rain_note"] = COOL_NOTE
		return
	if rng.randf() < NO_UMBRELLA:
		_no_umbrella(v, rng)
	else:
		v["umbrella"] = true
		if v.has("rain_art"):
			_wear_rain_art(v)


## 真身没打伞：问起来的理由和申请单上写的是同一条。
static func _no_umbrella(v: Dictionary, rng: RandomNumberGenerator) -> void:
	var i := rng.randi() % REASONS.size()
	v.answers[Q_RAIN] = REASONS[i]
	v["rain_note"] = NOTES[i]


## 申请单第三行写上没打伞的理由（VisitorGen.night 最后调：进校事由、怪异都改完了再写）。第三行已经有字的（怪异「求求你放我进去」）不动。
static func write_note(v: Dictionary) -> void:
	if not v.has("rain_note") or not v.has("form") or v.get("umbrella", false):
		return
	var note: Array = v.form.get("note", [])
	while note.size() < 3:
		note.append("")
	if str(note[2]) == "":
		note[2] = str(v.rain_note)
	v.form["note"] = note


static func _wear_rain_art(v: Dictionary) -> void:
	if not v.has("rain_art"):
		return
	v.idle = str(v.rain_art)
	v.talk = [str(v.rain_art)]
	v["umbrella_art"] = true


static func _dry(v: Dictionary) -> void:
	if v.has("dry_idle"):
		var dry: String = v.get("swap_map", {}).get(str(v.dry_idle), str(v.dry_idle))   # 已经换过细节（校服颜色）的照换
		v.idle = dry
		v.talk = [dry]
	v["umbrella_art"] = false


## 天气类怪异（Anomaly.apply 调）。
static func apply(kind: String, v: Dictionary, rng: RandomNumberGenerator) -> void:
	match kind:
		"no_reason":
			v["umbrella"] = false
			v.erase("rain_note")                    # 纸上没写为什么没打伞（真身没打伞都写了），问起来也答不上
			_dry(v)
			v.answers[Q_RAIN] = FAKE_REASONS[rng.randi() % FAKE_REASONS.size()]
		"sunny_umbrella":
			v["umbrella"] = true
			if str(v.get("rain_gear", "")) in ["撑伞", "黑伞"]:   # 下雨版本来就是撑伞的那张：直接用
				_wear_rain_art(v)
			v.answers[Q_SUN] = SUN_REASONS[rng.randi() % SUN_REASONS.size()]
