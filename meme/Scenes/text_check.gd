extends Node

## 文字抽查（不进游戏）：每种「问话 / 申请单 / 读数 / 单元」怪异，在每个能用的梗身上各生成一次，
## 把和真身不一样的回答、申请单栏目打印出来，看中文通不通、像不像破绽。
## 跑法：Godot --headless --path . res://Scenes/text_check.tscn

func _ready() -> void:
	var gen := VisitorGen.new()
	for a: Dictionary in gen.catalog:
		if not (a.has("talk") or a.has("form") or a.has("unit") or a.has("read")):
			continue
		if Anomaly.changes_look(a):
			continue
		print("== %s（%s）" % [a.id, a.name])
		for r: Dictionary in gen.roster:
			var base := gen._fresh(r)
			if not Anomaly.fits(a, base, 10):
				continue
			var v := gen.make_with(r, [a.id])
			var diffs := []
			for q: String in v.answers:
				if str(v.answers[q]) != str(base.answers.get(q, "")):   # 和真身比（真身也有外貌问题）
					diffs.append("%s → %s" % [q, v.answers[q]])
			for k: String in v.form:
				if str(v.form[k]) != str(r.form.get(k, "")):
					diffs.append("单.%s: %s → %s" % [k, r.form.get(k, ""), v.form[k]])
			for k in ["kind_override", "unit_override", "cam_backdrop_unit", "talk_speed", "talk_pause", "talk_interrupt"]:
				if v.has(k):
					diffs.append("%s=%s" % [k, v[k]])
			if not v.read.is_empty():
				diffs.append("read=%s" % [v.read])
			print("  %s: %s" % [r.meme, "；".join(diffs) if not diffs.is_empty() else "（没变化！）"])
			break
	get_tree().quit()
