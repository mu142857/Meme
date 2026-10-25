class_name PhoneView
extends ToolPage

## 电话的检测页（第 7 天解锁，第二页点电话打开）：打给来访者档案里的亲友，问问本尊在哪。
## 左边：转盘电话特写（美术 06_电话 的 phone_closeup_*，整组往左挪了 OFFSET）。拨号时听筒拿起来、转盘一格一格转。
## 右边：电话本 = 这位来访者档案里的亲友（VisitorGen.contacts_of：名字 + 关系；「（忙音）」「（已注销）」本来就打不通）。
## 点一个名字 → 拨号 → 嘟—— → 那头说话（一行一行打出来）→「挂断」。
## 真身：亲友说它出门了、去档案馆了；档案写着打不通的，真身打过去就是打不通。
## 校园版：同学的电话本最后一个是班主任（Shared/school.gd 的 teacher_line）：先报自己教什么科，
## 再说这个学生今晚该在干什么、是不是请假 / 转学 / 住院了。
## 假货看 visitor.call（Shared/anomaly.gd）：home 本尊就在亲友旁边 / stranger 亲友不认识它 /
##   answered 打不通的号码有人接了 / date 亲友说的走红时间和档案对不上 / since 亲友说好久没见过它了。
## 发现「本尊在家」拿成就 phone_home。

const ART := "res://Art/phone/"
const OFFSET := Vector2(-80, 0)
const LINE_W := 172.0

## 真身的亲友接电话说的话（"亲友 id>来访者 id"）；没写的用 _real_line 的通用说法。
const REAL := {}

var _handset: TextureRect
var _wheel: TextureRect
var _lines: Label
var _hang: Button
var _buttons: Array = []
var _busy := false
var _call_id := 0


func _build() -> void:
	var v := visitor()
	var cord := _tex("phone_closeup_cord", Vector2.ZERO)
	cord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex("phone_closeup_body", Vector2(135, 62))
	_tex("phone_closeup_plate", Vector2(202, 129))
	_wheel = _tex("phone_closeup_wheel", Vector2(202, 129))
	_wheel.pivot_offset = _wheel.texture.get_size() * 0.5
	_tex("phone_closeup_card", Vector2(227, 154))
	_handset = _tex("phone_closeup_handset", Vector2(135, 62))
	_handset.pivot_offset = Vector2(105, 30)

	_label("电话本", Vector2(PANEL_X, 22), INK)
	var contacts: Array = v.get("contacts", [])
	if v.is_empty():
		_label("校门口没人，打给谁？", Vector2(PANEL_X, 46), DIM)
	elif contacts.is_empty():
		_label("%s的学生卡上没有能打的电话。" % _who(v), Vector2(PANEL_X, 46), DIM, 14, LINE_W)
	else:
		_label("来访者：%s" % _who(v), Vector2(PANEL_X, 42), DIM)
		var y := 62.0
		for c: Dictionary in contacts:
			var title := str(c.name) + (("（%s）" % c.rel) if str(c.get("rel", "")) != "" else "")
			var b := _text_button("→ " + title, Vector2(PANEL_X, y), func() -> void: _dial(c), INK, LCD)
			_buttons.append(b)
			y += 18.0
	_lines = _label("", Vector2(PANEL_X, 130), INK, 14, LINE_W)
	_hang = _text_button("挂断", Vector2(PANEL_X, 214), _hang_up)
	_hang.visible = false
	_put_down()


func _tex(name: String, at: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ART + name + ".png")
	t.position = at + OFFSET
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_STOP              # 点在电话上不算放下
	_root.add_child(t)
	return t


func _who(v: Dictionary) -> String:
	return str(v.get("label", gen.true_name(v)))


# ---------------------------------------------------------------------------
# 打电话
# ---------------------------------------------------------------------------

func _dial(c: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	_call_id += 1
	var id := _call_id
	mark_used("phone")
	for b: Button in _buttons:
		b.disabled = true
	_lines.text = "拨号中……"
	_lines.add_theme_color_override("font_color", DIM)
	var tw := create_tween()                                 # 拿起听筒
	tw.tween_property(_handset, "position:y", _handset.position.y - 5, 0.18)
	tw.parallel().tween_property(_handset, "rotation", -0.04, 0.18)
	for i in 4:                                              # 转盘一格一格转回去
		var turn := create_tween()
		turn.tween_property(_wheel, "rotation", 0.9 + 0.5 * (i % 3), 0.16)
		turn.tween_property(_wheel, "rotation", 0.0, 0.3)
		Sfx.play(self, &"dial")
		await turn.finished
		if id != _call_id:
			return
	_hang.visible = true
	var answer := _answer(c, visitor())
	var rings := 2 if answer.size() > 0 and not str(answer[0]).begins_with("嘟") else 0
	for i in rings:
		_lines.text = "嘟——"
		Sfx.play(self, &"ring")
		await get_tree().create_timer(1.1).timeout
		if id != _call_id:
			return
	_lines.add_theme_color_override("font_color", INK)
	_lines.text = ""
	for line: String in answer:
		for ch in line:
			_lines.text += ch
			await get_tree().create_timer(0.045).timeout
			if id != _call_id:
				return
		_lines.text += "\n"
		await get_tree().create_timer(0.35).timeout
		if id != _call_id:
			return
	if str(visitor().get("call", {}).get("mode", "")) == "home" and not c.get("dead", false) and not c.get("teacher", false):
		Achievements.unlock("phone_home")


## 那头说什么（一行一行）。
func _answer(c: Dictionary, v: Dictionary) -> Array:
	var name := str(gen.meme_of(v).get("name", _who(v)))
	var mode := str(v.get("call", {}).get("mode", ""))
	if c.get("teacher", false):                             # 校园版：班主任（先报自己教什么，再说这个学生今晚该在哪，Shared/school.gd）
		return School.teacher_line(v, gen)
	if c.get("dept", false):                                # 工作人员：部门领导
		return School.dept_line(v, c, gen)
	if c.get("dead", false):
		if mode == "answered":
			return ["喂？", "……我就是%s本人啊。" % name, "你打这个号干嘛？"]
		if str(c.name).contains("忙音"):
			return ["嘟——嘟——嘟——", "（忙音，一直打不通）"]
		return ["您拨打的号码已注销。"]
	match mode:
		"home":
			var extra := "（那头传来一声：我在这儿呢！）"
			return ["%s？" % name, "它就在我旁边啊，", "刚还跟我说话呢。", extra]
		"stranger":
			return ["%s？谁啊？" % name, "不认识。你打错了吧。"]
		"date":
			var d := gen.true_date(v)
			var wrong := d.x - gen.rng.randi_range(2, 4)
			if v.has("call_year"):
				wrong = int(v.call_year)
			v["call_year"] = wrong
			return ["%s啊，认识。" % name, "它%d年就来这儿了，" % wrong, "你们学生卡上没写？"]
		"since":
			return ["%s？" % name, "好几年没见过它了。", "它最近还好吗？"]
	var key := "%s>%s" % [str(c.get("id", "")), str(v.meme)]
	if REAL.has(key):
		return REAL[key]
	return _real_line(name, c)


func _real_line(name: String, c: Dictionary) -> Array:
	if not c.has("id"):                                      # 「那位商家」这种不是梗的
		return ["喂？对，%s刚走，" % name, "说先去趟学校。"]
	return ["%s？刚出门。" % name, "说要去学校一趟。"]


func _hang_up() -> void:
	_call_id += 1
	_busy = false
	_hang.visible = false
	_lines.text = ""
	Sfx.play(self, &"hangup")
	for b: Button in _buttons:
		b.disabled = false
	var tw := create_tween()
	tw.tween_property(_handset, "position:y", 62.0 + OFFSET.y, 0.15)
	tw.parallel().tween_property(_handset, "rotation", 0.0, 0.15)


func _closing() -> void:
	_call_id += 1
