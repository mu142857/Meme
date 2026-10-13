extends Node

## 卡顿探针（只给机器人试玩用，Scenes/*_check.* 不进正式包）：每一帧量一次距上一帧多久，
## 超过 LIMIT 毫秒就记一笔：多久、第几天、当时机器人在干什么（PlaythroughBot.phase）、
## 这一帧新载了多少显存 / 多了多少对象和资源（多半就是在这一帧载东西）。
## 网页上跑法：导出带 playthrough 的包，GODOT_CONFIG.args 填 ["res://Scenes/playthrough.tscn", "--", "--speed=2"]，
## 浏览器控制台里搜 HITCH；机器人结束时（或每天结束）打印按时长排好的前 30 笔（HITCH TOP）。

const LIMIT := 40.0      # 毫秒

var _last := 0
var _tex := 0.0
var _obj := 0.0
var _res := 0.0
var hits: Array = []
var _win_start := 0      # 每 10 秒打一行帧数（FPS 平均、最慢一帧）
var _win_frames := 0
var _win_worst := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = Time.get_ticks_usec()
	_win_start = _last
	_sample()


func _sample() -> void:
	_tex = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	_obj = Performance.get_monitor(Performance.OBJECT_COUNT)
	_res = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var obj := Performance.get_monitor(Performance.OBJECT_COUNT)
	var res := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	_win_frames += 1
	_win_worst = maxf(_win_worst, ms)
	if now - _win_start > 10000000:
		var bot := get_tree().root.get_node_or_null("PlaythroughBot")
		print("FPS %.1f  最慢 %.0f ms  第%d天  %s" % [_win_frames / ((now - _win_start) / 1e6), _win_worst, Game.night,
				str(bot.get("phase")) if bot != null else ""])
		_win_start = now
		_win_frames = 0
		_win_worst = 0.0
	if ms > LIMIT:
		var bot := get_tree().root.get_node_or_null("PlaythroughBot")
		var phase := str(bot.get("phase")) if bot != null else ""
		var main := get_tree().current_scene
		var who := ""
		if main != null and main.get("night") != null and main.night.current is Dictionary:
			who = str(main.night.current.get("meme", ""))
		var line := "HITCH %4.0f ms  第%d天  %s  来访:%s  显存+%.0fKB 对象%+d 资源%+d" % [
			ms, Game.night, phase, who, (tex - _tex) / 1024.0, int(obj - _obj), int(res - _res)]
		print(line)
		hits.append([ms, line])
	_tex = tex
	_obj = obj
	_res = res


func report() -> void:
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("HITCH TOP（共 %d 次超过 %d ms）" % [hits.size(), int(LIMIT)])
	for h in hits.slice(0, 30):
		print("HITCH TOP ", h[1])
