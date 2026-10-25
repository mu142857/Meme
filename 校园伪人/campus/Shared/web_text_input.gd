class_name WebTextInput
extends Node

## 网页上 LineEdit 用网页壳（bilibili/shell.html 的 memeTextBox）里的隐藏真输入框打字，手机、电脑都是。
## 手机（1.1，作者 2026-10-24：点学生卡查询的搜索框，键盘不弹）：Godot 自带的网页虚拟键盘要等下一帧才 focus 隐藏输入框，iPhone 不认；
## 电脑（1.8，玩家：Windows 微软拼音打不出字）：Godot 自己接输入法的 div.ime 只认组字事件，换成浏览器最常见的真 <input>。
## 网页壳在 LineEdit 上面放一个隐藏的真输入框，手指抬起、鼠标松开时同步 focus 它，键盘、输入法由浏览器自己管。这个节点挂在 LineEdit 下面，每帧：
##   - 把框在画布上的位置报给网页（变了才报）；
##   - 收回输入的字写进 LineEdit，照常发 text_changed；回车发 text_submitted；
##   - 网页那边 focus 了、Godot 却没让 LineEdit 拿到焦点（这一下点在盖着它的别的界面上）就马上收键盘；LineEdit 失焦也收。
## 不在网页上时什么也不做，Godot 自己的 LineEdit 照常打字。

static var _count := 0
var _le: LineEdit
var _hit: Control            # 点这块也算点了输入框（比 LineEdit 大的那个框，画出来的整个搜索框）
var _id := ""
var _placed := ""          # 上次报给网页的位置
var _synced := ""          # 网页输入框里现在的字
var _had_focus := false


## 给一个 LineEdit 接上网页输入框。hit：画出来的框比 LineEdit 大时，点这块也要弹键盘（点它时游戏里也要让 LineEdit 拿到焦点）。
## 不在网页上时什么也不做。
static func attach(le: LineEdit, hit: Control = null) -> void:
	if not OS.has_feature("web"):
		return
	if not JavaScriptBridge.eval("!!window.memeTextBox", true):
		return
	var n := WebTextInput.new()
	n._le = le
	n._hit = hit
	_count += 1
	n._id = "box%d" % _count
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	le.add_child(n)


## 控件里的一个点在画布上是第几个像素（网页上画布像素 → 页面位置由网页那边换算）。
## 别用 get_screen_transform()：它给的是 480×270 的游戏坐标，没乘画面放大（输入法候选框因此跑到左上角，2026-10-24）。
static func canvas_point(c: Control, p: Vector2) -> Vector2:
	return c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * p)


func _process(_delta: float) -> void:
	var shown := _le.is_visible_in_tree() and _le.editable
	var a := canvas_point(_le, Vector2.ZERO)
	var b := canvas_point(_le, _le.size)
	var text_x := 0.0
	if _hit != null:
		var r := Rect2(a, b - a).merge(Rect2(canvas_point(_hit, Vector2.ZERO), canvas_point(_hit, _hit.size) - canvas_point(_hit, Vector2.ZERO)))
		text_x = a.x - r.position.x
		a = r.position
		b = r.end
	# 字号：画布像素（网页那边电脑上照这个设输入框的字号，候选框跟着光标走）
	var font_px := _le.get_theme_font_size(&"font_size") * _le.get_viewport().get_final_transform().get_scale().y \
			* _le.get_global_transform_with_canvas().get_scale().y
	var key := "%d %d %d %d %s %d" % [a.x, a.y, b.x - a.x, b.y - a.y, shown, font_px]
	if key != _placed:
		_placed = key
		JavaScriptBridge.eval("memeTextBox.place('%s', %f, %f, %f, %f, %s, %f, %f)"
				% [_id, a.x, a.y, b.x - a.x, b.y - a.y, "true" if shown else "false", text_x, font_px], true)
	if not shown:
		_had_focus = false
		return
	if _le.text != _synced:                    # 游戏里改了字（比如清空）
		_synced = _le.text
		JavaScriptBridge.eval("memeTextBox.setText('%s', %s)" % [_id, JSON.stringify(_le.text)], true)
	var raw := str(JavaScriptBridge.eval("memeTextBox.take('%s')" % _id, true))
	if raw != "":
		var events = JSON.parse_string(raw)
		if events is Array:
			for e in events:
				_handle(str(e[0]), str(e[1]), int(e[2]) if e.size() > 2 else -1)
	if _had_focus and not _le.has_focus():     # 游戏里失焦了（点了别处、换页）：收键盘
		JavaScriptBridge.eval("memeTextBox.blur('%s')" % _id, true)
	_had_focus = _le.has_focus()


func _handle(what: String, value: String, caret: int) -> void:
	match what:
		"focus":
			# 手指抬起时网页先 focus 了；这一帧 Godot 已经处理完这次点击，LineEdit 没拿到焦点就是点在别的界面上了
			if not _le.has_focus():
				JavaScriptBridge.eval("memeTextBox.blur('%s')" % _id, true)
		"text", "caret":
			_set_text(value)
			if caret >= 0:
				_le.caret_column = mini(caret, _le.text.length())
		"enter":
			_set_text(value)
			_le.text_submitted.emit(_le.text)
			_le.release_focus()
		"blur":
			# 再点一下这个框时，Godot 在 touchstart 把焦点抢回画布（先 blur）、手指抬起又 focus 回来：现在还 focus 着就不算
			if _le.has_focus() and not JavaScriptBridge.eval("memeTextBox.focused('%s')" % _id, true):
				_le.release_focus()


func _set_text(value: String) -> void:
	_synced = value
	if value == _le.text:
		return
	_le.text = value
	_le.caret_column = value.length()
	_le.text_changed.emit(value)
