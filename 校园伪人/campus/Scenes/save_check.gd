extends Node

## 存档检查（不进游戏、不写真存档）：把一局的状态存下来 → 走一遍 JSON（和从文件、云端读回来一样）→ 清空 → 读回去，逐项对比。
## 跑法：Godot --headless --path . res://Scenes/save_check.tscn

func _ready() -> void:
	Achievements.persist = false
	Game.night = 9
	Game.coins = 13
	Game.warnings = 4
	Game.judged = 41
	Game.correct = 35
	Game.bought = {"fake_id": 1, "lookscan": 2}
	Game.owned = {"pinup": 1}
	Game.mumu_done = true
	Game.perfect_streak = 2
	Game.cycle_judged = 41
	Game.cycle_correct = 35
	var want := {}
	for k: String in Cloud.RUN_KEYS:
		want[k] = Game.get(k)
	Cloud.save_run()
	Cloud.run = JSON.parse_string(JSON.stringify(Cloud.run))
	Game.reset_run()
	Cloud.run = JSON.parse_string(JSON.stringify(want))     # reset_run 会清掉存档：放回去再读
	print("has_run=", Cloud.has_run(), " run_night=", Cloud.run_night())
	Cloud.load_run()
	var bad := 0
	for k: String in Cloud.RUN_KEYS:
		var got = Game.get(k)
		if str(got) != str(want[k]) or typeof(got) != typeof(want[k]):
			print("不一样：", k, " 存的 ", want[k], " 读回 ", got)
			bad += 1
	print("存档检查：%d 项，%d 项不一样" % [Cloud.RUN_KEYS.size(), bad])
	get_tree().quit()
