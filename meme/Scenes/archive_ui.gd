extends Control

## 档案电脑的界面：190×194，盖在档案电脑的屏幕上（画面上从 (280, 10) 开始）。
## 两页：
##   列表页  标题「馆藏检索」、搜索框（打字就筛）、每页 8 条（缩略图 + 名字）、底部「共 N 条」
##   详情页  返回键 + 编号、照片、五个字段、三个分页（档案 / 备注 / 数值），内容区 4 行
## 「数值」页第三行是「声音样本：[ 播放 ]」，点一下放这个梗的标准声音（教学关靠它听出假笑声）。
## 「档案」页第四行是「亲友：」，后面跟一个或几个名字（用「、」隔开）。在馆里也有档案的名字是蓝字，
## 点哪个跳哪个（大笑奶龙 ↔ 原版奶龙，大狗叫 ↔ 叮咚鸡）；馆里没有的（牛妈妈、比比拉布）就是普通的字。
## 照片不公开的（hidden_photo，比如原版奶龙）只显示一个问号。
## 列表缩略图不用原图，缩成 12×12 的马赛克；条目超过 8 条时用滚轮或滚动条两头的箭头翻。
## 底图是 美术/_工具/page1.py 画的 archive_ui_list.png / archive_ui_detail.png，坐标在 Art/page1.json 的 archive_ui。
## 字一律用 14 号像素字；字形顶边要落在 glyph_top，所以 Label 往上挪 TEXT_SHIFT。

signal sample_played(id: String)

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const LIST_TEX: Texture2D = preload("res://Art/archive/archive_ui_list.png")
const DETAIL_TEX: Texture2D = preload("res://Art/archive/archive_ui_detail.png")
const ROW_TEX: Texture2D = preload("res://Art/archive/archive_ui_row_selected.png")
const NAVY := Color8(64, 60, 110)
const WHITE := Color8(238, 240, 242)
const DIM := Color8(120, 126, 150)
const LINK := Color8(52, 96, 176)     # 能点的亲友：蓝字，像网页链接
const THUMB := 12                      # 列表缩略图边长：缩成马赛克，和像素画一个味道
const TEXT_SHIFT := 2.0   # 量过：Label 往上挪 2 像素，字形顶边正好在 glyph_top
const ROWS := [35, 51, 67, 83, 99, 115, 131, 147]
const ROW_H := 16
const PHOTO := Rect2(5, 20, 56, 73)
const FIELDS_X := 66
const FIELDS_TOP := [18, 33, 48, 63, 78]
const TABS := [[3, 63], [65, 125], [127, 186]]
const TAB_NAMES := ["档案", "备注", "数值"]
const TABS_Y := 99
const CONTENT_ROWS := [115, 131, 147, 163]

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
var _thumbs := {}          # id -> 马赛克缩略图
var _player: AudioStreamPlayer


func _ready() -> void:
	size = Vector2(190, 194)
	clip_contents = true
	memes = JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json"))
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
	_text(_list, "馆藏检索", Vector2(4, 1), WHITE)

	_search = LineEdit.new()
	_search.position = Vector2(14, 9)
	_search.size = Vector2(134, 18)
	_search.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_search.placeholder_text = "输入梗名"
	_search.add_theme_font_override("font", FONT)
	_search.add_theme_font_size_override("font_size", 14)
	_search.add_theme_color_override("font_color", NAVY)
	_search.add_theme_color_override("font_placeholder_color", DIM)
	_search.add_theme_color_override("caret_color", NAVY)
	_search.add_theme_color_override("selection_color", Color(NAVY, 0.3))
	for s in [&"normal", &"focus", &"read_only"]:
		_search.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_search.text_changed.connect(func(_t: String) -> void:
		_scroll = 0
		_fill_list())
	# 输入法候选框的位置：LineEdit 按画布坐标报给系统，画面放大后就偏到左上角去了。
	# 每次它重画完，按窗口坐标重新报一次（光标处、框的下沿）。
	_search.draw.connect(_place_ime)
	_list.add_child(_search)
	var go := _hit(_list, Rect2(155, 17, 32, 15), func() -> void: _fill_list())
	_text(go, "检索", Vector2(2, 1), NAVY)

	for i in ROWS.size():
		var row := _hit(_list, Rect2(4, ROWS[i], 172, ROW_H), _open_row.bind(i))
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
		row.mouse_entered.connect(_hover_row.bind(i, true))
		row.mouse_exited.connect(_hover_row.bind(i, false))
		_rows.append(row)
	_count = _text(_list, "", Vector2(6, 172), NAVY)
	_hit(_list, Rect2(180, 34, 8, 8), _scroll_by.bind(-1))
	_hit(_list, Rect2(180, 156, 8, 8), _scroll_by.bind(1))
	_list.gui_input.connect(_wheel)
	for r in _rows:
		r.gui_input.connect(_wheel)


func show_list() -> void:
	current = -1
	if _player != null:
		_player.stop()
	_bg.texture = LIST_TEX
	_list.visible = true
	_detail.visible = false
	_fill_list()


func _fill_list() -> void:
	var q := _search.text.strip_edges()
	_shown = memes.filter(func(m: Dictionary) -> bool:
		return q.is_empty() or q in str(m.name) or q in str(m.fields[0]))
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
		_hover_row(i, false)
	_count.text = "共 %d 条" % _shown.size()


func _hover_row(i: int, on: bool) -> void:
	_rows[i].get_node("Sel").visible = on
	(_rows[i].get_node("Name") as Label).add_theme_color_override("font_color", WHITE if on else NAVY)


func _open_row(i: int) -> void:
	if _scroll + i < _shown.size():
		show_detail(memes.find(_shown[_scroll + i]))


func _scroll_by(d: int) -> void:
	_scroll += d
	_fill_list()


func _wheel(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_by(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)


# ---------------------------------------------------------------------------
# 详情页
# ---------------------------------------------------------------------------

var _no: Label
var _photo_rect: TextureRect
var _photo_none: Label
var _photo_q: Label
var _friends: Control      # 「亲友：」后面那几个名字，每次打开档案重排
var _fields: Array[Label] = []
var _tabs: Array[Label] = []
var _content: Array[Label] = []
var _sample: Control


func _build_detail() -> void:
	_detail = Control.new()
	_detail.size = size
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_detail)
	_hit(_detail, Rect2(0, 0, 60, 15), show_list)          # 返回键 + 编号都能点
	_no = _text(_detail, "", Vector2(19, 1), WHITE)

	var back := ColorRect.new()                              # 照片底：浅灰，像证件照
	back.position = PHOTO.position
	back.size = PHOTO.size
	back.color = Color8(214, 218, 224)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(back)
	_photo_rect = TextureRect.new()
	_photo_rect.position = PHOTO.position + Vector2(2, 2)
	_photo_rect.size = PHOTO.size - Vector2(4, 4)
	_photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # 梗图保持高清，不像素化
	_photo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(_photo_rect)
	_photo_none = _text(_detail, "暂无", PHOTO.position + Vector2(14, 28), DIM)
	_photo_q = _text(_detail, "?", PHOTO.position, DIM)
	_photo_q.size = PHOTO.size
	_photo_q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_photo_q.add_theme_font_size_override("font_size", 42)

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


func show_detail(index: int) -> void:
	current = index
	_bg.texture = DETAIL_TEX
	_list.visible = false
	_detail.visible = true
	var m: Dictionary = memes[index]
	_no.text = "No.%s" % m.no
	var tex := _photo(m)
	_photo_rect.texture = tex
	_photo_none.visible = tex == null and not m.get("hidden_photo", false)
	_photo_q.visible = m.get("hidden_photo", false)
	for i in _fields.size():
		_fields[i].text = m.fields[i]
	_set_tab(0)


func _set_tab(t: int) -> void:
	tab = t
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", NAVY if i == t else DIM)
	var m: Dictionary = memes[current]
	var lines: Array = [m.file, m.note, m.stats][t].duplicate()
	if t == 2:
		lines.append("声音样本：[ 播放 ]" if str(m.sound) != "" else "声音样本：未录入")
	_sample.visible = t == 2 and str(m.sound) != ""
	if t == 0:
		lines.append("亲友：")
	for i in _content.size():
		_content[i].text = lines[i] if i < lines.size() else ""
	_show_friends(m if t == 0 else {})


# 「亲友：」后面一个接一个排名字：馆里有档案的蓝字、能点，没有的普通字。
func _show_friends(m: Dictionary) -> void:
	for c in _friends.get_children():
		_friends.remove_child(c)
		c.queue_free()
	if m.is_empty():
		return
	var y: float = CONTENT_ROWS[3]
	var x := 6.0 + FONT.get_string_size("亲友：", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var list: Array = m.get("friends", [])
	for k in list.size():
		var f := str(list[k])
		var idx := _find(f)
		var s: String = memes[idx].name if idx >= 0 else f
		var w := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		if idx >= 0:
			var hit := _hit(_friends, Rect2(x, y, w, 16), show_detail.bind(idx))
			_text(hit, s, Vector2(0, 1), LINK)
			hit.mouse_entered.connect(_player.stop)   # 跳走之前先把正在放的声音停掉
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
	_player.play()
	sample_played.emit(m.id)


# ---------------------------------------------------------------------------

func _photo(m: Dictionary) -> Texture2D:
	var p := str(m.get("photo", ""))
	return load(p) if p != "" and ResourceLoader.exists(p) else null


# 原图裁到不透明的部分，按比例缩进 12×12，再用最近邻显示：一块一块的马赛克。
func _thumb(m: Dictionary) -> Texture2D:
	if _thumbs.has(m.id):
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
	var at := _search.get_screen_transform() * Vector2(w, _search.size.y)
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
			action.call())
	parent.add_child(c)
	return c
