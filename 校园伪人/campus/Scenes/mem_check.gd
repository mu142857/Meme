extends Node

## 内存检查（作者 2026-10-12：《不散》在手机上因为一次加载太多爆过内存）：
## 把所有梗、所有姿势、所有换特征的图，像监控里那样一位一位放上去、换姿势，一轮一轮地转；
## 每轮打一行：显存里的贴图、内存、资源个数。数字一轮比一轮涨 = 有东西没放掉。
## 跑法：Godot --path . res://Scenes/mem_check.tscn -- --rounds=8（要开窗口，headless 没有显存数字）

var gen := VisitorGen.new()
var feed: CctvFeed


func _ready() -> void:
	Achievements.persist = false
	feed = CctvFeed.new()
	$PageMonitors.add_child(feed)
	var rounds := 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rounds="):
			rounds = int(a.trim_prefix("--rounds="))
	await get_tree().process_frame
	print("轮  显存贴图MB  内存MB  资源个数  对象个数")
	await get_tree().process_frame
	print("0   %8.1f   %6.1f   %6d   %6d   （开始前：只有显示器这一页）" % [
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6,
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	for r in rounds:
		for base: Dictionary in gen.roster:
			var paths := [str(base.idle)] + Array(base.get("talk", []))
			for sw in base.get("swaps", []):                 # 换特征的整套图
				for k in sw.get("map", {}):
					paths.append(str(sw.map[k]))
			for p in base.get("fake_poses", []):
				paths.append(str(p))
			if base.has("loop"):
				for p in base.loop:
					paths.append(str(p))
			var v := gen.make(base, randf() < 0.5, 5)
			feed.set_visitor(v, false)
			for p: String in paths:
				if ResourceLoader.exists(p):
					feed.swap_pose(load(p))
					await get_tree().process_frame
			feed.clear_visitor()
			await get_tree().process_frame
		await get_tree().process_frame
		print("%d   %8.1f   %6.1f   %6d   %6d" % [r + 1,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6,
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			Performance.get_monitor(Performance.OBJECT_COUNT)])
	var held := []                                       # 最后还留在内存里的梗图（有人抓着没放）
	for dir in ["res://Art/memes/", "res://Art/memes/swap/", "res://Art/feed/", "res://Art/memes/shanshen_loop/"]:
		for f in DirAccess.get_files_at(dir):
			var path: String = dir + f.trim_suffix(".import")
			if path.ends_with(".png") and ResourceLoader.has_cached(path) and not path.get_file() in held:
				held.append(path.get_file())
	print("还在内存里的图：", held)
	get_tree().quit()
