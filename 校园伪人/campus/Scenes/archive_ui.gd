extends Control

## 档案电脑的界面：190×194，盖在档案电脑的屏幕上（画面上从 (280, 10) 开始）。
## 两页：
##   列表页  标题「档案检索」、搜索框（打字就筛，认汉字、全拼、首字母）、每页 8 条（缩略图 + 名字）、
##           底部「共 N 条」和三个键：「拼音」（点首字母筛）、「年级」（按年级、班级筛）、「清空」。
##           这三个键是给打不了字的人的（1.8：手机上键盘弹不出来、输入法打不出字，新手教程搜名字那步卡住）。
##   详情页  返回键 + 编号、照片、五个字段、三个分页（档案 / 备注 / 数值），内容区 4 行
## 「数值」页第三行是「声音样本：[ 播放 ]」，点一下放这个梗的标准声音（教学关靠它听出假笑声）。
## 「档案」页第四行是「亲友：」，后面跟一个或几个名字（用「、」隔开）。在馆里也有档案的名字是蓝字，
## 点哪个跳哪个（大笑奶龙 ↔ 原版奶龙，大狗叫 ↔ 叮咚鸡）；馆里没有的（牛妈妈、比比拉布）就是普通的字。
## 蓝字悬停会在上方弹一张预览卡（小照片 + 名字 + 一句关系），关系写在 relations 里，按对方 id 取。
## 永远通过的人（always_pass，木木）用浅青绿标出来：列表里整行染色、右边写「永远通过」，详情页名字和标题栏同色。
## 照片不公开的（hidden_photo，比如原版奶龙）只显示一个问号。
## 列表缩略图不用原图，缩成 12×12 的马赛克；条目超过 8 条时用滚轮、两头的箭头、拖滑块或点空槽翻页。
## 底图是 美术/_工具/page1.py 画的 archive_ui_list.png / archive_ui_detail.png，坐标在 Art/page1.json 的 archive_ui。
## 字一律用 14 号像素字；字形顶边要落在 glyph_top，所以 Label 往上挪 TEXT_SHIFT。

signal sample_played(id: String)
signal detail_opened(id: String)   # 打开了某一条的详情页（教学关用）
signal tab_changed(tab: int)

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const LIST_TEX: Texture2D = preload("res://Art/archive/archive_ui_list.png")
const DETAIL_TEX: Texture2D = preload("res://Art/archive/archive_ui_detail.png")
const ROW_TEX: Texture2D = preload("res://Art/archive/archive_ui_row_selected.png")
const NAVY := Color8(36, 72, 52)
const WHITE := Color8(238, 240, 242)
const DIM := Color8(118, 138, 124)
const LINK := Color8(52, 96, 176)     # 能点的亲友：蓝字，像网页链接
# 浅青绿：只给「永远通过」的人（always_pass，目前只有木木）。列表里整行染这个色，详情页名字和标题栏的标签也用它。
const MINT := Color8(150, 222, 206)
const MINT_ROW := Color8(172, 228, 214)
const MINT_EDGE := Color8(128, 196, 180)
const MINT_INK := Color8(36, 124, 108)
const PASS_TAG := "永远通过"
const THUMB := 12                      # 列表缩略图边长：缩成马赛克，和像素画一个味道
const TEXT_SHIFT := 2.0   # 量过：Label 往上挪 2 像素，字形顶边正好在 glyph_top
const ROWS := [35, 51, 67, 83, 99, 115, 131, 147]
const ROW_H := 16
const DRAG_START := 4.0     # 在行上按住拖多远才算拖列表（不算点开）
const PHOTO := Rect2(5, 20, 56, 73)
const FIELDS_X := 66
const FIELDS_TOP := [18, 33, 48, 63, 78]
const TABS := [[3, 63], [65, 125], [127, 186]]
const TAB_NAMES := ["档案", "备注", "数值"]
const TABS_Y := 99
const CONTENT_ROWS := [115, 131, 147, 163]
# 滚动条的槽（两个箭头中间）。底图里画死了一个滑块，这块区域每帧盖掉重画，滑块才能动。
const TRACK := Rect2(180, 42, 8, 114)
const TRACK_FILL := Color8(170, 178, 184)
const BEVEL_HI := Color8(204, 210, 214)
const BEVEL_LO := Color8(132, 142, 152)
const KNOB_FILL := Color8(176, 184, 190)
const KNOB_MIN := 12
const PREVIEW_PHOTO := 30          # 链接预览卡里的小照片边长
const PHOTO_BG := Color8(92, 150, 214)     # 照片底：证件照蓝（学生证上的那种，偏亮一点，和藏青校服分得开）。原来浅灰，和下面的浅色信息栏连成一片，照片发虚
const PHOTO_INK := Color8(196, 214, 238)   # 蓝底上的「暂无」「?」
# 照片的相纸白边（_photo_frame）：上沿、左沿受光，下沿、右沿背光，右下错开一点半透明的投影。不描深色边。
const PAPER := Color8(232, 230, 222)
const PAPER_HI := Color8(248, 246, 240)
const PAPER_LO := Color8(196, 192, 180)
# 列表页底下的小按键（照底图「检索」键取的色）和点开的面板
const BTN_FILL := Color8(177, 190, 176)
const BTN_HI := Color8(205, 214, 204)
const BTN_LO := Color8(132, 152, 132)
const PAD_FILL := Color8(196, 206, 194)
const PAD_RECT := Rect2(3, 33, 185, 134)     # 盖住列表和滚动条，不盖搜索框和底下那排键
const PAPER_SHADOW := Color(0.04, 0.14, 0.08, 0.35)
const ZOOM_PHOTO := Vector2(114, 151)      # 点照片放大：照片本身多大（详情页那张 52×69 的约 2.2 倍，比例一样）
const ZOOM_BORDER := 4
const ZOOM_CAPTION := 18                   # 白边下面写名字的那一条

var memes: Array = []
var current := -1          # 详情页打开的是第几条；-1 = 列表页
var tab := 0

var _bg: TextureRect
var _list: Control
var _detail: Control
var _search: LineEdit
var _rows: Array[Control] = []
var _count: Label
var _shown: Array = []     # 筛过的条目
var _scroll := 0           # 列表从第几条开始显示
var _hot := -1             # 鼠标停在第几行；滚动后高亮跟着这一行走
var _track: Control
var _drag := -1.0          # 拖滑块时，鼠标按在滑块顶边往下多少；-1 = 没在拖
var _row_press := -1.0     # 在某一行上按下时鼠标在列表里的 y；-1 = 没按着
var _row_scroll0 := 0      # 按下那一刻列表滚到哪
var _row_dragged := false  # 这一按已经拖起来了（松手就不算点开）
var _thumbs := {}          # id -> 马赛克缩略图
var _grade := ""           # 年级筛选："" = 全部，"一" "二" "三"，"其他"（老师、职工、校外的人）
var _class := 0            # 班级筛选：0 = 全部
var _pad: Control          # 「拼音」「年级」点开的面板，盖在列表上
var _pad_kind := ""        # 面板现在是哪个："letters" / "grade"
var _grade_btn: Control
var _py := {}              # 字 -> 拼音（Data/pinyin.json，Data/拼音.py 生成）
var _py_names := {}        # 名字 -> [全拼, 首字母]
var _buttons: Array[Control] = []   # 列表页底下的键和面板上的键（教学关放行用）
var _player: AudioStreamPlayer


func _ready() -> void:
	size = Vector2(190, 194)
	clip_contents = true
	memes = JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json"))
	var py = JSON.parse_string(FileAccess.get_file_as_string("res://Data/pinyin.json"))
	if py is Dictionary:
		_py = py
	_bg = TextureRect.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_player = AudioStreamPlayer.new()
	_player.bus = &"Sound"
	add_child(_player)
	_build_list()
	_build_detail()
	show_list()


# ---------------------------------------------------------------------------
# 列表页
# ---------------------------------------------------------------------------

func _build_list() -> void:
	_list = Control.new()
	_list.size = size
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list)
	_text(_list, "学生卡查询", Vector2(4, 1), WHITE)

	# 画出来的搜索框（放大镜到右边）比 LineEdit 大、还往下多出一截：点在这一圈上也算点了搜索框（手机上手指常常落在框的下半截）
	var box := Control.new()
	box.position = Vector2(3, 9)
	box.size = Vector2(150, 23)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	box.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			box.accept_event()
			_search.grab_focus()
			_search.edit())
	_list.add_child(box)

	_search = LineEdit.new()
	_search.position = Vector2(14, 9)
	_search.size = Vector2(134, 18)
	_search.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_search.placeholder_text = "输入姓名"
	_search.add_theme_font_override("font", FONT)
	_search.add_theme_font_size_override("font_size", 14)
	_search.add_theme_color_override("font_color", NAVY)
	_search.add_theme_color_override("font_placeholder_color", DIM)
	_search.add_theme_color_override("caret_color", NAVY)
	_search.add_theme_color_override("selection_color", Color(NAVY, 0.3))
	for s in [&"normal", &"focus", &"read_only"]:
		_search.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_search.text_changed.connect(func(_t: String) -> void:
		Sfx.play(self, &"key_type")
		_scroll = 0
		_fill_list())
	# 输入法候选框的位置：每次搜索框重画完，按画布像素报一次（光标处、框的下沿），候选框就出现在框正下方。
	# 1.2 以前这里用 get_screen_transform()，那是 480×270 的游戏坐标、没乘画面放大，候选框跑到左上角（线上玩家反馈 2026-10-24），
	# 要再乘 get_final_transform()（WebTextInput.canvas_point）。
	_search.draw.connect(_place_ime)
	_list.add_child(_search)
	WebTextInput.attach(_search, box)   # 网页上用网页壳的真输入框打字（手机弹键盘、电脑输入法都靠它）
	var go := _hit(_list, Rect2(155, 17, 32, 15), func() -> void: _fill_list())
	_text(go, "检索", Vector2(2, 1), NAVY)

	for i in ROWS.size():
		var row := Control.new()
		row.position = Vector2(4, ROWS[i])
		row.size = Vector2(172, ROW_H)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.gui_input.connect(_row_input.bind(i, row))
		_list.add_child(row)
		var mint := ColorRect.new()
		mint.name = "Mint"
		mint.size = Vector2(172, ROW_H)
		mint.color = MINT_ROW
		mint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mint)
		var edge := ColorRect.new()
		edge.position = Vector2(0, ROW_H - 1)
		edge.size = Vector2(172, 1)
		edge.color = MINT_EDGE
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mint.add_child(edge)
		var sel := TextureRect.new()
		sel.texture = ROW_TEX
		sel.visible = false
		sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sel.name = "Sel"
		row.add_child(sel)
		var thumb := TextureRect.new()
		thumb.name = "Thumb"
		thumb.position = Vector2(3, 2)
		thumb.size = Vector2(12, 12)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(thumb)
		var q := _text(row, "?", Vector2(6, 2), WHITE)
		q.name = "Q"
		var label := _text(row, "", Vector2(19, 2), NAVY)
		label.name = "Name"
		var tag := _text(row, PASS_TAG, Vector2(0, 2), MINT_INK)
		tag.name = "Tag"
		tag.size.x = 168
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.mouse_entered.connect(func() -> void:
			_hot = i
			_hover_row(i, true))
		row.mouse_exited.connect(func() -> void:
			if _hot == i:
				_hot = -1
			_hover_row(i, false))
		_rows.append(row)
	_count = _text(_list, "", Vector2(6, 174), NAVY)
	_button(_list, Rect2(66, 170, 34, 19), "拼音", _toggle_pad.bind("letters"))
	_grade_btn = _button(_list, Rect2(103, 170, 40, 19), "年级", _toggle_pad.bind("grade"))
	_button(_list, Rect2(146, 170, 34, 19), "清空", _clear_filters)
	var up := _hit(_list, Rect2(180, 34, 8, 8), _scroll_by.bind(-1))
	var down := _hit(_list, Rect2(180, 156, 8, 8), _scroll_by.bind(1))
	_track = Control.new()
	_track.position = TRACK.position
	_track.size = TRACK.size
	_track.draw.connect(_draw_track)
	_track.gui_input.connect(_track_input)
	_list.add_child(_track)
	# 滚轮在列表页哪儿都能用：空白处交给 _list，行、箭头、滚动条各自转过来
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.gui_input.connect(_wheel)
	for r in _rows:
		r.gui_input.connect(_wheel)
	up.gui_input.connect(_wheel)
	down.gui_input.connect(_wheel)


func show_list() -> void:
	current = -1
	if _player != null:
		_player.stop()
	_bg.texture = LIST_TEX
	_list.visible = true
	_detail.visible = false
	_close_zoom()
	_fill_list()


## 开机、每晚重启时回到首页（作者：不要停在上次打开的那一页）：清空搜索、滚回顶上、收起预览卡，显示列表。
func reset_home() -> void:
	_search.text = ""
	_search.release_focus()
	_grade = ""
	_class = 0
	_close_pad()
	_scroll = 0
	_hot = -1
	if _preview != null:
		_preview.visible = false
	show_list()


func _fill_list() -> void:
	var q := _search.text.strip_edges()
	_shown = memes.filter(func(m: Dictionary) -> bool:
		return _in_grade(m) and (q.is_empty() or q in str(m.name) or q in str(m.fields[0]) or _pinyin_hit(str(m.name), q)))
	_scroll = clampi(_scroll, 0, maxi(0, _shown.size() - _rows.size()))
	for i in _rows.size():
		var row := _rows[i]
		row.visible = _scroll + i < _shown.size()
		if not row.visible:
			continue
		var m: Dictionary = _shown[_scroll + i]
		(row.get_node("Name") as Label).text = m.name
		(row.get_node("Thumb") as TextureRect).texture = _thumb(m)
		row.get_node("Q").visible = m.get("hidden_photo", false)
		row.get_node("Mint").visible = m.get("always_pass", false)
		row.get_node("Tag").visible = m.get("always_pass", false)
		_hover_row(i, i == _hot)
	_count.text = "共 %d 条" % _shown.size()
	_track.queue_redraw()
	var gl := _grade_btn.get_node("L") as Label
	gl.text = "年级" if _grade == "" else ("其他" if _grade == "其他" else "高" + _grade + (str(_class) if _class > 0 else ""))
	_grade_btn.set_meta("on", _grade != "")
	_grade_btn.queue_redraw()


## 列表页上某个梗那一行在画面上的位置（教学关的聚光遮罩用）；不在列表页、没搜出来、滚出去了 → 空。
func row_rect_of(id: String) -> Rect2:
	if current >= 0 or not _list.visible or (_pad != null and _pad.visible):
		return Rect2()
	for i in _rows.size():
		var k := _scroll + i
		if k < _shown.size() and _shown[k].id == id and _rows[i].visible:
			return _rows[i].get_global_rect()
	return Rect2()


func _hover_row(i: int, on: bool) -> void:
	_rows[i].get_node("Sel").visible = on
	(_rows[i].get_node("Name") as Label).add_theme_color_override("font_color", WHITE if on else NAVY)
	(_rows[i].get_node("Tag") as Label).add_theme_color_override("font_color", MINT if on else MINT_INK)


func _open_row(i: int) -> void:
	if _scroll + i < _shown.size():
		Sfx.play(self, &"click")
		show_detail(memes.find(_shown[_scroll + i]))


## 行上的鼠标：松手才点开；按住上下拖超过 DRAG_START 像素就是拖列表（像手机那样，往上拖往下翻），松手不点开。
func _row_input(e: InputEvent, i: int, row: Control) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		row.accept_event()
		if mb.pressed:
			_row_press = row.position.y + mb.position.y
			_row_scroll0 = _scroll
			_row_dragged = false
		elif _row_press >= 0.0:
			_row_press = -1.0
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if not _row_dragged:
				_open_row(i)
		return
	var mm := e as InputEventMouseMotion
	if mm != null and _row_press >= 0.0:
		row.accept_event()
		var dy := row.position.y + mm.position.y - _row_press
		if not _row_dragged and absf(dy) > DRAG_START:
			_row_dragged = true
			row.mouse_default_cursor_shape = Control.CURSOR_DRAG
		if _row_dragged:
			var to := clampi(_row_scroll0 - roundi(dy / ROW_H), 0, _max_scroll())
			if to != _scroll:
				_scroll = to
				_fill_list()


func _scroll_by(d: int) -> void:
	_scroll += d
	_fill_list()


func _wheel(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_by(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)


func _max_scroll() -> int:
	return maxi(0, _shown.size() - _rows.size())


# 滑块在槽里的位置（槽的坐标）：长短按一页占全部的比例，最短 KNOB_MIN。
func _knob() -> Rect2:
	var n := maxi(1, _shown.size())
	var h := TRACK.size.y if _max_scroll() == 0 else maxf(KNOB_MIN, roundf(TRACK.size.y * _rows.size() / n))
	var top := 0.0 if _max_scroll() == 0 else roundf((TRACK.size.y - h) * _scroll / _max_scroll())
	return Rect2(0, top, TRACK.size.x, h)


# 照底图的画法：槽左暗右亮；滑块凸起，左上亮、右下暗，中间三道防滑纹。翻不动时不画滑块。
func _draw_track() -> void:
	var w := TRACK.size.x
	var h := TRACK.size.y
	_track.draw_rect(Rect2(0, 0, w, h), TRACK_FILL)
	_track.draw_rect(Rect2(0, 0, 1, h), BEVEL_LO)
	_track.draw_rect(Rect2(w - 1, 0, 1, h), BEVEL_HI)
	if _max_scroll() == 0:
		return
	var k := _knob()
	_track.draw_rect(k, KNOB_FILL)
	_track.draw_rect(Rect2(k.position.x, k.position.y, w - 1, 1), BEVEL_HI)
	_track.draw_rect(Rect2(k.position.x, k.position.y, 1, k.size.y - 1), BEVEL_HI)
	_track.draw_rect(Rect2(k.position.x, k.end.y - 1, w, 1), BEVEL_LO)
	_track.draw_rect(Rect2(k.end.x - 1, k.position.y, 1, k.size.y), BEVEL_LO)
	var mid := floorf(k.position.y + k.size.y / 2)
	for dy in [-2, 0, 2]:
		_track.draw_rect(Rect2(2, mid + dy, 4, 1), BEVEL_LO)


# 按住滑块拖；点滑块上下的空槽翻一页。
func _track_input(e: InputEvent) -> void:
	_wheel(e)
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if not mb.pressed:
			_drag = -1.0
		elif _max_scroll() > 0:
			var k := _knob()
			if k.has_point(mb.position):
				_drag = mb.position.y - k.position.y
			else:
				_scroll_by(-_rows.size() if mb.position.y < k.position.y else _rows.size())
		_track.accept_event()
	var mm := e as InputEventMouseMotion
	if mm != null and _drag >= 0.0:
		var span := TRACK.size.y - _knob().size.y
		if span > 0:
			_scroll = clampi(roundi((mm.position.y - _drag) / span * _max_scroll()), 0, _max_scroll())
			_fill_list()


# ---------------------------------------------------------------------------
# 不用打字也能搜（1.8）：底下「拼音」「年级」「清空」三个键
# 玩家反馈手机上点搜索框不弹键盘、电脑上输入法打不出字，新手教程搜名字那步就卡住了；
# 还有人说输进去的字删不掉。这三个键在哪儿都能用：点首字母筛、按年级班级筛、一键清空。
# ---------------------------------------------------------------------------

## 名字的 [全拼, 首字母]，小写、没空格（「郭嘉欣」→ ["guojiaxin", "gjx"]）。拼音表里没有的字（英文、数字）原样算进去。
func _pinyin_of(n: String) -> Array:
	if not _py_names.has(n):
		var full := ""
		var first := ""
		for c in n:
			var p := str(_py.get(c, c)).to_lower()
			full += p
			first += p.left(1)
		_py_names[n] = [full, first]
	return _py_names[n]


## 搜索框里打的是字母时按拼音搜：首字母或全拼从头对上就算（g、gj、gjx、guo、guojia），两个字母以上中间对上也算（jx、jiaxin）。
## 手机输入法组字中传过来的拼音带空格、分隔号（guo'jia），去掉；ü 打成 v 或 u 都行。
func _pinyin_hit(n: String, q: String) -> bool:
	var k := q.to_lower().replace(" ", "").replace("'", "").replace("’", "").replace("v", "u")
	if k.is_empty() or not _is_latin(k):
		return false
	var py := _pinyin_of(n)
	var full := str(py[0]).replace("v", "u")
	var first := str(py[1])
	return first.begins_with(k) or full.begins_with(k) or (k.length() >= 2 and (k in first or k in full))


func _is_latin(s: String) -> bool:
	for c in s:
		if c < "a" or c > "z":
			return false
	return true


## 名字的拼音首字母（大写），教学关的提示用：「郭嘉欣」→「G」。
func initial_of(n: String) -> String:
	return str(_pinyin_of(n)[1]).left(1).to_upper()


## 学生卡上的班级（档案第四栏，「高一(6)班」「转校生 · 高一(3)班」「高一(2)班 · 新生」）→ ["一", 6]；不是学生 → []。
func _grade_of(m: Dictionary) -> Array:
	var f := str(m.fields[3]) if m.fields.size() > 3 else ""
	var at := f.find("高")
	var close := f.find(")", at)
	if at < 0 or close < 0 or f.substr(at + 2, 1) != "(":
		return []
	var g := f.substr(at + 1, 1)
	var n := f.substr(at + 3, close - at - 3).to_int()
	if not g in ["一", "二", "三"] or n <= 0:
		return []
	return [g, n]


func _in_grade(m: Dictionary) -> bool:
	if _grade == "":
		return true
	var g := _grade_of(m)
	if _grade == "其他":
		return g.is_empty()
	return g.size() == 2 and g[0] == _grade and (_class == 0 or g[1] == _class)


## 一个凸起的小按键（照底图「检索」键：左上亮、右下暗），字居中。set_meta("on", true) 时是按下去的样子（藏青底白字）。
func _button(parent: Control, r: Rect2, label: String, action: Callable) -> Control:
	var c := _hit(parent, r, action)
	var l := _text(c, label, Vector2(0, floorf((r.size.y - 11) / 2)), NAVY)
	l.name = "L"
	l.size.x = r.size.x
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.draw.connect(func() -> void:
		var on: bool = c.get_meta("on", false)
		var w := c.size.x
		var h := c.size.y
		c.draw_rect(Rect2(0, 0, w, h), NAVY if on else BTN_FILL)
		c.draw_rect(Rect2(0, 0, w, 1), BTN_LO if on else BTN_HI)
		c.draw_rect(Rect2(0, 0, 1, h), BTN_LO if on else BTN_HI)
		c.draw_rect(Rect2(0, h - 1, w, 1), BTN_HI if on else BTN_LO)
		c.draw_rect(Rect2(w - 1, 0, 1, h), BTN_HI if on else BTN_LO)
		l.add_theme_color_override("font_color", WHITE if on else NAVY))
	_buttons.append(c)
	c.tree_exiting.connect(func() -> void: _buttons.erase(c))
	return c


## 列表页上不用打字也能搜的那几块（底下三个键、点开的面板）在画面上的位置（教学关放行用）。
func typing_free_rects() -> Array:
	if current >= 0 or not _list.visible:
		return []
	var out := []
	for c: Control in _buttons:
		if c.is_visible_in_tree():
			out.append(c.get_global_rect())
	if _pad != null:
		out.append(_pad.get_global_rect())
	return out


## 替玩家在搜索框里填好字（教学关：实在打不了字时老员工帮你填）。
func search_for(t: String) -> void:
	_close_pad()
	_grade = ""
	_class = 0
	_search.text = t
	_scroll = 0
	_fill_list()


func _clear_filters() -> void:
	_close_pad()
	_grade = ""
	_class = 0
	_search.text = ""
	_scroll = 0
	_fill_list()


func _toggle_pad(kind: String) -> void:
	if _pad != null and _pad_kind == kind:
		_close_pad()
	else:
		_open_pad(kind)


func _close_pad() -> void:
	if _pad != null:
		_pad.queue_free()
		_pad = null
	_pad_kind = ""


## 面板盖在列表上（挡住下面的行）。每次打开都重新摆，按键的「按下去」样子跟着现在的筛选走。
func _open_pad(kind: String) -> void:
	_close_pad()
	_search.release_focus()          # 手机上键盘收起来，换这块面板
	_pad_kind = kind
	_pad = Control.new()
	_pad.position = PAD_RECT.position
	_pad.size = PAD_RECT.size
	_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	var pad := _pad
	pad.draw.connect(func() -> void:
		pad.draw_rect(Rect2(Vector2.ZERO, pad.size), PAD_FILL)
		pad.draw_rect(Rect2(Vector2.ZERO, pad.size), NAVY, false, 1.0))
	_list.add_child(pad)
	if kind == "letters":
		_fill_letters()
	else:
		_fill_grades()


## 拼音面板：名单里有的姓名首字母 + 「删」。点字母加到搜索框里、面板收起（再点「拼音」接着加第二个字母）；点「删」删掉最后一个字。
func _fill_letters() -> void:
	var q := _search.text.strip_edges()
	_text(_pad, "点姓名拼音的首字母" if q.is_empty() else "已输：" + q.to_upper(), Vector2(6, 4), NAVY)
	var have := {}
	for m: Dictionary in memes:
		var f := str(_pinyin_of(str(m.name))[1]).left(1)
		if _is_latin(f) and f != "":
			have[f] = true
	var keys: Array = have.keys()
	keys.sort()
	keys.append("删")
	for i in keys.size():
		var k: String = keys[i]
		_button(_pad, Rect2(6 + (i % 7) * 25, 20 + (i / 7) * 21, 23, 19), k.to_upper(), _pad_key.bind(k))
	var y := 20 + ceili(keys.size() / 7.0) * 21 + 4
	_text(_pad, "例：郭嘉欣 = G J X", Vector2(6, y), DIM)
	_text(_pad, "点一个字母就筛，", Vector2(6, y + 16), DIM)
	_text(_pad, "再点「拼音」接着加。", Vector2(6, y + 32), DIM)


func _pad_key(k: String) -> void:
	var q := _search.text.strip_edges().to_lower()
	if k == "删":
		_search.text = q.left(-1)
	else:
		_search.text = (q if _is_latin(q) else "") + k    # 框里是汉字时换成字母
	_scroll = 0
	_fill_list()
	if k == "删":
		_open_pad("letters")
	else:
		_close_pad()


## 年级面板：第一排「全部 高一 高二 高三 其他」，选了高几再出一排班（这个年级名单里有的班 + 全班）。
## 选「全部」「其他」或者选了班就收起；只选年级时面板留着等你选班。
func _fill_grades() -> void:
	_text(_pad, "先选年级，再选班", Vector2(6, 4), NAVY)
	var gs := ["全部", "高一", "高二", "高三", "其他"]
	for i in gs.size():
		var g: String = gs[i]
		var b := _button(_pad, Rect2(6 + i * 35, 20, 33, 21), g, _pick_grade.bind(g))
		b.set_meta("on", (g == "全部" and _grade == "") or g == "高" + _grade or g == _grade)
	if not _grade in ["一", "二", "三"]:
		return
	var have := {}
	for m: Dictionary in memes:
		var gc := _grade_of(m)
		if gc.size() == 2 and gc[0] == _grade:
			have[gc[1]] = true
	var ks: Array = have.keys()
	ks.sort()
	ks.push_front(0)
	for i in ks.size():
		var n: int = ks[i]
		var b := _button(_pad, Rect2(6 + (i % 5) * 35, 50 + (i / 5) * 23, 33, 21), "全班" if n == 0 else "%d班" % n, _pick_class.bind(n))
		b.set_meta("on", n == _class)


func _pick_grade(g: String) -> void:
	_grade = "" if g == "全部" else ("其他" if g == "其他" else g.right(1))
	_class = 0
	_scroll = 0
	_fill_list()
	if _grade in ["一", "二", "三"]:
		_open_pad("grade")
	else:
		_close_pad()


func _pick_class(n: int) -> void:
	_class = n
	_scroll = 0
	_fill_list()
	_close_pad()


# ---------------------------------------------------------------------------
# 详情页
# ---------------------------------------------------------------------------

var _no: Label
var _pass_tag: Label       # 标题栏编号后面的「永远通过」
var _photo_rect: TextureRect
var _photo_none: Label
var _photo_q: Label
var _friends: Control      # 「亲友：」后面那几个名字，每次打开档案重排
var _fields: Array[Label] = []
var _tabs: Array[Label] = []
var _content: Array[Label] = []
var _sample: Control
var _preview: Panel        # 链接预览卡
var _pv_photo: TextureRect
var _photo_hit: Control
var _zoom: Control           # 放大的照片（_open_zoom），第一次点时才搭
var _zoom_photo: TextureRect
var _zoom_name: Label
var _pv_q: Label
var _pv_name: Label
var _pv_rel: Label


func _build_detail() -> void:
	_detail = Control.new()
	_detail.size = size
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_detail)
	_hit(_detail, Rect2(0, 0, 60, 15), show_list)          # 返回键 + 编号都能点
	_no = _text(_detail, "", Vector2(19, 1), WHITE)
	_pass_tag = _text(_detail, PASS_TAG, Vector2(0, 1), MINT)

	_photo_frame(_detail, PHOTO, Rect2(2, 2, PHOTO.size.x - 4, PHOTO.size.y - 4), 1)   # 白边相纸 + 证件照蓝底
	_photo_rect = TextureRect.new()
	_photo_rect.position = PHOTO.position + Vector2(2, 2)
	_photo_rect.size = PHOTO.size - Vector2(4, 4)   # 填满蓝底：半身照的切口贴着白边下沿，像证件照被框截住（留空的话切口悬在蓝底上，很扎眼）
	_photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED   # 换照片时 _fit_photo 再定
	_photo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # 梗图保持高清，不像素化
	_photo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(_photo_rect)
	_photo_none = _text(_detail, "暂无", PHOTO.position + Vector2(14, 28), PHOTO_INK)
	_photo_q = _text(_detail, "?", PHOTO.position, PHOTO_INK)
	_photo_q.size = PHOTO.size
	_photo_q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_photo_q.add_theme_font_size_override("font_size", 42)
	_photo_hit = _hit(_detail, PHOTO, _open_zoom)              # 点照片放大看

	for y in FIELDS_TOP:
		_fields.append(_text(_detail, "", Vector2(FIELDS_X, y + 1), WHITE))
	for t in TABS.size():
		var r := Rect2(TABS[t][0], TABS_Y, TABS[t][1] - TABS[t][0] + 1, 15)
		var hit := _hit(_detail, r, _set_tab.bind(t))
		var label := _text(hit, TAB_NAMES[t], Vector2(0, 1), NAVY)
		label.size.x = r.size.x
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tabs.append(label)
	for y in CONTENT_ROWS:
		_content.append(_text(_detail, "", Vector2(6, y + 1), NAVY))
	_sample = _hit(_detail, Rect2(4, CONTENT_ROWS[2], 180, 16), _play_sample)
	_friends = Control.new()
	_friends.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(_friends)
	_build_preview()


# 链接预览卡：鼠标停在蓝字上，在它上方弹一张小卡片——小照片、名字、一句「这人是谁」。
# 直角，白底深蓝边，右下边加粗当投影。
func _build_preview() -> void:
	_preview = Panel.new()
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = WHITE
	box.border_color = NAVY
	box.set_border_width_all(1)
	box.border_width_right = 2
	box.border_width_bottom = 2
	_preview.add_theme_stylebox_override("panel", box)
	_detail.add_child(_preview)
	var back := ColorRect.new()
	back.position = Vector2(4, 4)
	back.size = Vector2(PREVIEW_PHOTO, PREVIEW_PHOTO)
	back.color = PHOTO_BG
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(back)
	_pv_photo = TextureRect.new()
	_pv_photo.position = back.position + Vector2(1, 1)
	_pv_photo.size = back.size - Vector2(2, 2)
	_pv_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pv_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pv_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pv_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(_pv_photo)
	_pv_q = _text(_preview, "", back.position, DIM)
	_pv_q.size = back.size
	_pv_q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pv_q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pv_name = _text(_preview, "", Vector2(PREVIEW_PHOTO + 8, 4), LINK)
	_pv_rel = _text(_preview, "", Vector2(PREVIEW_PHOTO + 8, 20), NAVY)
	_preview.hide()


# anchor：链接那几个字占的地方。卡片贴在它上方，左右挤不下就往里收。
var _preview_idx := -1


func _show_preview(idx: int, rel: String, anchor: Rect2) -> void:
	_preview_idx = idx
	var m: Dictionary = memes[idx]
	var hidden: bool = m.get("hidden_photo", false)
	var tex: Texture2D = null if hidden else _photo(m)
	_pv_photo.texture = tex
	_pv_q.visible = tex == null
	_pv_q.text = "?" if hidden else "暂无"
	_pv_q.add_theme_font_size_override("font_size", 28 if hidden else 14)
	_pv_name.text = m.name
	# 没写关系的，就拿对方档案里的来源顶上，灰字
	_pv_rel.text = rel if rel != "" else str(m.fields[2])
	_pv_rel.add_theme_color_override("font_color", NAVY if rel != "" else DIM)
	var text_w := maxf(FONT.get_string_size(_pv_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x,
			FONT.get_string_size(_pv_rel.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	_preview.size = Vector2(PREVIEW_PHOTO + 8 + text_w + 5, PREVIEW_PHOTO + 9)
	_preview.position = Vector2(
			clampf(anchor.position.x, 2, size.x - _preview.size.x - 2),
			anchor.position.y - _preview.size.y - 1)
	_preview.show()


func show_detail(index: int) -> void:
	current = index
	_preview.hide()
	_bg.texture = DETAIL_TEX
	_list.visible = false
	_detail.visible = true
	var m: Dictionary = memes[index]
	_no.text = "No.%s" % m.no
	var always: bool = m.get("always_pass", false)
	_pass_tag.visible = always
	_pass_tag.position.x = 19 + FONT.get_string_size(_no.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8
	var tex := _photo(m)
	_photo_rect.texture = tex
	_fit_photo(_photo_rect)
	_photo_none.visible = tex == null and not m.get("hidden_photo", false)
	_photo_q.visible = m.get("hidden_photo", false)
	_photo_hit.visible = tex != null and not m.get("hidden_photo", false)
	_close_zoom()
	for i in _fields.size():
		_fields[i].text = NightRules.archive_field(str(m.id), i, str(m.fields[i]))   # 今夜快讯「档案被人改过」
	if School.card_override(str(m.id), "date") != "":     # 校园版：今天刚转来的同学
		_fields[1].text = School.card_override(str(m.id), "date")
	_fields[0].add_theme_color_override("font_color", MINT if always else WHITE)
	_set_tab(0)
	detail_opened.emit(str(m.id))


func _set_tab(t: int) -> void:
	tab = t
	tab_changed.emit(t)
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", NAVY if i == t else DIM)
	var m: Dictionary = memes[current]
	var lines: Array = [m.file, m.note, m.stats][t].duplicate()
	if t == 2:
		if m.has("people"):                          # 校园版：同学、工作人员没有声音样本，这一行是今晚的刷卡记录
			if Game.special_day == "blackout":       # 特殊日：停电晚自习
				lines.append("今晚刷卡：停电，刷卡机没电")
			elif not NightRules.find("no_swipe").is_empty():
				lines.append("今晚刷卡：刷卡机坏了，记录全乱")
			elif School.card_override(str(m.id), "swipe") != "":   # 今天转来的新卡、转走的停用卡
				lines.append("今晚刷卡：" + School.card_override(str(m.id), "swipe"))
			else:
				lines.append("今晚刷卡：%s" % ((str(Game.swipes[m.id]) + " 已进校") if Game.swipes.has(m.id) else "还没刷过"))
		else:
			lines.append("声音样本：[ 播放 ]" if str(m.sound) != "" else "声音样本：未录入")
		lines.append(Story.archive_line(str(m.id)))   # 来访记录（Shared/story.gd）：对照它进门说的话
	_sample.visible = t == 2 and str(m.sound) != ""
	if t == 1 and not School.card_lines(m).is_empty():   # 校园版：备注页下面两行是今天的课表（「问学校」第几节课对它）
		var keep := lines.filter(func(l: String) -> bool: return not l.begins_with("同桌："))   # 同桌在「档案」页已经有了
		if keep.size() > 2 and keep[0].contains("班学生，"):   # 「高二(8)班学生，住校。」班级、住校卡上都有：先让给拆成两行的那句（「班里的黑板报 / 全是他画的。」）
			keep.pop_front()
		if keep.size() > 2:
			keep = [keep[0], keep.back()]
		var sp: Dictionary = Game.sports.get(str(m.id), {})
		lines = keep + (["运动会报名：%s" % sp.event, "号码布：%s 号" % sp.bib] if not sp.is_empty() else School.card_lines(m))   # 运动会那天是报名表
	if t == 0:
		var desk := School.card_override(str(m.id), "desk")
		if desk == "" and str(m.get("people", "")) == "工作人员":
			desk = School.staff_dept_line(m)           # 工作人员没有同桌：写进校登记归谁管（电话本能打给他）
		if desk == "" and m.get("friends", []).is_empty() and str(m.get("people", "")) == "学生":
			desk = "没有"                              # 落单的（姚欣怡、双胞胎妹妹）：空着像没加载出来
		lines.append(_friend_label(m) + desk)
	for i in _content.size():
		_content[i].text = lines[i] if i < lines.size() else ""
	_show_friends(m if t == 0 else {})


# 校园版：同学的「亲友」是同桌，工作人员没有；梗角色照旧是「亲友」。
func _friend_label(m: Dictionary) -> String:
	match str(m.get("people", "")):
		"学生", "嘉豪", "嘉欣":
			return "同桌："
		"工作人员":
			return "登记："
	return "亲友："


# 「亲友：」后面一个接一个排名字：馆里有档案的蓝字、能点，没有的普通字。
# 蓝字悬停弹预览卡，卡上那句话取 relations[对方 id]（比如显某人眼里的木木是「父亲般的同学」）。
func _show_friends(m: Dictionary) -> void:
	_preview.hide()
	for c in _friends.get_children():
		_friends.remove_child(c)
		c.queue_free()
	if m.is_empty() or School.card_override(str(m.id), "desk") != "":   # 转学生还没排同桌
		return
	var y: float = CONTENT_ROWS[3]
	var x := 6.0 + FONT.get_string_size(_friend_label(m), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var list: Array = m.get("friends", [])
	var relations: Dictionary = m.get("relations", {})
	for k in list.size():
		var f := str(list[k])
		var idx := _find(f)
		var s: String = memes[idx].name if idx >= 0 else f
		var w := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		if idx >= 0:
			var rel := str(relations.get(f, ""))
			var at := Rect2(x, y, w, 16)
			# 触屏没有悬停：第一下点出关系卡片，再点一下才跳过去（不然手机上永远看不到「妈妈」这些关系）
			var hit := _hit(_friends, at, func() -> void:
				if DisplayServer.is_touchscreen_available() and not (_preview.visible and _preview_idx == idx):
					_player.stop()
					_show_preview(idx, rel, at)
				else:
					show_detail(idx))
			_text(hit, s, Vector2(0, 1), LINK)
			if not DisplayServer.is_touchscreen_available():
				hit.mouse_entered.connect(_player.stop)   # 跳走之前先把正在放的声音停掉
				hit.mouse_entered.connect(_show_preview.bind(idx, rel, at))
				hit.mouse_exited.connect(_preview.hide)
		else:
			_text(_friends, s, Vector2(x, y + 1), NAVY)
		x += w
		if k < list.size() - 1:
			_text(_friends, "、", Vector2(x, y + 1), NAVY)
			x += FONT.get_string_size("、", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x


func _find(id: String) -> int:
	for i in memes.size():
		if memes[i].id == id:
			return i
	return -1


func _play_sample() -> void:
	var m: Dictionary = memes[current]
	if str(m.sound) == "":
		return
	_player.stream = load(m.sound)
	Sfx.stream_if_long(_player)                    # 原版奶龙的歌有 30 秒：长的边解码边放，不整段解进内存
	_player.play()
	sample_played.emit(m.id)


# ---------------------------------------------------------------------------

## 照片比相框宽（Codex 加宽了画布的半身像，比如 student_061～080 那批 1:1 的）：按高度撑满、两边各裁一点，
## 下沿贴着相框底；不然按宽度缩进去，上下各空一截蓝底，人像悬在半空（作者 2026-10-23 看张婉清的卡发现的）。
## 不比相框宽的（2:3 的半身像）照旧整张放进去，本来就贴着底。
func _fit_photo(r: TextureRect) -> void:
	var t := r.texture
	var wide := t != null and t.get_width() * r.size.y > t.get_height() * r.size.x
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if wide else TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _photo(m: Dictionary) -> Texture2D:
	var p := str(m.get("photo", ""))
	return load(p) if p != "" and ResourceLoader.exists(p) else null


# 原图裁到不透明的部分，按比例缩进 12×12，再用最近邻显示：一块一块的马赛克。
func _thumb(m: Dictionary) -> Texture2D:
	if _thumbs.has(m.id):
		return _thumbs[m.id]
	var pre := "res://Art/archive/thumbs/%s.png" % m.id    # 预先做好的（美术/_工具/预算图.gd）：开机不用把十几张高清图从显卡读回来
	if ResourceLoader.exists(pre):
		_thumbs[m.id] = load(pre)
		return _thumbs[m.id]
	var tex := _photo(m)
	if tex == null:
		return null
	var img := tex.get_image()
	img.decompress()
	img = img.get_region(img.get_used_rect())
	var k := float(THUMB) / maxf(img.get_width(), img.get_height())
	img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create(THUMB, THUMB, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(THUMB, THUMB) - img.get_size()) / 2)
	_thumbs[m.id] = ImageTexture.create_from_image(out)
	return _thumbs[m.id]


func _place_ime() -> void:
	if not _search.has_focus():
		return
	var w := FONT.get_string_size(_search.text.left(_search.caret_column), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var at := WebTextInput.canvas_point(_search, Vector2(w, _search.size.y))
	DisplayServer.window_set_ime_position(Vector2i(at))


func _text(parent: Control, s: String, glyph_top: Vector2, color: Color) -> Label:
	var label := Label.new()
	label.text = s
	label.position = glyph_top - Vector2(0, TEXT_SHIFT)
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


# 一块能点的透明区域，悬停时鼠标变手。
## 一张照片的相纸：r 是整张（含白边），photo 是里面蓝底那块（相对 r 的位置）。shadow：投影往右下错开几像素。
func _photo_frame(parent: Control, r: Rect2, photo: Rect2, shadow: int) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := r.size.x
		var h := r.size.y
		c.draw_rect(Rect2(shadow, shadow, w, h), PAPER_SHADOW)
		c.draw_rect(Rect2(0, 0, w, h), PAPER)
		c.draw_rect(Rect2(0, 0, w, 1), PAPER_HI)
		c.draw_rect(Rect2(0, 0, 1, h), PAPER_HI)
		c.draw_rect(Rect2(0, h - 1, w, 1), PAPER_LO)
		c.draw_rect(Rect2(w - 1, 0, 1, h), PAPER_LO)
		c.draw_rect(photo, PHOTO_BG))
	parent.add_child(c)
	return c


## 点详情页的照片：档案屏上压暗，中间一张放大的证件照（白边，下面写名字）。点哪里都收起来。
## 放在档案屏里面（不是整个画面的特写），屏幕玻璃的扫描线、反光照样盖在上面，像在电脑上点开了大图。
func _open_zoom() -> void:
	if current < 0 or _photo_rect.texture == null:
		return
	if _zoom == null:
		_zoom = Control.new()
		_zoom.size = size
		_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
		_zoom.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_zoom.accept_event()
				Sfx.play(self, &"click")
				_close_zoom())
		var dim := ColorRect.new()
		dim.size = size
		dim.color = Color(0.02, 0.05, 0.04, 0.72)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_zoom.add_child(dim)
		var paper := ZOOM_PHOTO + Vector2(ZOOM_BORDER * 2, ZOOM_BORDER + ZOOM_CAPTION)
		var at := ((size - paper) * 0.5).floor()
		_photo_frame(_zoom, Rect2(at, paper), Rect2(Vector2(ZOOM_BORDER, ZOOM_BORDER), ZOOM_PHOTO), 2)
		_zoom_photo = TextureRect.new()
		_zoom_photo.position = at + Vector2(ZOOM_BORDER, ZOOM_BORDER)
		_zoom_photo.size = ZOOM_PHOTO
		_zoom_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_zoom_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_zoom_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_zoom_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_zoom.add_child(_zoom_photo)
		_zoom_name = _text(_zoom, "", Vector2(at.x, at.y + ZOOM_BORDER + ZOOM_PHOTO.y + 3), NAVY)
		_zoom_name.size.x = paper.x
		_zoom_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_zoom.visible = false
		add_child(_zoom)
	_zoom_photo.texture = _photo_rect.texture
	_fit_photo(_zoom_photo)
	_zoom_name.text = _fields[0].text
	move_child(_zoom, -1)
	_zoom.visible = true
	_zoom.modulate.a = 0.0
	create_tween().tween_property(_zoom, "modulate:a", 1.0, 0.12)


func _close_zoom() -> void:
	if _zoom != null:
		_zoom.visible = false


func _hit(parent: Control, r: Rect2, action: Callable) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			Sfx.play(self, &"click")
			action.call())
	parent.add_child(c)
	return c
