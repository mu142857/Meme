class_name CreditsView
extends Control

## 开始菜单「开发人员」：监控屏猛地花一下、闪一片绿光（只是转场，作者：不是全都绿），然后一页一页地打出字：
##   制作（作者头像原色 +「小名是木木 制作」）→ 梗的来源（版权归原作者）→ 感谢内测人员。内容在 Data/credits.json。
## 点屏幕翻页，最后一页再点一下：再花一下，回到走廊。盖在监控画面里、老电视滤镜下面（扫描线和花屏照样有）。
## 只用在开始菜单（这时游戏可能是暂停的，所以 PROCESS_MODE_ALWAYS）。

signal closed
signal page_changed(i: int, total: int)   # 翻到第几页（开始菜单那块屏跟着写页码）

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const BG := Color8(12, 22, 18)        # 监控屏上的深绿黑（原来是前作的深紫）
const HEAD := Color8(244, 206, 110)        # 小标题：和封面上的「2026」同一个黄
const INK := Color8(236, 232, 224)         # 名字
const NOTE := Color8(140, 136, 150)        # 页尾小字、翻页提示
const PAD := 12.0
const LINE := 17.0

var feed: CctvFeed
var _pages: Array = []
var _page := 0
var _box: Control
var _busy := false
var _type_id := 0
var _hit: Control                        # 点屏幕翻页：监控屏上原本有一块「点画面问话」的热区盖在画面上，要再盖一层在它上面


func open(f: CctvFeed) -> void:
	feed = f
	process_mode = Node.PROCESS_MODE_ALWAYS
	var unshaded := CanvasItemMaterial.new()          # 屏幕自己发光：不吃屋里的夜色（CanvasModulate），和读数窗一样亮
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	child_entered_tree.connect(_glow)
	size = feed._screen.size                          # 先定大小：分页、折行都按屏幕宽高算
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://Data/credits.json"))
	_pages = _paginate(data.get("pages", []) if data is Dictionary else [])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_hit = Control.new()
	_hit.process_mode = Node.PROCESS_MODE_ALWAYS
	_hit.position = feed._screen.position
	_hit.size = feed._screen.size
	_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_hit.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_hit.accept_event()
			next_page())
	feed._page.add_child(_hit)                        # 加在监控那一页的最上面
	# 放在监控画面的老电视滤镜下面：扫描线、花屏都照样盖在上面
	var tv_index := feed._feed.get_child_count()
	for c in feed._feed.get_children():
		if c is CanvasItem and (c as CanvasItem).material == feed._tv:
			tv_index = c.get_index()
	feed._feed.add_child(self)
	feed._feed.move_child(self, tv_index)
	_busy = true
	feed.burst(func() -> void:
		visible = true
		_flash()
		_show_page(0))
	await get_tree().create_timer(0.4, true).timeout
	_busy = false


## 翻到下一页；最后一页再翻就收起来。
func next_page() -> void:
	if _busy:
		return
	Sfx.play(self, &"click")
	if _page + 1 < _pages.size():
		_busy = true
		feed.burst(func() -> void: _show_page(_page + 1), true)
		await get_tree().create_timer(0.3, true).timeout
		_busy = false
	else:
		finish()


## 收起来：再花一下，回到走廊。
func finish() -> void:
	if _busy and _type_id < 0:
		return
	_busy = true
	_type_id = -1
	if is_instance_valid(_hit):
		_hit.queue_free()
	feed.burst(func() -> void:
		closed.emit()
		queue_free())


func page_count() -> int:
	return _pages.size()


## 新加进来的东西都跟着用「自己发光」的材质（头像有自己的荧光着色器，不换）
func _glow(n: Node) -> void:
	if n is CanvasItem and (n as CanvasItem).material == null:
		(n as CanvasItem).use_parent_material = true
		n.child_entered_tree.connect(_glow)


## 一片绿光闪过整块屏
func _flash() -> void:
	var fl := ColorRect.new()
	fl.color = Color(0.55, 1.0, 0.65, 0.85)
	fl.size = size
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fl)
	var tw := fl.create_tween()
	tw.tween_property(fl, "color:a", 0.0, 0.5)
	tw.tween_callback(fl.queue_free)


# ---------------------------------------------------------------------------
# 一页
# ---------------------------------------------------------------------------

func _show_page(i: int) -> void:
	_page = i
	_type_id = maxi(0, _type_id) + 1
	page_changed.emit(i, _pages.size())
	var id := _type_id
	if _box != null:
		_box.queue_free()
	_box = Control.new()
	_box.size = size
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	move_child(_box, 0)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(bg)
	var p: Dictionary = _pages[i]
	var center: bool = p.get("center", false)
	var rows := []                                   # [文字, y, 颜色, 居中]
	var y := PAD
	rows.append([str(p.head), y, HEAD, center])
	y += LINE + 4
	if p.has("avatar"):                               # 头像原色，不染绿
		var av := TextureRect.new()
		av.texture = load(str(p.avatar))
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.size = Vector2(84, 84)
		av.position = Vector2((size.x - 84) * 0.5, 34)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(av)
		y = 130.0
	elif center:
		y += 20.0                                    # 名单页：往中间挪一点
	for l: String in p.get("lines", []):
		for part: String in _wrap(l):
			rows.append([part, y, INK, center])
			y += LINE
	if p.has("note"):
		y += 6
		for part: String in _wrap(str(p.note)):
			rows.append([part, y, NOTE, center])
			y += LINE
	var hint := ("点一下继续  %d/%d" if i + 1 < _pages.size() else "点一下返回  %d/%d") % [i + 1, _pages.size()]
	rows.append([hint, size.y - PAD - 14, NOTE, true])
	_type(rows, id)


## 一行太长就折成几行（按像素量，监控屏里能放 WIDTH 宽）。
func _wrap(s: String) -> Array:
	var width := size.x - PAD * 2
	var out := []
	var cur := ""
	for ch in s:
		if cur != "" and FONT.get_string_size(cur + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > width:
			out.append(cur)
			cur = "　" + ch if out.size() > 0 and not s.begins_with("　") else ch
		else:
			cur += ch
	if cur != "":
		out.append(cur)
	return out


## 一行一行打出来（终端的感觉）
func _type(rows: Array, id: int) -> void:
	for r: Array in rows:
		var l := Label.new()
		l.position = Vector2(PAD, float(r[1]) - 2)
		l.custom_minimum_size.x = size.x - PAD * 2
		if r[3]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", FONT)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", r[2])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(l)
		var s: String = r[0]
		for k in s.length():
			if id != _type_id or not is_inside_tree():
				return
			l.text = s.substr(0, k + 1)
			if k % 2 == 0:
				Sfx.play(self, &"type")
			await get_tree().create_timer(0.02, true).timeout
		await get_tree().create_timer(0.06, true).timeout


## 一页放不下（监控屏 212 像素高）就把 lines 往后拆成「（续）」页。
func _paginate(pages: Array) -> Array:
	var out := []
	var max_rows := int((size.y - PAD - (PAD + LINE + 4) - LINE - 8) / LINE)   # 标题下面到翻页提示上面能放几行
	for p: Dictionary in pages:
		if p.has("avatar"):
			out.append(p)
			continue
		var cur := p.duplicate()
		cur.lines = []
		cur.erase("note")
		var used := 0
		for l: String in p.get("lines", []):
			var n := _wrap(l).size()
			if used + n > max_rows and used > 0:
				out.append(cur)
				cur = p.duplicate()
				cur.head = str(p.head) + "（续）"
				cur.lines = []
				cur.erase("note")
				used = 0
			cur.lines.append(l)
			used += n
		if p.has("note"):
			var nn := _wrap(str(p.note)).size()
			if used + nn + 1 > max_rows and used > 0:
				out.append(cur)
				cur = {"head": str(p.head) + "（续）", "lines": [], "center": p.get("center", false)}
			cur["note"] = p.note
		out.append(cur)
	return out
