extends SceneTree

## 网页版分出去的两个包（Shared/packs.gd 在游戏里下载、装上），bilibili/export_web.sh 调：
##   Godot --headless --path <工程> -s bilibili/打包.gd -- music <输出.pck>
##       背景音乐：Audio/music/ 每个音频的导入说明（.import，主包里没有）+ 导入好的音频数据
##   Godot --headless --path <按 1024 导入的工程拷贝> -s bilibili/打包.gd -- hd <输出.pck>
##       高清梗图：只放 Art/memes/ 导入好的贴图数据。路径和主包里 512 的那份一样（导入文件名只跟原图路径有关），
##       装包时盖掉小图；导入说明主包里已经有了，不放。
## 不用 Godot 的「导出资源包」：那样会顺带塞进整个工程的设置、脚本索引，工程一改包就变（玩家又得重下 9MB 音乐），
## 而高清包是覆盖着装的，旧包里的工程设置还会盖掉新版本的。这里只放该放的文件，内容不变包就不变。

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := args[0]
	var out := args[1]
	var imports := []
	if kind == "music":
		for f in DirAccess.get_files_at("res://Audio/music"):
			if f.ends_with(".import"):
				imports.append("res://Audio/music/" + f)
	else:
		imports = _imports("res://Art/memes")
	imports.sort()
	var pck := PCKPacker.new()
	pck.pck_start(out)
	var n := 0
	for imp: String in imports:
		var cfg := ConfigFile.new()
		if cfg.load(imp) != OK or not cfg.has_section_key("remap", "path"):
			continue
		var data := str(cfg.get_value("remap", "path"))
		if kind == "music":
			pck.add_file(imp, ProjectSettings.globalize_path(imp))
		pck.add_file(data, ProjectSettings.globalize_path(data))
		n += 1
	pck.flush()
	print("打包 %s：%d 个 → %s" % [kind, n, out])
	quit()


func _imports(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png.import"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out += _imports(dir + "/" + d)
	return out
