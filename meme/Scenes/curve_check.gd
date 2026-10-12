extends Node

## 难度曲线检查（不进游戏）：每一天造 400 个假货，统计平均几处破绽、第一眼就能看出外貌不对的比例、
## 外貌类 / 要查的类各占多少、要用仪器（测温、情绪、电话）才查得出的占多少。
## 跑法：Godot --headless --path . res://Scenes/curve_check.tscn

const TOOL_CATS := ["测温", "情绪", "关系"]


func _ready() -> void:
	var gen := VisitorGen.new()
	print("天  破绽  一眼外貌  外貌类  要查的类  要用仪器")
	for night_no in [1, 2, 3, 4, 5, 7, 9, 11, 14, 20]:
		var tells := 0
		var look_first := 0
		var look := 0
		var subtle := 0
		var tool := 0
		var n := 400
		for i in n:
			var base: Dictionary = gen.roster[i % gen.roster.size()]
			var v := gen.make(base, true, night_no)
			tells += v.tells.size()
			var ids: Array = v.tells
			if not ids.is_empty() and gen.find(ids[0]).get("obvious_look", false):
				look_first += 1
			for id: String in ids:
				var c := str(gen.find(id).cat)
				if c in VisitorGen.LOOK_CATS:
					look += 1
				else:
					subtle += 1
				if c in TOOL_CATS:
					tool += 1
		var all := maxf(1.0, look + subtle)
		print("%2d  %.2f   %3d%%     %3d%%    %3d%%      %3d%%" % [night_no, tells / float(n), look_first * 100 / n,
			roundi(look * 100.0 / all), roundi(subtle * 100.0 / all), roundi(tool * 100.0 / all)])
	get_tree().quit()
