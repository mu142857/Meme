extends Node
## 复查：前两晚的假货是不是每个都带一个一眼能看出来的外貌怪异（obvious_look），再按梗各列几个抽到的样子。
## 跑法：Godot --headless --path . res://Scenes/obvious_check.tscn
func _ready() -> void:
	var gen := VisitorGen.new()
	var total := 0
	var ok := 0
	var samples := {}
	for night_no in [1, 2]:
		for i in 400:
			var r: Dictionary = gen.roster[i % gen.roster.size()]
			var v := gen.make(r, true, night_no)
			total += 1
			if v.tells.any(func(id: String) -> bool: return gen.find(id).get("obvious_look", false)):
				ok += 1
			else:
				print("没有外貌怪异：%s 第%d晚 %s" % [r.label, night_no, gen.describe(v)])
			var list: Array = samples.get_or_add(r.label, [])
			if list.size() < 4:
				list.append(gen.describe(v))
	print("前两晚假货带明显外貌怪异：%d / %d" % [ok, total])
	for label: String in samples:
		print("%s：%s" % [label, " ｜ ".join(samples[label])])
	get_tree().quit()
