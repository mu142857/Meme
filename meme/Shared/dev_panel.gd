class_name DevPanel
extends CanvasLayer

## 开发者模式（照《不散》的 DevPanel）：平时藏着，F8 开关；Mac 键盘不按 Fn 的 F8 是播放/暂停，
## 所以 Cmd+Shift+8（Mac 以外 Ctrl+Shift+8）或者按住 8 一秒也行；手机上在开始菜单连点版本号 40 下（TitleMenu）。
## 键盘这几个开关平时都没用（作者 2026-10-13：太明显了）：要先快速打一遍 mumu（每个字母间隔不超过 UNLOCK_GAP 秒），
## 打的时候没有任何反馈；打过以后，这次开着游戏期间 F8 这些才管用（_unlocked 是静态的，重载场景也记得）。
## 开关记在 Game.dev（重载场景也还在）。开了就直接算关注了作者（作者自己关注不了自己，B 站上测不了关注门槛后面的内容）。
## 打开后画面右边（档案电脑那半边，不挡监控屏和下面的问话选项、归档/封存键）一块半透明黑底，直接把答案摊开：
##   现在   监控里这一位是谁、真身还是伪人、该归档还是该封存；伪人身上每个破绽的名字、类别、在哪查，
##          再加上具体改了什么（拿 roster.json 里的真身资料逐项对：哪句回答、申请单哪一栏、读数、单元、声音）。
##   刚判完 这一晚判过的最后一位，同样摊开（放走了才发现不对，就看这里）。
##   更早   这一晚更早判过的，只写对错和真假，挤在一行。
## 画面、动作、说话节奏这类破绽只写破绽名（参数看了也没用）；文字上的差别（回答、申请单、读数类型、单元、声音）逐条列出。
## 顶上一排小键：「+假证件」这些一点就加一次今晚的道具（马上生效，不用等明晚），「清警告」把警告归零。
## 开着的时候硬币一直补到 DEV_COINS，商店随便买；关掉以后硬币回到打开前的数（开着时挣的、花的都不算）。
## 面板除了那排键都不挡点击（MOUSE_FILTER_IGNORE），开着照样能玩。网页发布版里也有（作者要在 B 站上测）。
## 调试截图加 --dev 一开始就打开。
## 用法：Main 里 add_child(DevPanel.new())，它从父节点（Main）拿 feed 和 night。

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const FONT_SIZE := 14       # PixelFont 原生 14 号，别的号会糊
const PAD := Vector2(4, 2)
const WIDTH := 208.0        # 监控屏外框右边到画面右边
const TEXT_COLOR := Color(0.78, 0.78, 0.8)
const TOGGLE_KEY := KEY_F8
const HOLD_TIME := 1.0
const REFRESH := 0.25              # 开着的时候多久重写一次字
const MAX_LINES_PER_DIFF := 2      # 「每句回答都改了」这种只列前几句

const DEV_COINS := 9999
const KEY_COLOR := Color(0.55, 0.85, 1.0)

## 打开开发者模式之前有几枚硬币（-1 = 没开）；静态的，重载场景也记得。
static var _coins_before := -1
## 快速打过 mumu 了：F8 这些开关才管用。
static var _unlocked := false
const UNLOCK_WORD := "mumu"
const UNLOCK_GAP := 0.6             # 两个字母之间最多隔几秒
var _typed := ""
var _typed_at := 0.0

const FORM_FIELDS := {"name": "名字", "date": "时间", "kind": "类型", "from": "来历", "unit": "单元"}

var _main: Node
var _gen: VisitorGen
var _panel: PanelContainer
var _label: RichTextLabel
var _t := 0.0
var _held_8 := -1.0


func _ready() -> void:
	layer = 200   # 设置（160）、字卡（150）都在它下面
	_main = get_parent()
	if "--dev" in OS.get_cmdline_user_args():   # 调试截图时直接打开
		Game.set_dev(true)
	_gen = VisitorGen.new()

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.88)
	bg.content_margin_left = PAD.x
	bg.content_margin_right = PAD.x
	bg.content_margin_top = PAD.y
	bg.content_margin_bottom = PAD.y
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", bg)
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # 贴着右边，按字数往下长
	_panel.custom_minimum_size.x = WIDTH
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = Game.dev
	add_child(_panel)

	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY   # 中文没有空格，按字断
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("normal_font", FONT)
	_label.add_theme_font_override("bold_font", FONT)
	_label.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	_label.add_theme_font_size_override("bold_font_size", FONT_SIZE)
	_label.add_theme_color_override("default_color", TEXT_COLOR)
	_label.add_theme_constant_override("line_separation", 1)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(rows)
	rows.add_child(_build_keys())
	rows.add_child(_label)
	Game.dev_changed.connect(_on_dev_changed)
	if Game.dev:
		_on_dev_changed()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	if key.pressed and not _unlocked and not Game.dev:   # 还没解锁：只听有没有快速打出 mumu，别的键都不管（也不吃掉）
		_listen_unlock(key)
		return
	var is_8 := key.keycode == KEY_8 or key.physical_keycode == KEY_8 or key.keycode == KEY_KP_8
	var combo := is_8 and key.shift_pressed and key.is_command_or_control_pressed()
	if key.pressed and (key.keycode == TOGGLE_KEY or combo):
		_held_8 = -1.0
		_toggle()
		get_viewport().set_input_as_handled()
	elif is_8:
		_held_8 = 0.0 if key.pressed and key.get_modifiers_mask() == 0 else -1.0


func _process(delta: float) -> void:
	if _held_8 >= 0.0:
		_held_8 += delta
		if _held_8 >= HOLD_TIME:
			_held_8 = -1.0
			_toggle()
	if not Game.dev:
		return
	if Game.coins < DEV_COINS:
		Game.coins = DEV_COINS
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		_refresh()


## 记下刚打的字母；隔太久就从头算。打出 mumu 就悄悄解锁，没有任何反馈。
func _listen_unlock(key: InputEventKey) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var ch := char(key.unicode).to_lower() if key.unicode > 0 else ""
	if ch.is_empty():
		return
	if now - _typed_at > UNLOCK_GAP:
		_typed = ""
	_typed_at = now
	_typed = (_typed + ch).right(UNLOCK_WORD.length())
	if _typed == UNLOCK_WORD:
		_unlocked = true
		_typed = ""


func _toggle() -> void:
	Game.set_dev(not Game.dev)


func _on_dev_changed() -> void:
	_panel.visible = Game.dev
	if Game.dev and _coins_before < 0:
		_coins_before = Game.coins
		Game.coins = DEV_COINS
	elif not Game.dev and _coins_before >= 0:
		Game.coins = _coins_before
		_coins_before = -1
	if Game.dev:
		_refresh()


# ---------------------------------------------------------------------------
# 道具键
# ---------------------------------------------------------------------------

## 每样一晚用的道具一个「+名字」键（Game.SHOP 里不是收藏品、也不是撤销警告的），再加一个「清警告」。
func _build_keys() -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it: Dictionary in Game.SHOP:
		if it.get("keep", false) or it.id == "unwarn":
			continue
		row.add_child(_key("+" + str(it.name), _give.bind(str(it.id))))
	row.add_child(_key("清警告", func() -> void: Game.warnings = 0))
	return row


func _key(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	for c in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(c, KEY_COLOR)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, none)
	b.pressed.connect(func() -> void:
		on_press.call()
		_refresh())
	return b


## 今晚多一次这个道具，马上生效。
func _give(id: String) -> void:
	Game.buffs[id] = int(Game.buffs.get(id, 0)) + 1


# ---------------------------------------------------------------------------
# 写字
# ---------------------------------------------------------------------------

func _refresh() -> void:
	var lines := ["[color=#ffd866]开发者[/color] 第%d晚 警告%d/%d" % [Game.night, Game.warnings, Game.MAX_WARNINGS]]
	var have := []
	for it: Dictionary in Game.SHOP:
		if int(Game.buffs.get(it.id, 0)) > 0:
			have.append("%s×%d" % [it.name, int(Game.buffs[it.id])])
	if not have.is_empty():
		lines.append("今晚道具：" + " ".join(have))
	var feed: CctvFeed = _main.get("feed")
	var night: Night = _main.get("night")
	var v: Dictionary = feed.visitor if feed != null else {}
	var records: Array = night._records if night != null else []

	if v.is_empty():
		lines.append("现在：没人")
	else:
		lines.append_array(_explain("现在", v))

	if not records.is_empty():
		var last: Dictionary = records.back()
		var shown_v: Dictionary = last.get("v", {})
		if shown_v != v:                         # 还在画面里的（封存动画里）上面已经写过了
			var head := "刚判完%s%s" % [_mark(last), "封存" if last.sealed else "放行"]
			if shown_v.is_empty():
				lines.append(head + "：" + EndCard._record_line(last))
			else:
				lines.append_array(_explain(head, shown_v))
		if records.size() > 1:
			var older := []
			for i in records.size() - 1:
				var r: Dictionary = records[i]
				older.append("%s%s%s" % [_mark(r), r.label, "（真）" if not r.fake else "（假）"])
			lines.append("更早：" + " ".join(older))
	_label.text = "\n".join(lines)


func _mark(r: Dictionary) -> String:
	return "[color=#7ee08a]【对】[/color]" if r.right else "[color=#ff6b6b]【错】[/color]"


## 一位来访者的谜底：标题行 + 每个破绽一行 + 具体改了什么。
func _explain(head: String, v: Dictionary) -> Array:
	var out := []
	var label := str(v.get("label", v.get("meme", "？")))
	var base := _base_of(v)
	if v.get("always_pass", false) or str(v.get("meme", "")) == "mumu":
		out.append("%s：%s [color=#7ee08a]永远通过[/color]" % [head, label])
		return out
	var diffs := _diffs(v, base)
	var fake: bool = v.get("fake", false) or str(v.get("id", "")).ends_with("_fake")
	if not fake:
		out.append("%s：%s [color=#7ee08a]真身→归档[/color]" % [head, label])
		if not diffs.is_empty():                 # 真身不该有差别；有的话是数据或生成出了问题
			out.append("[color=#ff6b6b]可是和档案对不上：[/color]")
			for d: String in diffs:
				out.append("  " + d)
		return out
	out.append("%s：%s [color=#ff6b6b]伪人→封存[/color]" % [head, label])
	var tells: Array = v.get("tells", [])
	if tells.is_empty():
		out.append("·（教学关手写的假货，看下面）")
	for id: String in tells:
		var a := _gen.find(id)
		out.append("· [color=#ffd866]%s[/color]  查：%s" % [str(a.get("name", id)), str(a.get("check", "？"))])
	for d: String in diffs:
		out.append("  " + d)
	return out


func _base_of(v: Dictionary) -> Dictionary:
	for r: Dictionary in _gen.roster:
		if r.meme == v.get("meme", ""):
			return r
	return {}


## 跟 roster.json 里的真身逐项对，返回「哪里不一样」的中文行。
func _diffs(v: Dictionary, base: Dictionary) -> Array:
	var out := []
	if base.is_empty():
		return out
	# 回答
	var ans: Dictionary = v.get("answers", {})
	var base_ans: Dictionary = base.get("answers", {})
	var changed := []
	for q: String in base_ans:
		if str(ans.get(q, "")) != str(base_ans[q]):
			changed.append("问「%s」%s→[color=#ff9e64]%s[/color]" % [q, base_ans[q], ans.get(q, "（不答）")])
	for i in mini(changed.size(), MAX_LINES_PER_DIFF):
		out.append(changed[i])
	if changed.size() > MAX_LINES_PER_DIFF:
		out.append("……另 %d 句同理" % (changed.size() - MAX_LINES_PER_DIFF))
	# 申请单
	var f: Dictionary = v.get("form", {})
	var bf: Dictionary = base.get("form", {})
	for k: String in FORM_FIELDS:
		if str(f.get(k, "")) != str(bf.get(k, "")):
			out.append("申请单%s：%s→[color=#ff9e64]%s[/color]" % [FORM_FIELDS[k], bf.get(k, ""), _or_blank(f.get(k, ""))])
	if f.get("note", []) != bf.get("note", []):
		out.append("申请单事由 写的：[color=#ff9e64]%s[/color]" % "".join(f.get("note", [])))
	if f.get("photo_mirror", false):
		out.append("申请单照片 左右镜像了")
	if f.has("photo_hue"):
		out.append("申请单照片 颜色偏了")
	if f.get("photo_none", false):
		out.append("申请单照片 没贴")
	if f.has("photo_other"):
		out.append("申请单照片 贴的是别人：" + str(f.photo_other).get_file())
	# 读数、单元
	if v.has("kind_override"):
		out.append("识别读数类型：[color=#ff9e64]%s[/color]（档案：%s）" % [v.kind_override, _gen.true_kind(v)])
	if v.has("unit_override"):
		out.append("走进了[color=#ff9e64]%s[/color]单元（该去%s）" % [v.unit_override, _gen.true_unit(v)])
	if v.has("cam_backdrop_unit"):
		out.append("画面是[color=#ff9e64]%s[/color]单元的走廊（该是%s）" % [v.cam_backdrop_unit, _gen.true_unit(v)])
	# 声音
	if str(v.get("voice", "")) != str(base.get("voice", "")):
		out.append("声音不是它的：%s（档案：%s）" % [str(v.get("voice", "")).get_file(), str(base.get("voice", "")).get_file()])
	return out


func _or_blank(s) -> String:
	return "（空着）" if str(s) == "" else str(s)

