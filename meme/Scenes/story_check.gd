extends Node

## 来访剧情检查（不进游戏、不写存档）：让牛来一次次来（第 2 次被封、其余放行），每次打印真身说什么、
## 同一次来的假货说什么（说错了带上破绽），最后打印档案上的来访记录和剧情成就有没有拿到。
## 跑法：Godot --headless --path . res://Scenes/story_check.tscn

func _ready() -> void:
	Achievements.persist = false
	Game.visits = {}
	var gen := VisitorGen.new()
	var base: Dictionary = gen.roster.filter(func(r: Dictionary) -> bool: return r.meme == "niulai")[0]
	for visit in range(1, 8):
		var real := gen.make(base, false, 9)
		var fake := gen.make(base, true, 9)
		print("第 %d 次  真身：%s" % [visit, real.greet])
		print("        假货：%s   %s" % [fake.greet, fake.get("rule_tells", [])])
		Story.note_visit(real, visit == 2)              # 第 2 次你把它封了
		print("        档案：%s" % Story.archive_line("niulai"))
	print("剧情成就 story_niulai：", Achievements.has("story_niulai"))
	get_tree().quit()
