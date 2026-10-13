extends Node

## 录宣传视频的素材（不进游戏，不写存档、不弹成就）：开 main.tscn，按台本替你演一段，Movie Maker 逐帧录下来。
## 跑法：Godot --path . --write-movie <out.avi> --fixed-fps 60 --resolution 1920x1080 --windowed res://录制/录制.tscn -- --clip=<段名> --no-tutorial
## 段名：
##   montage  开场快切（约 3 秒）：按梗分组快速换假货，最后停在正常的大笑奶龙上
##   nailong_fakes 假奶龙快切：奶龙能套的看得见的怪异挨个来一遍（硬切），最后几个叠两三种越来越离谱；右边一直开着大笑奶龙的档案
##   showcase 美术展示（结尾用）：开机进开始菜单 → 八个梗真身挨个自报家门（右边档案跟着翻）→ 第二页仪器墙、
##            便利贴、照片、分区对照表、奶龙写真 → 原图透镜照出假 14 酱 → 给牛妈妈打电话 → 回第一页关机关灯
##   cover    视频封面的底图（截一张 png 到 --out=）：监控里奶龙抱头大笑但没嘴、眼睛发红光，读数「未识别到人脸」，
##            封存盖掀开；右边档案电脑开着大笑奶龙（照片里是有嘴的）
##   archive  档案电脑：首页 → 大笑奶龙详情页 → 三个标签各停一会儿
##   boot     开机：显示器闪、蓝屏进度条、切到走廊
##   nailong  奶龙：进门识别 → 问「你认识原版奶龙吗？」→ 一笑嘴就没了（站着的时候有嘴）→ 封存
##   shanshen_f 闪身步（禁区版）：同上，但它闯进了禁区 F（背后墙上的大黑影），而且一直在发抖
##   shanshen 闪身步：进门识别（人类），影子大得不正常 → 第二页情绪扫描仪、测温枪都正常 → 回来问话，它说自己就是伪人 → 封存
## 背景音乐静音（剪辑时自己配），音效照常。窗口最小化着录（加 --minimized，脚本里 --force-draw 强制每帧画）。

const SHANSHEN_LINE := "老子就是伪人，你放不放我进去吧！"

var is_driver := false
var main: Node
var gen: VisitorGen
var p1: Node


func _ready() -> void:
	if not is_driver:
		Achievements.persist = false
		Cloud.run = {}
		for it: Dictionary in Achievements.LIST:      # 全算拿过了：录的时候不会滑下来「成就解锁」
			Achievements.got[it.id] = true
		Game.following = true
		Game.mumu_done = true
		Game.mumu_gift_done = true
		Game.night = 6                                  # 测温枪（3）、情绪扫描仪（5）都解锁了
		if "--clip=showcase" in OS.get_cmdline_user_args():   # 美术展示：仪器全解锁（电话 7、透镜 10），墙上挂奶龙写真
			Game.night = 10
			Game.owned["nailong_photo"] = 1
		var d: Node = load("res://录制/录制.gd").new()
		d.is_driver = true
		d.name = "录制"
		get_tree().root.add_child.call_deferred(d)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/main.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await get_tree().process_frame
	main = get_tree().current_scene
	gen = main.night.gen
	p1 = main.get_node("PageMonitors")
	main.music.process_mode = Node.PROCESS_MODE_DISABLED   # 背景音乐停住（音效和音乐同一条总线，不能整条静音）
	var music_bus := AudioServer.get_bus_index(&"Music")    # 设置里音乐调成 0 的话，雪花、警报、脚步也跟着没了：录的时候按音效的音量打开
	var sound_bus := AudioServer.get_bus_index(&"Sound")
	AudioServer.set_bus_mute(music_bus, false)
	AudioServer.set_bus_mute(sound_bus, false)
	AudioServer.set_bus_volume_db(music_bus, 0.0)
	AudioServer.set_bus_volume_db(sound_bus, 0.0)
	var clip := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			clip = a.trim_prefix("--clip=")
	if clip != "boot":
		await _wait(0.5)
	if clip == "montage":                              # 先把监控切到第一组的单元，免得开头是开场的空走廊
		main.feed.set_visitor(_real(GROUPS[0]), false)
		await _wait(0.5)
	match clip:
		"montage": await _montage()
		"nailong_fakes": await _nailong_fakes()
		"showcase": await _showcase()
		"cover": await _cover()
		"archive": await _archive()
		"boot": await _boot()
		"nailong": await _nailong()
		"shanshen": await _shanshen()
		"shanshen_f": await _shanshen(true)
		_: push_error("录制：没有这一段 " + clip)
	get_tree().quit()


## 窗口看不见的时候（被挡住、在别的桌面、最小化）macOS 版 Godot 不画，Movie Maker 就录不到帧：每帧自己强制画一遍。
func _process(_d: float) -> void:
	if not is_driver or main == null:
		return
	if "--force-draw" in OS.get_cmdline_user_args():
		RenderingServer.force_draw(false)


func _base(meme: String) -> Dictionary:
	for r: Dictionary in gen.roster:
		if r.meme == meme:
			return r
	return {}


func _real(meme: String) -> Dictionary:
	var v := gen._fresh(_base(meme))
	v.erase("greet")
	v.act["offset_x"] = 0.0
	v.act["scale_mul"] = 1.0
	return v


# ---------------------------------------------------------------------------

## 开场快切（约 3 秒）：按梗分组，同一个梗连着换 PER_GROUP 个假货（硬切，不花屏），换梗时才花一下；
## 每个停 HOLD_FRAMES 帧。只挑一眼就看得出来的怪异（STRONG 里的）。最后停在正常的大笑奶龙上。
const HOLD_FRAMES := 5
const PER_GROUP := 3
const GROUPS := ["niulai", "shisan", "dingdong", "bigdog", "kangaroo", "maodie", "shanshen", "nailong"]
const STRONG := ["eye_glow", "eye_hollow", "eye_white", "eye_tears", "mouth_dark", "hue_0", "gray", "invert", "channel_swap",
	"tint_", "upside", "warp_long", "squash", "melt", "slices", "stain_", "stripes_", "spots_", "cracks", "holes",
	"static_skin", "twin", "near", "ceiling", "red_light"]   # 重影、发光边、碎点污渍缩小了看不出来，不要


func _montage() -> void:
	var picks := gen.catalog.filter(func(a: Dictionary) -> bool:
		return STRONG.any(func(p: String) -> bool: return str(a.id).begins_with(p)) and not "碎点" in str(a.id))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for meme: String in GROUPS:
		var base := _base(meme)
		var probe := gen._fresh(base)
		var pool := picks.filter(func(a: Dictionary) -> bool:
			return Anomaly.fits(a, probe, 10) and not (base.get("small_face", false) and a.cat in ["眼睛", "嘴"]))
		var used := {}
		for k in PER_GROUP:
			var ids := []
			if k == 0 and not base.get("swaps", []).is_empty():
				ids.append("detail_swap")             # 每组第一个换招牌特征（没嘴、角没了……）
			var a: Dictionary = pool[rng.randi() % pool.size()]
			for tries in 10:
				if not used.has(str(a.group)):
					break
				a = pool[rng.randi() % pool.size()]
			used[str(a.group)] = true
			ids.append(str(a.id))
			var v := gen.make_with(base, ids)
			v.erase("greet")
			v.act["offset_x"] = 0.0
			print("快切 ", meme, " ", ids)
			main.feed.set_visitor(v, false)
			for tw in get_tree().get_processed_tweens():   # 换梗：直接跳到最花的那一下换上，再自己淡掉；同一个梗：硬切，花屏直接跳到头
				tw.custom_step(CctvFeed.BURST_TIME * 0.5 if k == 0 else 1.0)
			for f in HOLD_FRAMES + (3 if k == 0 else 0):
				await get_tree().process_frame
	main.feed.set_visitor(_real("nailong"), true)       # 最后停在正常的大笑奶龙上
	await _wait(8.0)


## 假奶龙快切：右边档案电脑开着大笑奶龙，监控里奶龙的假货一个个硬切（每个停 FAKE_FRAMES 帧）。
## 先是每种看得见的怪异各来一个（招牌特征换图那三种也各来一个），最后 COMBOS 个叠两三种，越来越离谱。最后停回正常奶龙。
const FAKE_FRAMES := 6
const COMBOS := 12
## 静止画面里看不出来的（时间、节奏、只在说话时才有的、一会儿才动的），和缩小了看不出来的
const UNSEEN := ["time_back", "time_freeze", "rec_off", "turn_talk", "talk_vanish", "frozen_loop", "loop_fast", "fast_breath",
	"creep", "no_shadow", "shadow_side", "shadow_wander", "wander", "slide", "sway", "flicker", "teleport", "scale_pulse", "pulse",
	"eye_pulse", "outline_", "static_burst", "lights_dim", "tilt_", "lean_", "shake", "jitter_size", "bob", "spin", "detail_swap"]


func _nailong_fakes() -> void:
	var base := _base("nailong")
	var probe := gen._fresh(base)
	var ar: Control = p1.archive
	for i in ar.memes.size():
		if ar.memes[i].id == "nailong":
			ar.show_detail(i)
	var singles := gen.catalog.filter(func(a: Dictionary) -> bool:
		var id := str(a.id)
		return (a.has("fx") or a.has("act")) and Anomaly.fits(a, probe, 10) and not id.ends_with("_s") and not "碎点" in id \
			and not a.cat in ["眼睛", "嘴"] \
			and not UNSEEN.any(func(p: String) -> bool: return id.begins_with(p)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var list := []                                     # 每一个：怪异 id 的数组
	for a: Dictionary in singles:
		list.append([str(a.id)])
	for i in list.size():                              # 打乱，免得同一类（一串眼睛、一串污渍）挨在一起
		var j := rng.randi_range(i, list.size() - 1)
		var t = list[i]
		list[i] = list[j]
		list[j] = t
	for s: Dictionary in base.get("swaps", []):         # 没嘴、手脚变红、肚皮白块没了：各来一个，插在前面
		list.insert(rng.randi_range(0, mini(10, list.size())), ["swap:" + str(s.id)])
	var strong := singles.filter(func(a: Dictionary) -> bool: return a.get("obvious", false) or a.get("obvious_look", false))
	for c in COMBOS:                                   # 最后叠两三种
		var groups := {}
		var ids := []
		for k in 2 + int(c >= COMBOS / 2):
			for tries in 20:
				var a: Dictionary = strong[rng.randi() % strong.size()]
				if not VisitorGen._clash(a, groups):
					VisitorGen._take(a, groups)
					ids.append(str(a.id))
					break
		list.append(ids)
	print("假奶龙快切 %d 个" % list.size())
	main.feed.set_visitor(_real("nailong"), false)
	await _wait(0.3)
	p1.set_readout("识别类型:实体")
	await _wait(1.0)
	for ids: Array in list:
		var v: Dictionary
		if str(ids[0]).begins_with("swap:"):
			v = _real("nailong")
			v.fake = true
			for s: Dictionary in v.get("swaps", []):
				if "swap:" + str(s.id) == ids[0]:
					v.idle = s.map.get(v.idle, v.idle)
					v.talk = v.talk.map(func(p: String) -> String: return s.map.get(p, p))
					if s.id == "nomouth":                  # 没嘴要张嘴笑才看得出来
						v.idle = s.map.get("res://Art/memes/nailong.png", v.idle)
		else:
			v = gen.make_with(base, ids)
			v.erase("greet")
			v.act["offset_x"] = 0.0
		main.feed.set_visitor(v, false)
		for tw in get_tree().get_processed_tweens():   # 硬切：花屏直接跳到头
			tw.custom_step(1.0)
		for f in FAKE_FRAMES:
			await get_tree().process_frame
	main.feed.set_visitor(_real("nailong"), false)
	for tw in get_tree().get_processed_tweens():
		tw.custom_step(1.0)
	await _wait(3.0)


## 美术展示（结尾用）：把游戏里好看的东西一路过一遍，一条连续的镜头，剪的时候自己挑。
const PARADE := ["niulai", "shisan", "dingdong", "bigdog", "maodie", "kangaroo", "pipa", "nailong"]


func _showcase() -> void:
	var feed: CctvFeed = main.feed
	var ar: Control = p1.archive
	# 开机 → 开始菜单
	main._show_title()
	await main._boot()
	await _wait(6.0)
	var t: Control = main.title                         # 不真的开局：菜单淡掉就行
	t.locked = true
	var tw := t.create_tween()
	tw.tween_property(t, "modulate:a", 0.0, 0.4)
	await tw.finished
	t.queue_free()
	main.title = null
	main._nav.enabled = true
	main._nav.set_exits(main.PAGES[1].exits, main.PAGES[1].at)
	await _wait(0.6)
	# 八个梗挨个出场，自报家门；右边档案跟着翻到它
	for meme: String in PARADE:
		var v := _real(meme)
		feed.set_visitor(v, true)
		for i in ar.memes.size():
			if ar.memes[i].id == meme:
				ar.show_detail(i)
		await _wait(1.6)
		feed.ask("报上名来。")
		await feed.answered
		await _wait(0.4)
	# 假 14 酱站进来（给透镜照），去第二页
	var fake := gen.make_with(_base("shisan"), ["detail_swap", "eye_hollow"])
	fake.erase("greet")
	feed.set_visitor(fake, false)
	await _wait(1.0)
	await main.go_to(2)
	await _wait(3.0)
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Data/rules.json")).items
	var it: Dictionary = rules.Note1
	main.closeup.show_note(str(it.title), it.lines, str(it.color))
	await _wait(3.5)
	main.closeup.close()
	await _wait(0.8)
	it = rules.Note5
	main.closeup.show_photo("res://Art/feed/feed_corridor_%s.png" % it.unit, str(it.meme), it.caption)
	await _wait(3.5)
	main.closeup.close()
	await _wait(0.8)
	main.closeup.show_units(JSON.parse_string(FileAccess.get_file_as_string("res://Data/units.json")))
	await _wait(3.5)
	main.closeup.close()
	await _wait(0.8)
	main.closeup.show_pinup()
	await _wait(3.5)
	main.closeup.close()
	await _wait(0.8)
	# 原图透镜：圈慢慢挪到脸上，一照，圆里是一团噪点（AI 仿冒）
	main._open_tool(&"lens")
	var lv: LensView = main._tool_view
	await _wait(0.6)
	var from := Vector2(240, 200)
	var to := Vector2(150, 95)
	for i in 50:
		lv.debug_point = from.lerp(to, ease(float(i + 1) / 50.0, -2.0))
		lv._ring.queue_redraw()
		await get_tree().process_frame
	await _wait(0.6)
	lv._shine()
	await _wait(4.5)
	lv.close()
	await _wait(0.8)
	# 电话：牛来站进来，打给牛妈妈
	var nl := _real("niulai")
	feed.set_visitor(nl, false)
	await _wait(0.5)
	main._open_tool(&"phone")
	var pv: PhoneView = main._tool_view
	await _wait(1.0)
	if not nl.contacts.is_empty():
		pv._dial(nl.contacts[0])
	await _wait(7.0)
	pv.close()
	await _wait(0.8)
	# 回第一页，关机关灯
	await main.go_to(1)
	await _wait(2.5)
	await main.end_night()
	await _wait(3.0)


## 视频封面的底图：摆好一个画面，截一张 png（--out=路径），不录视频也行。
func _cover() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var plain := "--plain" in OS.get_cmdline_user_args()   # --plain：正常的大笑奶龙（抱头、张嘴），不套怪异
	var v := _real("nailong") if plain else gen.make_with(_base("nailong"), ["eye_glow_0"])
	v.erase("greet")
	v.act["offset_x"] = 0.0
	v.act["scale_mul"] = 1.0
	v.act["breath"] = 0.0
	for a in OS.get_cmdline_user_args():                # --scale=1.5：奶龙放大（手机上看得清）
		if a.begins_with("--scale="):
			v.act["scale_mul"] = float(a.get_slice("=", 1))
	var head := "res://Art/memes/nailong_head.png"
	v.idle = head
	for s: Dictionary in v.get("swaps", []):
		if s.id == "nomouth" and not plain:
			v.points[s.map[head]] = v.points[head]
			v.idle = s.map[head]
	main.feed.set_visitor(v, false)
	for tw in get_tree().get_processed_tweens():
		tw.custom_step(1.0)
	var ar: Control = p1.archive
	for i in ar.memes.size():
		if ar.memes[i].id == "nailong":
			ar.show_detail(i)
	await _wait(1.0)
	p1.set_readout("未识别到人脸")
	for a in OS.get_cmdline_user_args():                # --down=90：整只往下挪（游戏像素），放大以后脸回到画面中间、腿出画
		if a.begins_with("--down="):
			main.feed._holder.position.y += float(a.get_slice("=", 1))
	if "--clean" in OS.get_cmdline_user_args():          # --clean：去掉机位、单元、时间、REC（封面上都是干扰）
		main.feed._cam.visible = false
		main.feed._rec.modulate.a = 0.0
	if not plain:
		p1.seal_open = true
		p1.get_node("CCTV/SealOpen").visible = true
	await _wait(0.5)
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)


## 档案电脑：首页停一会儿 → 打开大笑奶龙 → 档案、备注、数值三个标签各停一会儿。监控里站着正常的奶龙。
func _archive() -> void:
	main.feed.set_visitor(_real("nailong"), true)
	var ar: Control = p1.archive
	ar.reset_home()
	await _wait(2.0)
	for i in ar.memes.size():
		if ar.memes[i].id == "nailong":
			Sfx.play(main, &"key")
			ar.show_detail(i)
	await _wait(5.0)
	for t in [1, 2, 0]:
		Sfx.play(main, &"key")
		ar._set_tab(t)
		await _wait(4.0)


## 开机：跟游戏开场一样（黑屏 → 监控屏闪 → 蓝屏进度条 → 走廊），开完停在空走廊上。
func _boot() -> void:
	await main._boot()
	await _wait(4.0)


## 奶龙：站着、平时都是原图（有嘴）；只有开口笑的那几帧换成没嘴的。笑完那一下之后它就一直没嘴了，再停一会儿，掀盖封存。
func _nailong() -> void:
	var v := _real("nailong")
	var swap: Dictionary = {}
	for s: Dictionary in v.get("swaps", []):
		if s.id == "nomouth":
			swap = s.map
	v.talk = v.talk.map(func(p: String) -> String: return swap.get(p, p))
	v.fake = true
	await main.feed.preview_unit(v)
	await main.feed.arrive(v)
	await _wait(6.0)                                    # 识别读数走完，留时间口播
	await _ask("你认识原版奶龙吗？")
	main.feed.laugh(2)                                  # 再多笑两遍，素材长一点
	while main.feed.talking:
		await get_tree().process_frame
	main.feed.swap_pose(load(swap.get(v.idle, v.idle)))   # 笑完：站着也没嘴了
	await _wait(5.0)
	await _seal()


## 闪身步：一进来影子就大得不正常；去第二页用情绪扫描仪、测温枪，读数都正常；回来问话，它自己说是伪人；封存。
func _shanshen(forbidden := false) -> void:
	var v := _real("shanshen")
	if forbidden:                                       # 闯进禁区 F：背后墙上投出一个大得多、慢慢晃的黑影；人一直在发抖
		v["unit_override"] = Game.FORBIDDEN
		v.act["shake"] = 3.0
	else:
		v.act["shadow_big"] = true
	v.fake = true
	v.voice = ""                                        # 那句台词你自己配
	v.answers["你要去哪？"] = SHANSHEN_LINE
	await main.feed.preview_unit(v)
	await main.feed.arrive(v)
	await _wait(7.0)
	await main.go_to(2)
	await _wait(2.0)
	main._open_tool(&"scanner")
	await _wait(7.0)
	main._tool_view.close()
	await _wait(1.0)
	main._open_tool(&"thermometer")
	var tv: TempView = main._tool_view
	await _wait(1.0)
	for k in 3:                                         # 准星对着它身上，测三次
		var at: Vector2 = tv._body.global_position + Vector2(randf_range(-6, 6), -tv._body.get_rect().size.y * tv._body.scale.y * (0.35 + 0.1 * k))
		await _aim(at, 0.6)
		tv._measure(at)
		await _wait(1.6)
	await _wait(3.0)
	tv.close()
	await _wait(1.0)
	await main.go_to(1)
	await _wait(3.0)
	await _ask("你要去哪？")
	await _wait(2.5)
	await _seal()


# ---------------------------------------------------------------------------

## 点开问话列表停一下，再问。等它答完。
func _ask(q: String) -> void:
	var feed: CctvFeed = main.feed
	feed.toggle_menu()
	await _wait(1.2)
	feed.ask(q)
	await feed.answered


## 掀盖 → 停一下 → 按下去 → 监控屏「无信号 / 清除成功」→ 再停一会儿。
func _seal() -> void:
	p1._press_seal()
	await _wait(1.0)
	p1._press_seal()
	await main.feed.capture(true)
	await _wait(3.0)


## 鼠标慢慢挪到 at（测温枪的准星跟着鼠标）。不动真鼠标：往视口里塞假的鼠标移动（480×270 的坐标）。
var _mouse := Vector2(250, 140)


func _aim(at: Vector2, secs: float) -> void:
	var from := _mouse
	var n := int(secs * 60.0)
	for i in n:
		_mouse = from.lerp(at, float(i + 1) / n)
		var e := InputEventMouseMotion.new()
		e.position = _mouse
		e.global_position = _mouse
		get_viewport().push_input(e, true)
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout
