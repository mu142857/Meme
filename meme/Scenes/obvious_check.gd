extends Node
## 复查：前两晚的假货是不是每个都带一个 obvious 怪异。跑法：Godot --headless --path . res://Scenes/obvious_check.tscn
func _ready() -> void:
	var gen := VisitorGen.new()
	var total := 0
	var ok := 0
	for night_no in [1, 2]:
		for i in 400:
			var r: Dictionary = gen.roster[i % gen.roster.size()]
			var v := gen.make(r, true, night_no)
			total += 1
			if v.tells.any(func(id: String) -> bool: return gen.find(id).get("obvious", false)):
				ok += 1
	print("前两晚假货带明显怪异：%d / %d" % [ok, total])
	get_tree().quit()
