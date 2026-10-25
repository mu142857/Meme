class_name Diag
extends Node

## 诊断记录的游戏这一半（网页壳那一半是 bilibili/shell.html 的 memeDiag）。2026-10-24：玩家说「过了第二位就黑屏、卡出去」，
## 作者要有证据的结论，所以每秒把「现在在干什么」推给网页：第几天、今晚判了几位、在哪儿（开始菜单 / 教学 / 等你判 / 问话 / 过场）、
## 贴图显存、对象数、画质、最近一次点击。网页存进 localStorage，异常退出时下次打开能看到、能复制给作者。
## 「过场」（不在等玩家操作）停了很久就写进 stuck：比如封存动画没走完、一直等下一位。
## 只在网页上开（Settings._ready 里 Diag.start）。

const STUCK_AFTER := 30.0        # 不等玩家的状态停这么久就算卡住

var _t := 0.0
var _where := ""
var _since := 0.0
var _clock := 0.0
var _tap := ""


static func start(parent: Node) -> void:
	if not OS.has_feature("web"):
		return
	var d := Diag.new()
	d.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(d)


func _input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.is_pressed():
		var p: Vector2 = e.position
		_tap = "点了 (%d, %d)" % [p.x, p.y]


func _process(delta: float) -> void:
	_clock += delta
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	var where := _now()
	if where != _where:
		_where = where
		_since = _clock
	var waiting := where.begins_with("开始菜单") or where.begins_with("等你判") or where.begins_with("暂停") or where.begins_with("选回答")
	var stuck := "" if waiting or _clock - _since < STUCK_AFTER else "「%s」停了 %d 秒" % [where, _clock - _since]
	var ctx := {
		"day": Game.night,
		"judged": _judged(),
		"where": where + ("，" + _tap if _tap != "" else ""),
		"stuck": stuck,
		"texMB": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"quality": Settings.quality(),
	}
	JavaScriptBridge.eval("window.memeDiag && memeDiag.ctx(%s)" % JSON.stringify(JSON.stringify(ctx)), true)


func _main() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("go_to") else null


func _judged() -> int:
	var m := _main()
	var n = m.get("night") if m != null else null
	return (n._records as Array).size() if n != null and is_instance_valid(n) else 0


func _now() -> String:
	if get_tree().paused:
		return "暂停（设置菜单）"
	var m := _main()
	if m == null:
		return "加载中"
	if m.get("title") != null:
		return "开始菜单"
	var tut = m.get("tutorial")
	if tut != null and is_instance_valid(tut) and tut.get("active"):
		return "教学关"
	var n = m.get("night")
	if n == null or not is_instance_valid(n):
		return "过场（第 %d 页）" % int(m.get("page"))
	var f = n.get("feed")
	if f != null and f.get("choosing"):
		return "选回答"
	if n.get("_deciding"):
		return ("问话中" if f != null and f.get("talking") else "等你判") + "（第 %d 位）" % (_judged() + 1)
	return "过场（第 %d 页，第 %d 位前后）" % [int(m.get("page")), _judged() + 1]
