class_name WebTextInput
extends Node

## 手机网页上点 LineEdit 弹出系统键盘（作者 2026-10-24：点学生卡查询的搜索框，键盘不弹）。
## Godot 自带的网页虚拟键盘要等下一帧才 focus 隐藏输入框，iPhone 不认；所以网页壳（bilibili/shell.html 的 memeTextBox）
## 在 LineEdit 上面放一个隐藏的真输入框，手指抬起时同步 focus 它，键盘由浏览器自己弹。这个节点挂在 LineEdit 下面，每帧：
##   - 把 LineEdit 在画布上的位置报给网页（变了才报）；
##   - 收回输入的字写进 LineEdit，照常发 text_changed；回车发 text_submitted；
##   - 网页那边 focus 了、Godot 却没让 LineEdit 拿到焦点（这一下点在盖着它的别的界面上）就马上收键盘；LineEdit 失焦也收。
## 只在网页、触屏上挂（WebTextInput.attach 里判断）；电脑上 Godot 自己的 LineEdit 照常打字。

static var _count := 0
var _le: LineEdit
var _id := ""
var _placed := ""          # 上次报给网页的位置
var _synced := ""          # 网页输入框里现在的字
var _had_focus := false


## 给一个 LineEdit 接上网页输入框。不在网页、不是触屏时什么也不做。
static func attach(le: LineEdit) -> void:
	if not OS.has_feature("web"):
		return
	if not JavaScriptBridge.eval("!!(window.memeTextBox && window.memeTextBox.touch)", true):
		return
	var n := WebTextInput.new()
	n._le = le
	_count += 1
	n._id = "box%d" % _count
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	le.add_child(n)


func _process(_delta: float) -> void:
	var shown := _le.is_visible_in_tree() and _le.editable
	var xf := _le.get_screen_transform()
	var a := xf * Vector2.ZERO
	var b := xf * _le.size
	var key := "%d %d %d %d %s" % [a.x, a.y, b.x - a.x, b.y - a.y, shown]
	if key != _placed:
		_placed = key
		JavaScriptBridge.eval("memeTextBox.place('%s', %f, %f, %f, %f, %s)"
				% [_id, a.x, a.y, b.x - a.x, b.y - a.y, "true" if shown else "false"], true)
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
				_handle(str(e[0]), str(e[1]))
	if _had_focus and not _le.has_focus():     # 游戏里失焦了（点了别处、换页）：收键盘
		JavaScriptBridge.eval("memeTextBox.blur('%s')" % _id, true)
	_had_focus = _le.has_focus()


func _handle(what: String, value: String) -> void:
	match what:
		"focus":
			# 手指抬起时网页先 focus 了；这一帧 Godot 已经处理完这次点击，LineEdit 没拿到焦点就是点在别的界面上了
			if not _le.has_focus():
				JavaScriptBridge.eval("memeTextBox.blur('%s')" % _id, true)
		"text":
			_set_text(value)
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
