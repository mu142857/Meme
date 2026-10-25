class_name Closeup
extends CanvasLayer

## 特写：点了某样东西以后，周围压暗（16,12,22，0 → 75%，0.3 秒），中间出一张大图。点哪里都关掉。
## 申请单：show_form(数据)；一张纸：show_paper(标题, 几条)；软木板上的便利贴：show_note；拍立得：show_photo；分区对照表：show_units(Data/units.json)。抽屉的托盘垫在后面，申请单按 2 倍放大（像素画整数倍放大才不糊）。
## 申请单上每一格只写值、不写栏名，顺序和档案的五个字段一样：名字、走红时间、识别类型、来自哪里；
## 下面三行写申请事由；左下角（章的左边）写前往哪个单元。照片框里放来访者平时的样子（梗图保持高清）。
## 第 140 层：盖在切页箭头和便利贴上，在设置菜单下面。

signal closed

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const INK := Color8(96, 84, 120)
const SCALE := 2
## 申请单上的位置（原图 78×96 的坐标，美术/_工具/drawer.py 画的）
const HEADER := Rect2(5, 5, 68, 10)
const PHOTO := Rect2(5, 19, 26, 32)
const FIELD_X := 35
const FIELD_LINES := [23, 31, 39, 47]
const NOTE_LINES := [58, 66, 74]
const UNIT_LINE := 86

var is_open := false
var _opened_at := 0             # 刚打开的一小会儿不认「点一下关掉」：双击打开时第二下不会把它立刻关掉
var _root: Control
var _dim: Control
var _form: Control


func _ready() -> void:
	layer = 140
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	_dim = CampusBg.make(CampusBg.DESK)             # 请假条摊在木桌上看（原来是前作的深紫）
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_click_close)
	_root.add_child(_dim)


## 申请单的托盘和纸：第一次打开时载，之后一直留着（每位来访者都要开，关上就被放掉的话每次都得现载，手机上卡一下）。
var _form_tex := {}


func _keep(path: String) -> Texture2D:
	if not _form_tex.has(path):
		_form_tex[path] = load(path)
	return _form_tex[path]


## 打开申请单。f：{name, date, kind, from, unit, note: [三行], photo: 贴图路径}
## 假货的申请单可能：photo_none（没贴照片）、photo_other（贴的是别的梗）、photo_mirror（照片左右反了）。
func show_form(f: Dictionary) -> void:
	if _form != null:
		_form.queue_free()
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_STOP
	_form.gui_input.connect(_click_close)
	_root.add_child(_form)
	var tray := TextureRect.new()
	tray.texture = _keep("res://Art/drawer/drawer_closeup_tray.png")
	tray.position = Vector2(108, 73)
	tray.modulate = Color(0.6, 0.6, 0.7)
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(tray)
	var paper := TextureRect.new()
	paper.texture = _keep("res://Art/drawer/prop_application_form.png")
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(paper)
	paper.size = paper.texture.get_size() * SCALE
	paper.position = ((Vector2(480, 270) - paper.size) * 0.5).floor()
	var at := paper.position
	_text("出入请假条", at + Vector2(HEADER.position.x * SCALE + 4, HEADER.position.y * SCALE + 3), INK)
	var photo := str(f.get("photo_other", f.get("photo", "")))
	if f.get("photo_none", false):          # 「没贴照片」
		photo = ""
	if photo != "":
		var ph := TextureRect.new()
		ph.texture = load(photo)
		ph.flip_h = bool(f.get("photo_mirror", false))
		if f.has("photo_hue"):                  # 「申请单照片颜色不对」：色相转一截
			var m := ShaderMaterial.new()
			m.shader = _hue_shader()
			m.set_shader_parameter("shift", float(f.photo_hue))
			ph.material = m
		ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE          # 先设这个，size 才压得住大图
		ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_form.add_child(ph)
		ph.position = at + PHOTO.position * SCALE + Vector2(2, 2)
		ph.size = PHOTO.size * SCALE - Vector2(4, 4)
	var vals := [f.get("name", ""), f.get("date", ""), f.get("kind", ""), f.get("from", "")]
	for i in vals.size():
		var l := _text(str(vals[i]), at + Vector2(FIELD_X * SCALE + 2, FIELD_LINES[i] * SCALE - 14), INK)
		if i == 1 and f.get("date_struck", false):    # 填错的时间划掉了，改在附条上
			var strike := ColorRect.new()
			strike.color = SLIP_RED
			strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strike.position = l.position + Vector2(-1, 8)
			strike.size = Vector2(FONT.get_string_size(str(vals[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 2, 2)
			_form.add_child(strike)
	var laid := _note_rows(f.get("note", []))
	for i in laid[0].size():
		_text(str(laid[0][i]), at + Vector2(5 * SCALE + 2, NOTE_LINES[i] * SCALE - 14), INK)
	# 校园版：最下面一行写班级（工作人员写职务），右下角粉框里是班主任的签名（红笔）；没签名的空着
	if str(f.get("cls", "")) != "":
		_text(_fit_cls(str(f.cls)), at + Vector2(5 * SCALE + 2, UNIT_LINE * SCALE - 14), INK)
	if f.has("sign") and str(f.sign) != "":       # 粉框就是签字栏：没签就空着
		var sl := _text(str(f.sign), at + Vector2(48 * SCALE, 77 * SCALE), SIGN_RED)
		sl.size.x = 24 * SCALE
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slip: Array = f.get("slip", [])
	if not laid[1].is_empty():                    # 纸上排不下的（没打伞的理由）写在附条上
		slip = (slip if not slip.is_empty() else ["附条："]) + laid[1]
	if not slip.is_empty():
		_slip(slip, at + Vector2(paper.size.x + 6, 22))
	if f.has("exam"):                             # 特殊日「月考」：请假条左边夹着准考证
		_exam_card(f.exam, at + Vector2(-4, 30))
	_pop_in()


## 进校事由那三行（玩家报「请假条字写外面了」：事由一整句、角色台词最长 20 个字，一行只放得下 9 个字）。
## 每条按字宽折行，不出纸上的横线；三行排不下，先把「进校事由：」和事由并成一段，还排不下就把最后一条（没打伞的理由）
## 挪到右边的附条上。返回 [纸上的几行, 挪到附条的几条]。
const REASON_W := 130.0                        # 横线从 5 到 71（×2），字从 12 起
const REASON_MAX := 140.0                      # 纸边：标点挤回上一行最多到这儿
const NO_LINE_START := "，。！？、；：）」』…"   # 这些不放行首：挤回上一行


func _note_rows(notes: Array) -> Array:
	var items: Array = notes.map(func(n: Variant) -> String: return str(n)).filter(func(t: String) -> bool: return t != "")
	for k in range(items.size(), 0, -1):
		var keep := items.slice(0, k)
		var rows := _wrap(keep)
		if rows.size() > NOTE_LINES.size() and keep.size() >= 2 and str(keep[0]).ends_with("："):
			rows = _wrap([str(keep[0]) + str(keep[1])] + keep.slice(2))
		if rows.size() <= NOTE_LINES.size() or k == 1:
			return [rows.slice(0, NOTE_LINES.size()), items.slice(k)]
	return [[], []]


func _wrap(items: Array) -> Array:
	var rows := []
	for t: String in items:
		var row := ""
		for ch in t:
			if row != "" and _w(row + ch) > REASON_W and (not ch in NO_LINE_START or _w(row + ch) > REASON_MAX):
				rows.append(row)
				row = ""
			row += ch
		rows.append(row)
	return rows


func _w(t: String) -> float:
	return FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x


## 班级那一行右边是签字的粉框：「高一(5)班 · 音乐社」「转校生 · 高一(3)班」放不下，只写带「班」的那段（学生卡上有全的）。
func _fit_cls(t: String) -> String:
	if _w(t) <= 80.0 or not " · " in t:
		return t
	for part in t.split(" · "):
		if "班" in part:
			return part
	return t.get_slice(" · ", 0)


## 月考准考证（Shared/special_day.gd）：浅黄卡片，上面一条「准考证」，左边照片，右边姓名、考号、考场、座位。右上角对齐 right_top。
const EXAM_PAPER := Color8(236, 226, 186)
const EXAM_BAND := Color8(178, 62, 56)


func _exam_card(e: Dictionary, right_top: Vector2) -> void:
	var card := Control.new()
	card.size = Vector2(156, 96)
	card.position = (right_top - Vector2(card.size.x, 0)).floor()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func() -> void:
		card.draw_rect(Rect2(Vector2.ZERO, card.size), EXAM_PAPER)
		card.draw_rect(Rect2(0, card.size.y - 3, card.size.x, 3), EXAM_PAPER.darkened(0.15))
		card.draw_rect(Rect2(0, 0, card.size.x, 18), EXAM_BAND)
		card.draw_rect(Rect2(5, 24, 40, 52), Color8(92, 150, 214)))      # 证件照蓝底
	_form.add_child(card)
	var head := _plain("木城一中 月考准考证")
	head.add_theme_color_override("font_color", Color8(246, 238, 220))
	head.position = Vector2(5, 0)
	card.add_child(head)
	if str(e.get("photo", "")) != "":
		var ph := TextureRect.new()
		ph.texture = load(str(e.photo))
		ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.position = Vector2(6, 25)
		ph.size = Vector2(38, 50)
		card.add_child(ph)
	var rows := ["姓名 " + str(e.get("name", "")), "考号 " + str(e.get("no", "")), "考场 " + str(e.get("room", "")).get_slice(" ", 0), "座位 %s 号" % str(e.get("seat", ""))]
	for i in rows.size():
		var l := _plain(rows[i])
		l.position = Vector2(50, 22 + i * 17)
		card.add_child(l)
	var clip := ColorRect.new()                      # 夹子：压在准考证右上角、伸到请假条上
	clip.color = SLIP_COLORS[1]
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = card.position + Vector2(card.size.x - 12, -2)
	clip.size = Vector2(22, 5)
	_form.add_child(clip)


## 申请单右边别着的附条（真身写明「看着不对」的理由；假货的附条可能作假）：浅蓝小纸条，上沿一条回形针色的夹子，一行一句。
const SLIP_RED := Color8(176, 72, 72)
const SIGN_RED := Color8(196, 46, 46)       # 请假条上班主任的红笔签名
const SLIP_COLORS := [Color8(206, 218, 230), Color8(150, 160, 178)]   # 纸、夹子


func _slip(lines: Array, pos: Vector2) -> void:
	var slip := PanelContainer.new()
	var pad := StyleBoxFlat.new()
	pad.bg_color = SLIP_COLORS[0]
	pad.border_color = SLIP_COLORS[0].darkened(0.12)
	pad.border_width_bottom = 3
	pad.content_margin_left = 6
	pad.content_margin_right = 6
	pad.content_margin_top = 8
	pad.content_margin_bottom = 6
	pad.anti_aliasing = false
	slip.add_theme_stylebox_override("panel", pad)
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.add_child(box)
	for t in lines:
		var l := _plain(str(t))
		if "更正章" in str(t):
			l.add_theme_color_override("font_color", SLIP_RED)
		box.add_child(l)
	_form.add_child(slip)
	slip.reset_size()
	slip.position = pos.floor()
	var clip := ColorRect.new()                      # 夹子：压在纸条上沿、往左伸到申请单上
	clip.color = SLIP_COLORS[1]
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = slip.position + Vector2(-10, -2)
	clip.size = Vector2(22, 5)
	_form.add_child(clip)


## 打开一张纸（馆规之类）：title 一行，下面 lines 一条一条，自动折行。纸是浅米色，下沿深一档，没有描边。
func show_paper(title: String, lines: Array) -> void:
	if _form != null:
		_form.queue_free()
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_STOP
	_form.gui_input.connect(_click_close)
	_root.add_child(_form)
	var paper := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color8(234, 230, 218)
	style.border_color = Color8(214, 208, 192)
	style.border_width_bottom = 4
	style.set_content_margin_all(10)
	style.anti_aliasing = false
	paper.add_theme_stylebox_override("panel", style)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	paper.add_child(box)
	var head := Label.new()
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", FONT)
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", INK)
	box.add_child(head)
	# 条数多了（超过 10 条）分成左右两栏，不然纸比屏幕还高
	var two := lines.size() > 10
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	box.add_child(cols)
	var col_boxes := []
	for c in (2 if two else 1):
		var cb := VBoxContainer.new()
		cb.add_theme_constant_override("separation", 3)
		cols.add_child(cb)
		col_boxes.append(cb)
	var half := ceili(lines.size() / 2.0)
	for i in lines.size():
		var l := Label.new()
		l.text = "%d. %s" % [i + 1, lines[i]]
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.custom_minimum_size.x = 206 if two else 344
		l.add_theme_font_override("font", FONT)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", INK)
		l.add_theme_constant_override("line_spacing", -2)
		col_boxes[1 if two and i >= half else 0].add_child(l)
	_form.add_child(paper)
	paper.reset_size()
	paper.position = ((Vector2(480, 270) - paper.get_combined_minimum_size()) * 0.5).floor()
	_pop_in()


## 软木板上的一张便利贴（馆规分好的一类）：放大成一张方纸，颜色跟板上那张一样。没有描边：
## 上沿一条深一档的粘胶带，右下角折起一角（折角深一档，外面那一角空着）。title 一行，下面 lines 一条一条编号，自动折行。
const NOTE_COLORS := {   # 纸面、粘胶带（从 Art/boards/prop_sticky_*.png 取的色）
	"yellow": [Color8(236, 214, 122), Color8(222, 196, 102)],
	"pink": [Color8(234, 178, 188), Color8(216, 154, 168)],
	"blue": [Color8(170, 196, 226), Color8(148, 174, 210)],
	"green": [Color8(188, 214, 160), Color8(166, 194, 138)],
}
const NOTE_W := 210.0
const NOTE_FOLD := 16.0


func show_note(title: String, lines: Array, color: String) -> void:
	_new_form()
	var c: Array = NOTE_COLORS.get(color, NOTE_COLORS.yellow)
	var note := PanelContainer.new()
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 12
	pad.content_margin_right = 12
	pad.content_margin_top = 16
	pad.content_margin_bottom = 14
	note.add_theme_stylebox_override("panel", pad)
	note.custom_minimum_size.x = NOTE_W
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.draw.connect(func() -> void:
		var s := note.size
		var f := NOTE_FOLD
		note.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y - f),
			Vector2(s.x - f, s.y), Vector2(0, s.y)]), c[0])
		note.draw_rect(Rect2(0, 0, s.x, 8), c[1])                                   # 粘胶带
		note.draw_colored_polygon(PackedVector2Array([Vector2(s.x, s.y - f), Vector2(s.x - f, s.y),
			Vector2(s.x - f, s.y - f)]), c[0].darkened(0.14)))                      # 折角
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(box)
	var head := _plain(title)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	for i in lines.size():
		var l := _plain("%d.%s" % [i + 1, lines[i]])
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.custom_minimum_size.x = NOTE_W - 24
		l.add_theme_constant_override("line_spacing", -2)
		box.add_child(l)
	_form.add_child(note)
	note.reset_size()
	note.position = ((Vector2(480, 270) - note.get_combined_minimum_size()) * 0.5).floor()
	_pop_in()


## 软木板上的一张拍立得：老员工拍的监控截图（那个单元的走廊 + 一位真梗，梗图保持高清），白边，下面两行手写的话。
## 全身像站在地上、脚下一团影子；下沿被切齐的（胸像）贴着照片底边。
const PHOTO_SIZE := Vector2(168, 147)     # 和监控画面一样的比例（242×212）


func show_photo(corridor: String, meme: String, caption: Array) -> void:
	_new_form()
	var frame := PanelContainer.new()
	var fs := _paper_style()
	fs.bg_color = Color8(246, 244, 238)
	fs.border_color = Color8(222, 218, 206)
	fs.set_content_margin_all(8)
	fs.content_margin_bottom = 10
	frame.add_theme_stylebox_override("panel", fs)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	var shot := Control.new()
	shot.custom_minimum_size = PHOTO_SIZE
	shot.clip_contents = true
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(shot)
	var bg := TextureRect.new()
	bg.texture = load(corridor)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.size = PHOTO_SIZE
	shot.add_child(bg)
	var tex: Texture2D = load(meme)
	var cut := _bottom_cut(tex)
	var floor_y := PHOTO_SIZE.y if cut else PHOTO_SIZE.y * 0.9
	var k := minf(PHOTO_SIZE.x * 0.8 / tex.get_width(), PHOTO_SIZE.y * (0.85 if cut else 0.66) / tex.get_height())
	var body_size := tex.get_size() * k
	if not cut:                                                 # 脚下的影子
		var shadow := Control.new()
		shadow.position = Vector2(PHOTO_SIZE.x * 0.5, floor_y)
		shadow.draw.connect(func() -> void:
			shadow.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.25))
			shadow.draw_circle(Vector2.ZERO, body_size.x * 0.42, Color(0.05, 0.06, 0.1, 0.4)))
		shot.add_child(shadow)
	var body := TextureRect.new()
	body.texture = tex
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_SCALE
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	body.size = body_size
	body.position = Vector2((PHOTO_SIZE.x - body_size.x) * 0.5, floor_y - body_size.y).floor()
	shot.add_child(body)
	var tint := ColorRect.new()                                 # 监控截图的冷绿、发旧
	tint.color = Color(0.32, 0.42, 0.4, 0.22)
	tint.size = PHOTO_SIZE
	shot.add_child(tint)
	for line: String in caption:
		var l := _plain(line)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	_form.add_child(frame)
	frame.reset_size()
	frame.position = ((Vector2(480, 270) - frame.get_combined_minimum_size()) * 0.5).floor()
	_pop_in()


# 图的下沿是不是被切齐的（最底下一排有四分之一以上不透明）。
static var _hue: Shader


## 转色相的小着色器（申请单照片偏色用）。
static func _hue_shader() -> Shader:
	if _hue == null:
		_hue = Shader.new()
		_hue.code = """shader_type canvas_item;
uniform float shift = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	vec3 k = vec3(0.57735);
	float a = shift * 6.2831853;
	c.rgb = c.rgb * cos(a) + cross(k, c.rgb) * sin(a) + k * dot(k, c.rgb) * (1.0 - cos(a));
	COLOR = c;
}"""
	return _hue


static var _cut_cache := {}     # 贴图 -> 底边切没切：网页上 get_image 要从显卡读回来，一张图只读一次


func _bottom_cut(tex: Texture2D) -> bool:
	if _cut_cache.has(tex):
		return _cut_cache[tex]
	var pre: Dictionary = CctvFeed.pre_edges().get(tex.resource_path, {})
	if pre.has("bottom2"):                          # 预先算好的（美术/_工具/预算图.gd）
		return bool(pre.bottom2)
	var img := tex.get_image()
	img.decompress()
	var n := 0
	var total := 0
	for x in range(0, img.get_width(), maxi(1, img.get_width() / 64)):
		total += 1
		if img.get_pixel(x, img.get_height() - 2).a > 0.2:
			n += 1
	_cut_cache[tex] = float(n) / total > 0.25
	return _cut_cache[tex]


func _new_form() -> void:
	if _form != null:
		_form.queue_free()
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_STOP
	_form.gui_input.connect(_click_close)
	_root.add_child(_form)


## 分区对照表（第二页夹子条上那张）：六个单元（A～E 加禁区 F）两列排，每格左边贴一张那个单元走廊的照片（监控截图，保持高清），
## 右边三行：单元和类型、是什么、走廊长什么样。d 见 Data/units.json。
func show_units(d: Dictionary) -> void:
	if _form != null:
		_form.queue_free()
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_STOP
	_form.gui_input.connect(_click_close)
	_root.add_child(_form)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", _paper_style())
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	paper.add_child(box)
	var head := _plain(str(d.title))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for u: Dictionary in d.units:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		var frame := PanelContainer.new()                         # 照片：白边
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color8(246, 244, 238)
		fs.set_content_margin_all(2)
		fs.anti_aliasing = false
		frame.add_theme_stylebox_override("panel", fs)
		var ph := TextureRect.new()
		ph.texture = load("res://Art/feed/feed_corridor_%s.png" % u.unit)
		ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ph.stretch_mode = TextureRect.STRETCH_SCALE
		ph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ph.custom_minimum_size = Vector2(56, 49)
		frame.add_child(ph)
		cell.add_child(frame)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 0)
		lines.add_child(_plain("%s单元：%s" % [u.unit, u.kind]))
		lines.add_child(_plain(str(u.what)))
		lines.add_child(_plain(str(u.corridor)))
		cell.add_child(lines)
		grid.add_child(cell)
	for line: String in d.get("footer", []):
		box.add_child(_plain(line))
	_form.add_child(paper)
	paper.reset_size()
	paper.position = ((Vector2(480, 270) - paper.get_combined_minimum_size()) * 0.5).floor()
	_pop_in()


## 校园版：今晚安排表。一行一个班，三列是高一、高二、高三。
func show_timetable(t: Dictionary) -> void:
	if _form != null:
		_form.queue_free()
	_form = Control.new()
	_form.mouse_filter = Control.MOUSE_FILTER_STOP
	_form.gui_input.connect(_click_close)
	_root.add_child(_form)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", _paper_style())
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	paper.add_child(box)
	var head := _plain("今晚安排表（第 %d 晚）" % Game.night)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 0)
	box.add_child(grid)
	for h: String in ["", "高一", "高二", "高三"]:
		grid.add_child(_plain(h))
	for i in 9:                                         # 9 班只有高三有
		grid.add_child(_plain("%d 班" % (i + 1)))
		for g: String in ["高一", "高二", "高三"]:
			var row: Array = t.get(g, [])
			grid.add_child(_plain(str(row[i]) if i < row.size() else "—"))
	for line: String in ["表上没写的活动，今晚就是没有。", "说回来干什么，要和自己班对得上。"]:
		box.add_child(_plain(line))
	_form.add_child(paper)
	paper.reset_size()
	paper.position = ((Vector2(480, 270) - paper.get_combined_minimum_size()) * 0.5).floor()
	_pop_in()


func _paper_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color8(234, 230, 218)
	style.border_color = Color8(214, 208, 192)
	style.border_width_bottom = 4
	style.set_content_margin_all(10)
	style.anti_aliasing = false
	return style


func _plain(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pop_in() -> void:
	Sfx.play(self, &"paper")
	is_open = true
	_opened_at = Time.get_ticks_msec()
	_root.visible = true
	_dim.modulate.a = 0.0
	_form.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_dim, "modulate:a", 0.75, 0.3)
	tw.tween_property(_form, "modulate:a", 1.0, 0.3)


func close() -> void:
	if not is_open:
		return
	is_open = false
	Sfx.play(self, &"paper_down")
	var tw := create_tween().set_parallel()
	tw.tween_property(_dim, "modulate:a", 0.0, 0.2)
	tw.tween_property(_form, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void: _root.visible = false)
	closed.emit()


func _click_close(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if Time.get_ticks_msec() - _opened_at < 350:
			return
		close()


# 字形顶边落在 glyph_top（Label 往上挪 2 像素，和档案电脑一样量过）。
func _text(s: String, glyph_top: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.position = glyph_top - Vector2(0, 2)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form.add_child(l)
	return l


## 第二页墙上的嘉豪签名照（小卖部收藏品）：一张白边相片，里面是高清的签名照（Art/shop/jiahao_photo.png，
## 校园伪人/美术/_工具/小卖部图标.py 用嘉豪的立绘拼的：教室后墙、人、金色签名）。
const PINUP_SIZE := Vector2(188, 229)


func show_pinup() -> void:
	_new_form()
	var frame := PanelContainer.new()
	var fs := _paper_style()
	fs.bg_color = Color8(246, 244, 238)
	fs.border_color = Color8(222, 218, 206)
	fs.set_content_margin_all(8)
	frame.add_theme_stylebox_override("panel", fs)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.texture = load("res://Art/shop/jiahao_photo.png")   # 用到才读（preload 会从开机起一直占着内存）
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.custom_minimum_size = PINUP_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(pic)
	_form.add_child(frame)
	frame.reset_size()
	frame.position = ((Vector2(480, 270) - frame.get_combined_minimum_size()) * 0.5).floor()
	_pop_in()
