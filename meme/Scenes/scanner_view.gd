class_name ScannerView
extends ToolPage

## 情绪扫描仪的检测页（第 5 天解锁，第二页点搁板上的扫描仪打开）。
## 左边：镜像的监控画面（电极夹在它身上）。右边：吐出来的纸带，红线是实时的情绪波形，一直往左走；
## 下面读数窗写着读出来的情绪，再下面是档案里写的情绪（数值页那一行），当场对照。
## 读数：真身和档案一样（两种情绪的比例上下差两三个点）；假货看 visitor.emo（Shared/anomaly.gd）：
##   other 别的梗的情绪 / flat 平直线、读不出 / human 人的情绪（尴尬、想下班……）/ want 渴望被归档 /
##   off 情绪对、比例差 d 个点 / panic 波形一阵阵冒尖，冒尖时读数跳成「慌张」
## 读出来的结果记在 visitor.emo_read，同一位再打开读数不变（真身的抖动也不变）。

const PAPER := Rect2(210, 44, 256, 92)
const PAPER_COL := Color8(238, 234, 222)
const GRID := Color8(222, 216, 202)
const WAVE := Color8(206, 72, 90)
const WAVE2 := Color8(110, 132, 196)
const PANIC_EVERY := 2.6
const PANIC_LEN := 0.5
const HUMAN := [[["尴尬", 70], ["想下班", 30]], [["紧张", 60], ["心虚", 40]], [["困", 80], ["饿", 20]], [["无聊", 100]]]

var _paper: Control
var _reading: Label
var _t := 0.0
var _read: Array = []
var _mode := ""
var _amp := 1.0
var _freq := 1.0


func _build() -> void:
	mark_used("scanner")
	var v := visitor()
	_mirror_view(Rect2(18, 22, 176, 154))
	_label("电极夹在它身上", Vector2(18, 182), DIM)
	_label("情绪扫描仪", Vector2(PAPER.position.x, 22), INK)
	_paper = Control.new()
	_paper.position = PAPER.position
	_paper.size = PAPER.size
	_paper.mouse_filter = Control.MOUSE_FILTER_STOP     # 点纸带不算放下
	_paper.draw.connect(_draw_paper)
	_root.add_child(_paper)
	var lcd := ColorRect.new()
	lcd.color = Color8(20, 34, 26)
	lcd.position = Vector2(PAPER.position.x, 144)
	lcd.size = Vector2(PAPER.size.x, 40)
	lcd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(lcd)
	_reading = _label("", Vector2(PAPER.position.x + 8, 148), LCD, 14, PAPER.size.x - 16)
	if v.is_empty():
		_mode = "flat"
		_reading.text = "走廊里没人。"
	else:
		_mode = str(v.get("emo", {}).get("mode", ""))
		_read = _reading_of(v)
		var base: Array = v.get("emo_base", [])
		_label("档案情绪：" + (_fmt(base) if not base.is_empty() else "？"), Vector2(PAPER.position.x, 192), INK, 14, PAPER.size.x)
		# 真身的比例本来就会上下抖两三个点（_reading_of），玩家看到差 1% 就封、封错了（反馈 2026-10-16）：写明尺度
		_label("真身会差两三个点，差十几个才算不对", Vector2(PAPER.position.x, 212), DIM, 14, PAPER.size.x)
		var top := 0
		for e: Array in _read:
			top = maxi(top, int(e[1]))
		_amp = 0.35 + 0.65 * clampf((top if top >= 0 else 60) / 100.0, 0.0, 1.0)
		_freq = 0.8 + float(hash(_fmt(_read)) % 100) / 80.0
		_show_reading(false)
	_put_down()


func _process(d: float) -> void:
	super(d)
	_t += d
	var tick := int(_t * 24.0)                     # 走纸一秒 24 格就够顺：纸一帧要画上千个小方块，别每帧都重画
	if _paper != null and tick != _paper_tick:
		_paper_tick = tick
		_paper.queue_redraw()
	if _mode == "panic" and not _read.is_empty():
		_show_reading(_panicking(_t))


var _paper_tick := -1
var _shown_panic := -1    # 读数窗现在是不是慌张的样子（-1 还没显示过）：颜色只在切换时改


## 读出来的情绪（第一次读的时候算好记在 visitor.emo_read 里）。
func _reading_of(v: Dictionary) -> Array:
	if v.has("emo_read"):
		return v.emo_read
	var base: Array = v.get("emo_base", []).duplicate(true)
	var em: Dictionary = v.get("emo", {})
	var out := base
	match str(em.get("mode", "")):
		"other":
			var others := gen.memes.filter(func(m: Dictionary) -> bool:
				return m.id != v.meme and not gen.emotions_of(m).is_empty() and not str(gen.emotions_of(m)[0][0]).begins_with("？"))
			if not others.is_empty():
				out = gen.emotions_of(others[gen.rng.randi() % others.size()])
		"human":
			out = HUMAN[gen.rng.randi() % HUMAN.size()].duplicate(true)
		"want":
			out = [["渴望被归档", 100]]
		"flat":
			out = []
		"off":
			var dd := roundi(float(em.get("d", 40)))
			if out.size() >= 2 and int(out[0][1]) >= 0:
				var a := clampi(int(out[0][1]) + (dd if int(out[0][1]) < 50 else -dd), 1, 99)
				out[1][1] = maxi(0, int(out[1][1]) + int(out[0][1]) - a)
				out[0][1] = a
			elif not out.is_empty() and int(out[0][1]) >= 0:
				out[0][1] = clampi(int(out[0][1]) - dd, 1, 99)
		_:                                              # 真身（还有 panic 平时的读数）：比例抖两三个点
			if out.size() >= 2 and int(out[0][1]) >= 0 and int(out[1][1]) >= 0:
				var j := gen.rng.randi_range(-3, 3)
				var a := clampi(int(out[0][1]) + j, 0, 100)
				out[1][1] = maxi(0, int(out[1][1]) - (a - int(out[0][1])))
				out[0][1] = a
	v["emo_read"] = out
	return out


func _show_reading(panic: bool) -> void:
	var text: String = ("慌张 %d%%" % (80 + int(_t * 7.0) % 15)) if panic else (_fmt(_read) if not _read.is_empty() else "—— 读不出情绪 ——")
	if _reading.text != text:
		_reading.text = text
	if int(panic) != _shown_panic:                 # 改主题色会让 Label 重新排版：只在慌张 / 平静切换时改
		_shown_panic = int(panic)
		_reading.add_theme_color_override("font_color", Color8(240, 120, 120) if panic else LCD)


## [["憋", 97], ["凶", 3]] → 「憋 97% · 凶 3%」；没有比例的只写名字。
static func _fmt(list: Array) -> String:
	var parts := []
	for e: Array in list:
		parts.append(str(e[0]) + ((" %d%%" % int(e[1])) if int(e[1]) >= 0 else ""))
	return " · ".join(parts)


func _panicking(tt: float) -> bool:
	return fposmod(tt, PANIC_EVERY) < PANIC_LEN


## 纸带上 tt 时刻的波形高度（-1～1）。
func _wave(tt: float) -> float:
	if _mode == "flat":
		return sin(tt * 37.0) * 0.03
	var y := _amp * (sin(tt * 3.1 * _freq) * 0.6 + sin(tt * 7.3 * _freq + 1.3) * 0.3 + sin(tt * 13.0) * 0.08)
	if _mode == "panic" and _panicking(tt):
		y = (1.0 if int(tt * 40.0) % 2 == 0 else -1.0) * 0.95
	return clampf(y, -1.0, 1.0)


## 纸带按像素画（作者：波也要像素画）：一切都落在整像素上，纸每走一格就是整整 1 像素；
## 波形每一列一个像素，相邻两列之间竖着连上（尖峰是一整根竖条，不是斜的细线）。
func _draw_paper() -> void:
	var w := int(PAPER.size.x)
	var h := int(PAPER.size.y)
	var moved := int(_t * 24.0)                          # 纸一共走了几像素
	_px(0, 0, w, h, PAPER_COL)
	_px(0, 0, w, 1, Color8(248, 245, 236))               # 上沿受光
	_px(0, h - 2, w, 2, Color8(218, 212, 196))           # 下沿背光
	for x in range(-(moved % 12), w, 12):                 # 竖格线跟着纸走
		if x >= 0:
			_px(x, 4, 1, h - 8, GRID)
	for x in range(-(moved % 6) + 3, w, 6):               # 格子中间的小点
		if x >= 0:
			for y in range(10, h - 8, 12):
				_px(x, y, 1, 1, GRID)
	for y in [int(h * 0.25), int(h * 0.75)]:
		_px(0, y, w, 1, GRID)
	_px(0, int(h * 0.5), w, 1, Color8(212, 204, 188))    # 中线深一点
	for x in range(-(moved % 8) + 2, w, 8):               # 两边的走纸孔
		if x >= 0:
			_px(x, 1, 2, 2, Color8(206, 198, 182))
			_px(x, h - 5, 2, 2, Color8(206, 198, 182))
	var mid := int(h * 0.5)
	var amp := h * 0.42
	var prev := -1
	var prev2 := -1
	for x in w:
		var tt := float(moved - (w - 1 - x)) / 24.0       # 最右边是现在，往左是刚才
		var y := clampi(mid - roundi(_wave(tt) * amp), 3, h - 4)
		var y2 := clampi(mid + 14 - roundi(sin(tt * 1.7) * 4.0 * (0.2 if _mode == "flat" else 1.0)), 3, h - 4)
		var top := y if prev < 0 else mini(prev, y)
		var bot := y if prev < 0 else maxi(prev, y)
		_px(x, top, 1, bot - top + 1, WAVE)
		_px(x, bot + 1, 1, 1, Color(WAVE, 0.3))           # 墨洇开一点
		var t2 := y2 if prev2 < 0 else mini(prev2, y2)
		var b2 := y2 if prev2 < 0 else maxi(prev2, y2)
		_px(x, t2, 1, b2 - t2 + 1, Color(WAVE2, 0.65))
		prev = y
		prev2 = y2
	_px(w - 2, 0, 1, prev - 1, Color8(168, 166, 180))    # 笔杆
	_px(w - 3, prev - 1, 3, 3, Color8(150, 40, 56))      # 笔尖
	_px(w - 3, prev - 1, 1, 1, Color8(206, 92, 104))


func _px(x: int, y: int, w: int, h: int, c: Color) -> void:
	if w > 0 and h > 0:
		_paper.draw_rect(Rect2(x, y, w, h), c)
