extends SceneTree

## 预先算好梗图的几样东西，游戏里就不用从显卡把整张图读回来（网页上读回一张高清图会卡一下，开机时一口气读十几张更慢）：
## - 档案列表的马赛克缩略图（12×12）→ meme/Art/archive/thumbs/<梗 id>.png（Scenes/archive_ui.gd 的 _thumb）
## - 每张梗图四条边是不是被切掉（监控里贴着画面边站、拍立得底边对齐）→ meme/Data/edges.json
##   （Scenes/cctv_feed.gd 的 _edge_cut、Scenes/closeup.gd 的 _bottom_cut）
## - 像素美术每张图 8×8 的不透明格子 → meme/Data/alpha_grid.json（Shared/light_bake.gd 烘灯光用）
## 都从原始 PNG 算（不是导入后缩小过的），所以流畅模式的小图、清晰模式的大图用的是同一份。
## 换了梗图、加了新梗以后重跑：
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path meme -s ../美术/_工具/预算图.gd
## （路径相对 小游戏/meme/；跑完再 --import 一次让新缩略图导入）

const THUMB := 12          # 和 ArchiveUI.THUMB 一样
const EDGE_CUT := 0.25     # 和 CctvFeed.EDGE_CUT 一样


func _init() -> void:
	var edges := {}
	for path in _pngs("res://Art/memes"):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null or img.is_empty():
			continue
		var e := _edges(img)
		e["bottom2"] = _bottom2(img)
		edges[path] = e
	var f := FileAccess.open("res://Data/edges.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(edges, " ", true))
	f.close()
	# 流畅模式烘灯光用（Shared/light_bake.gd）：每张图 8×8 格子里哪些格子的中心是不透明的，64 个 0/1（一行一行）。
	# 运行时就不用把贴图从显卡读回来（网页上读一张就卡一下，切画质时一整页几十张）。
	var grids := {}
	for path in _pngs("res://Art"):
		if path.begins_with("res://Art/memes"):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGBA8)
		var bits := ""
		for y in 8:
			for x in 8:
				var px := Vector2i(int(img.get_width() * (x + 0.5) / 8.0), int(img.get_height() * (y + 0.5) / 8.0))
				bits += "1" if img.get_pixelv(px).a >= 0.5 else "0"
		grids[path] = bits
	var g := FileAccess.open("res://Data/alpha_grid.json", FileAccess.WRITE)
	g.store_string(JSON.stringify(grids, " ", true))
	g.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://Art/archive/thumbs"))
	var n := 0
	for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json")):
		var p := str(m.get("photo", ""))
		if p == "" or not FileAccess.file_exists(p):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		img.convert(Image.FORMAT_RGBA8)
		var used := img.get_used_rect()
		var cut := used.end.y >= img.get_height()        # 半身像：人在图的下边被截断，缩略图里也贴着底（校园版 2026-10-23）
		img = img.get_region(used)
		var k := float(THUMB) / maxf(img.get_width(), img.get_height())
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var out := Image.create(THUMB, THUMB, false, Image.FORMAT_RGBA8)
		var at := (Vector2i(THUMB, THUMB) - img.get_size()) / 2
		if cut:
			at.y = THUMB - img.get_height()
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
		out.save_png(ProjectSettings.globalize_path("res://Art/archive/thumbs/%s.png" % m.id))
		n += 1
	print("预算图：%d 张梗图的边，%d 张缩略图，%d 张像素图的格子" % [edges.size(), n, grids.size()])
	quit()


func _pngs(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out += _pngs(dir + "/" + d)
	return out


## 和 CctvFeed._edge_cut 一样：每条边看最靠边的 4 排，取最满的那一排，超过 EDGE_CUT 算切掉了。
func _edges(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var r := {}
	for side in ["bottom", "top", "left", "right"]:
		var best := 0.0
		for d in 4:
			var n := 0
			var total := 0
			var along := w if side == "top" or side == "bottom" else h
			for i in range(0, along, maxi(1, along / 64)):
				var p: Vector2i
				match side:
					"bottom": p = Vector2i(i, h - 1 - d)
					"top": p = Vector2i(i, d)
					"left": p = Vector2i(d, i)
					_: p = Vector2i(w - 1 - d, i)
				total += 1
				if img.get_pixelv(p).a > 0.2:
					n += 1
			best = maxf(best, float(n) / total)
		r[side] = best > EDGE_CUT
	return r


## 和 Closeup._bottom_cut 一样：倒数第二排有四分之一以上不透明。
func _bottom2(img: Image) -> bool:
	var n := 0
	var total := 0
	for x in range(0, img.get_width(), maxi(1, img.get_width() / 64)):
		total += 1
		if img.get_pixel(x, img.get_height() - 2).a > 0.2:
			n += 1
	return float(n) / total > 0.25
