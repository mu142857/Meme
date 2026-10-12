extends Node

## 难度曲线检查（不进游戏）：每一天模拟 300 晚（先抽今夜快讯，再按快讯生成整晚的来访者），统计：
## 快讯几条、一晚几位、假货平均几处破绽、第一眼就是外貌不对的比例、外貌类 / 要用仪器的占比、
## 只能靠「没看快讯」认出来的假货、被快讯封锁（真的也要封）的真身、身上带「合法怪异」（今晚算正常）的真身。
## 跑法：Godot --headless --path . res://Scenes/curve_check.tscn

const TOOL_CATS := ["测温", "情绪", "关系"]


func _ready() -> void:
	Achievements.persist = false
	var gen := VisitorGen.new()
	print("天  快讯  来访  破绽  一眼外貌  外貌类  要用仪器  只靠快讯认  封锁的真身  合法怪异真身")
	for night_no in [1, 3, 7, 8, 11, 14, 15, 21, 22, 28, 35, 60]:
		Game.night = night_no
		var nights := 300
		var rules := 0
		var visitors := 0
		var fakes := 0
		var tells := 0
		var look_first := 0
		var look := 0
		var tool := 0
		var all_tells := 0
		var only_rule := 0
		var quarantined_real := 0
		var legal_real := 0
		var reals := 0
		for k in nights:
			Game.tonight = NightRules.roll(night_no, gen)
			rules += Game.tonight.size()
			for v: Dictionary in gen.night(Game.visitors_for(night_no), night_no, NightRules.memes_needed()):
				visitors += 1
				if not v.fake:
					reals += 1
					if NightRules.quarantined(str(v.meme)):
						quarantined_real += 1
					if v.read.get("flash", false) or v.act.get("lights_flicker", false):
						legal_real += 1
					continue
				fakes += 1
				var ids: Array = v.tells
				var rt: Array = v.get("rule_tells", [])
				tells += ids.size() + rt.size()
				if ids.is_empty() and not rt.is_empty():
					only_rule += 1
				if not ids.is_empty() and gen.find(ids[0]).get("obvious_look", false):
					look_first += 1
				for id: String in ids:
					var c := str(gen.find(id).cat)
					all_tells += 1
					if c in VisitorGen.LOOK_CATS:
						look += 1
					if c in TOOL_CATS:
						tool += 1
		var f := maxf(1.0, fakes)
		var at := maxf(1.0, all_tells)
		print("%2d  %4.1f  %4.1f  %4.2f   %3d%%     %3d%%    %3d%%      %3d%%       %4.2f/晚      %3d%%" % [night_no,
			rules / float(nights), visitors / float(nights), tells / f, roundi(look_first * 100.0 / f),
			roundi(look * 100.0 / at), roundi(tool * 100.0 / at), roundi(only_rule * 100.0 / f),
			quarantined_real / float(nights), roundi(legal_real * 100.0 / maxf(1.0, reals))])
	Game.tonight = []
	get_tree().quit()
