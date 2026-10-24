class_name NightMusic
extends Node

## 背景音乐。Main 下面一个。全在 Music 总线上（设置里的「音乐」）：这个游戏里除了按钮的咔哒和来访者说话，都算音乐。
## 放哪一首看 set_unit（Main 按情况叫）：
##   "original"  原版：开始菜单、一晚结束的字卡和商店。作者最喜欢的那版远处的老唱片（降调、走音、远、暗）
##   "A"～"E"    一局里，跟着监控画面切到的单元走（接 CctvFeed.unit_changed）：
##     A、B、C、E  各一版远处的老唱片：A 隔壁屋的小收音机、B 又高又薄飘在回声里、C 隔着墙又慢又沉、E 倒着放
##                 唱片上都垫一层黑胶的沙沙声。这些都是 Audio/music/make_music.py 从作者的循环.wav 做的
##     D           紧张声（作者说「非常帅」的那套），材料都是这个游戏自己的：
##                 切进来：唱机断电，正在放的唱片音高往下掉、慢慢停住（TAPE_*），沙沙声也一起停
##                 drone  这张唱片自己被拉长成一片暗音（tension_drone.mp3），慢慢一起一伏
##                 ghost  走廊里那一位档案里那个梗的声音，拉成低语（ghost_<梗>.mp3），过一会儿才渗出来；
##                        按档案的梗取（visitor.meme），假货换了声音也一样，不漏答案。没有声音样本的梗、没人时没有
##                 声呐    人脸识别「咚」的一声（Sfx scan_ping），没人时隔得远，有人时它待得越久越密
##                 隔一阵  停住的唱片自己跳针、倒放的一小段唱片、一下雪花，随机一个
##                 切出去：唱机重新转起来（新单元的唱片音高从低滑回正常）
##     F           禁区：没有唱片、没有沙沙声，只有《不散》原版的紧张声（照它的 DayMusic.found()）：
##                 低沉的脉动（tension_loop.wav，两条慢波一起一伏）、落在脉动拍上的钟表滴答（tiktak_loop.wav，同一帧开始）、
##                 像弓拉玻璃的长音（tension_glass.mp3，SoundLoop 叠着转）、隔一阵涨起来的一声或者远处一下闷响
## 换的时候：旧的在 SWITCH_OUT 秒里淡出，新的在 SWITCH_IN 秒里淡入（进出 D 区是唱机断电 / 重新转起来）。
## 所有唱片共用一条时间线（_frac：放到整首歌的几分之几）：它们都是同一首循环.wav 做的，只是快慢、空间不同，
## 所以换的时候新唱片接在同一首歌的同一个地方（E 是倒放的，从另一头数），交叉淡化的时候两版放的是同一段旋律，
## 像同一首歌换了个房间听，不会从头开始。在 D、F 区（没有唱片）时这条时间线照原版的速度照样往前走。
## 人物主题曲（校园版，作者 2026-10-23）：某些人站在校门口时，唱片淡下去，换成他的歌（THEMES，按 visitor.people 找）；
## 人走了歌淡出、唱片回来。嘉豪来就放《嘉豪の小曲》（Friendships / Plain Jane，Audio/music/jiahao_song.mp3）；
## 嘉欣（四个都算，教学关冒充她的那个也是 people = 嘉欣）放同一首（作者：「很明显嘉欣也要嘉豪的音乐」）。
## 只有一个主题曲播放器：两人前后脚来不会叠成两首；同一首歌接着同一首（文件一样）就不重放、接着唱。
## play(fade)：淡入；stop(fade)：全部淡出（下一晚开机前：开机不要声音）。游戏暂停时照样放（但不出新的声呐、跳针、闷响）。
## 每次淡入淡出都按响度均匀地走（_curve）。长文件在网页上边解码边放（PLAYBACK_TYPE_STREAM）。

const DIR := "res://Audio/music/"
const ORIGINAL := "original"
const RECORDS := {"original": "original.mp3", "A": "unit_A.mp3", "B": "unit_B.mp3", "C": "unit_C.mp3", "E": "unit_E.mp3"}
const REVERSED := "E"          # 倒着放的那张：共用时间线从另一头数
const TENSE := "D"
const ZONE := "F"
const BUS: StringName = &"Music"
const THEMES := {"嘉豪": "jiahao_song.mp3", "嘉欣": "jiahao_song.mp3"}   # visitor.people -> 主题曲
const THEME_DB := -10.0
const THEME_IN := 1.2
const THEME_OUT := 1.5
## 每张唱片压低多少（文件都和原曲一样响，平均 -17 dB，压到来访者说话（-19 dB 上下）底下）
const RECORD_DB := {"original": -12.0, "A": -12.0, "B": -14.0, "C": -10.0, "E": -12.0}
## 黑胶底噪：文件本身很轻（平均 -38 dB），抬一点
const VINYL_DB := 2.0
## 换的时候：旧的淡出、新的淡入各多久
const SWITCH_OUT := 1.5
const SWITCH_IN := 2.5
## D 区：唱机断电，音高在 TAPE_STOP 秒里掉到 TAPE_LOW；出 D 区时新唱片从 SPIN_FROM 在 SPIN_UP 秒里转回正常
const TAPE_STOP := 2.2
const TAPE_LOW := 0.3
const SPIN_FROM := 0.5
const SPIN_UP := 1.6
## D 区的底子：多响（文件和原曲一样响）、多久进来、多久退掉；自己 BREATH 秒一起一伏，最低压 BREATH_DB
const DRONE_DB := -12.0
const DRONE_IN := 3.0
const DRONE_OUT := 2.5
const BREATH := 13.0
const BREATH_DB := -6.0
## D 区梗的幽灵：多响（文件平均 -20 dB）、有人来了以后等几秒才渗出来、渗多久
const GHOST_DB := -14.0
const GHOST_DELAY := 5.0
const GHOST_IN := 8.0
## D 区的声呐：多响；切进来后第一声等几秒；有人时间隔从 PING_SLOW 秒在 PING_RAMP 秒里缩到 PING_FAST 秒，没人时一直 PING_SLOW
const PING_DB := -10.0
const PING_FIRST := 2.5
const PING_SLOW := 3.2
const PING_FAST := 1.3
const PING_RAMP := 60.0
const PING_WOBBLE := 0.03
## D 区隔多久（秒，随机）来一下跳针 / 倒放 / 雪花，各多响；第一次只等一半
const D_EVERY := Vector2(14.0, 30.0)
const D_EVENTS := {&"record_skip": -14.0, &"reverse_swell": -10.0, &"tension_static": -20.0}
## F 区（数值照《不散》DayMusic）：脉动多响、两条慢波（每条几秒一个来回）把它压低到最多 SWELL_DB
const TENSION_DB := -12.0
const SWELLS := Vector2(17.0, 7.3)
const SWELL_DB := -10.0
## F 区的滴答多响、比脉动晚多久才完全进来
const TICK_DB := -16.0
const TICK_IN := 6.0
## F 区的玻璃长音：多响、每份叠着淡入淡出多久、自己起伏多慢（秒）、最低压到多少
const GLASS_DB := -18.0
const GLASS_XFADE := 5.0
const GLASS_WAVE := 23.0
const GLASS_SWELL_DB := -12.0
## F 区隔多久（秒，随机）来一声涨起来的 / 闷响，多响；第一次只等一半
const RISE_EVERY := Vector2(20.0, 45.0)
const THUD_EVERY := Vector2(25.0, 60.0)
const RISE_DB := -10.0
const THUD_DB := -6.0
## 淡入淡出从这么低开始按响度均匀地走：直接拉波形的话，听起来像一直不动、最后突然没了
const FADE_FLOOR_DB := -40.0
const SILENT := -80.0

var unit := ORIGINAL

var _records := {}           # 唱片 -> 播放器
var _frac := 0.0             # 共用的时间线：整首歌放到几分之几（0～1）
var _pitch := {}             # 唱片（和 "vinyl"）-> 现在的转速（唱机断电 / 重新转起来）
var _vinyl: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _ghost: AudioStreamPlayer
var _tension: AudioStreamPlayer
var _ticks: AudioStreamPlayer
var _glass: SoundLoop
## 各层的量（0～1），由 _tween_to 慢慢推，_mix 每帧按它们算响度。
## 键：level（整体）、每张唱片、vinyl、D（底子）、ghost、F（禁区）、tick
var _amt := {"level": 0.0, "vinyl": 1.0, "D": 0.0, "ghost": 0.0, "F": 0.0, "tick": 0.0, "duck": 1.0, "theme": 0.0}
var _theme: AudioStreamPlayer
var _theme_file := ""
var _tweens := {}            # 量 -> 正在推它的 Tween
var _t := 0.0
var _swell_phase := Vector2.ZERO
var _meme := ""              # 走廊里那一位档案里的梗（"" = 没人）
var _stay := 0.0             # 那一位来了多久（D 区的声呐越来越密）
var _next_ping := 0.0
var _next_d := 0.0
var _last_d: StringName = &""
var _next_rise := 0.0
var _next_thud := 0.0
var _events: Array[Node] = []   # 还在响的一下一下的声音（离开 D / F 区、stop 时一起淡掉）


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for r: String in RECORDS:
		_records[r] = _player(RECORDS[r], true)
		_amt[r] = 0.0
		_pitch[r] = 1.0
	_pitch["vinyl"] = 1.0
	_vinyl = _player("vinyl.mp3", true)
	_drone = _player("tension_drone.mp3", true)
	_ghost = _player("", true)
	_theme = _player("", true)
	_tension = _player("tension_loop.wav", false)    # wav 按文件里写好的循环点转
	_ticks = _player("tiktak_loop.wav", false)
	_glass = SoundLoop.new()
	_glass.bus = BUS
	_glass.fade = GLASS_XFADE
	_glass.stream = _load("tension_glass.mp3")
	add_child(_glass)
	_swell_phase = Vector2(randf() * TAU, randf() * TAU)
	_amt[unit] = 1.0
	_mix()
	Packs.music_ready.connect(_reload)


## 网页版的背景音乐是后台下载的（Shared/packs.gd）：下好以后把还空着的唱片都装上，正在放的那一段接着响起来。
func _reload() -> void:
	for r: String in RECORDS:
		_fill(_records[r], RECORDS[r], true)
	_fill(_vinyl, "vinyl.mp3", true)
	_fill(_drone, "tension_drone.mp3", true)
	_fill(_tension, "tension_loop.wav", false)
	_fill(_ticks, "tiktak_loop.wav", false)
	if _glass.stream == null:
		_glass.stream = _load("tension_glass.mp3")
	if _amt.level > 0.0:
		_start(unit)
		if unit in RECORDS:
			_play_vinyl()
		elif unit == TENSE:
			_haunt()


func _fill(p: AudioStreamPlayer, file: String, loop: bool) -> void:
	if p.stream == null:
		var st := _load(file)
		if st != null:
			p.stream = Sfx.looping(st) if loop else st


## 从现在的响度在 fade 秒里淡到满。现在这一首还没开始的话，从它上次停下的地方放。
func play(fade := 3.0) -> void:
	_start(unit)
	if unit in RECORDS:
		_play_vinyl()
	_tween_to("level", 1.0, fade)


## fade 秒里全部淡出，然后停住（各张唱片记着放到哪了）。
func stop(fade := 1.2) -> void:
	for p in _events:
		Sfx.fade_out(p, fade)
	_tween_to("level", 0.0, fade).tween_callback(func() -> void:
		for r: String in RECORDS:
			_halt(r)
		_halt(TENSE)
		_halt(ZONE)
		_vinyl.stop())


## 换到 u（"original"、"A"～"F"）：旧的淡出，新的淡入；进出 D 区是唱机断电 / 重新转起来。
func set_unit(u: String) -> void:
	if u == unit or not (u in RECORDS or u == TENSE or u == ZONE):
		return
	var old := unit
	unit = u
	var power_down := u == TENSE and old in RECORDS          # 唱机断电：唱片音高往下掉、停住
	var spin_up := old == TENSE and u in RECORDS             # 唱机重新转起来
	var out_time := TAPE_STOP if power_down else SWITCH_OUT
	if power_down:
		_tween_to("pitch:" + old, TAPE_LOW, TAPE_STOP, Tween.TRANS_QUAD, Tween.EASE_IN)
		_tween_to("pitch:vinyl", TAPE_LOW, TAPE_STOP, Tween.TRANS_QUAD, Tween.EASE_IN)
	var amount := old if old != TENSE else "D"
	_tween_to(amount, 0.0, DRONE_OUT if old == TENSE else out_time).tween_callback(func() -> void:
		if unit != old:
			_halt(old))
	if old == TENSE:
		_tween_to("ghost", 0.0, DRONE_OUT)
	if _amt.level > 0.0:
		_start(u)
	if spin_up:
		_pitch[u] = SPIN_FROM
		_tween_to("pitch:" + u, 1.0, SPIN_UP, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_pitch["vinyl"] = SPIN_FROM
		_tween_to("pitch:vinyl", 1.0, SPIN_UP, Tween.TRANS_QUAD, Tween.EASE_OUT)
	if u == TENSE:
		_tween_to("D", 1.0, DRONE_IN)
		_haunt()
	else:
		_tween_to(u, 1.0, SWITCH_IN)
	if u in RECORDS:                                   # 有唱片的地方垫沙沙声；D、F 没有
		if _amt.level > 0.0:
			_play_vinyl()
		_tween_to("vinyl", 1.0, SWITCH_IN)
	else:
		_tween_to("vinyl", 0.0, out_time)


## 走廊里换人了（v：来访者，空字典 = 没人）。D 区的幽灵和声呐跟着它。
## 唱片的总音量：开关（level）乘上被主题曲压下去多少（duck）。
func _lvl() -> float:
	return _curve(_amt.level) * _curve(_amt.duck)


## 有主题曲的人来了：唱片淡下去、他的歌从头放；走了：歌淡出、唱片回来。
func _set_theme(file: String) -> void:
	if file == _theme_file:
		return
	_theme_file = file
	if file == "" or not ResourceLoader.exists(DIR + file):
		_theme_file = ""
		_tween_to("theme", 0.0, THEME_OUT).tween_callback(func() -> void:
			if _amt.theme <= 0.0:
				_theme.stop())
		_tween_to("duck", 1.0, THEME_OUT)
		return
	_theme.stream = Sfx.looping(load(DIR + file))
	_theme.play()
	_amt.theme = 0.0
	_tween_to("theme", 1.0, THEME_IN)
	_tween_to("duck", 0.0, THEME_IN)


func set_visitor(v: Dictionary) -> void:
	_set_theme(str(THEMES.get(str(v.get("people", "")), "")))
	var meme := "" if v.is_empty() or v.get("always_pass", false) else str(v.get("meme", ""))
	if meme == _meme:
		return
	_meme = meme
	_stay = 0.0
	if unit == TENSE:
		_haunt()


# D 区：现在这一位的幽灵等 GHOST_DELAY 秒再渗出来；没人或者它没有声音样本，就散掉。
func _haunt() -> void:
	var path := DIR + "ghost_%s.mp3" % _meme
	if _meme == "" or not ResourceLoader.exists(path):
		_tween_to("ghost", 0.0, DRONE_OUT).tween_callback(func() -> void:
			if _amt.ghost <= 0.0:
				_ghost.stop())
		return
	_amt.ghost = 0.0
	_ghost.stream = Sfx.looping(load(path))
	_ghost.play(randf() * _ghost.stream.get_length())   # 从随便哪里开始，同一个梗每次不一样
	var tw := _tween_to("ghost", 0.0, GHOST_DELAY)
	tw.tween_method(func(v: float) -> void: _amt.ghost = v, 0.0, 1.0, GHOST_IN)


# u 的声音开始（唱片从上次停下的地方；D 区底子；F 区的脉动和滴答同一帧开始，滴答才落在拍上）。
func _start(u: String) -> void:
	if u == TENSE:
		if not _drone.playing and _drone.stream != null:
			_drone.play()
		_next_ping = PING_FIRST
		_next_d = randf_range(D_EVERY.x, D_EVERY.y) * 0.5
		return
	if u == ZONE:
		if not _tension.playing:
			for p in [_tension, _ticks]:
				if p.stream != null:
					p.play()
		_glass.play()
		_amt.tick = 0.0
		_tween_to("tick", 1.0, TICK_IN)
		_tween_to("F", 1.0, SWITCH_IN)
		_next_rise = randf_range(RISE_EVERY.x, RISE_EVERY.y) * 0.5
		_next_thud = randf_range(THUD_EVERY.x, THUD_EVERY.y) * 0.5
		return
	var p: AudioStreamPlayer = _records[u]
	if p.stream != null and not p.playing:
		var at := _frac if u != REVERSED else 1.0 - _frac
		p.play(at * p.stream.get_length())


# u 的声音停下（唱片记住放到哪了，转速复原）。
func _halt(u: String) -> void:
	if u == TENSE:
		_drone.stop()
		_ghost.stop()
		for p in _events:
			Sfx.fade_out(p, 0.5)
		return
	if u == ZONE:
		_tension.stop()
		_ticks.stop()
		_glass.stop(0.5)
		for p in _events:
			Sfx.fade_out(p, 0.5)
		return
	var p: AudioStreamPlayer = _records[u]
	p.stop()
	_kill("pitch:" + u)
	_pitch[u] = 1.0
	if not unit in RECORDS:                            # 沙沙声也停在断电的地方
		_vinyl.stop()
		_kill("pitch:vinyl")
		_pitch["vinyl"] = 1.0


# 共用的时间线往前走：正在放唱片就照它放到哪；没有（D、F 区、停着）就照原版的速度往前推。
func _follow(delta: float) -> void:
	var p: AudioStreamPlayer = _records.get(unit)
	if p != null and p.playing and p.stream != null:
		var f := fmod(p.get_playback_position(), p.stream.get_length()) / p.stream.get_length()
		_frac = 1.0 - f if unit == REVERSED else f
		return
	var o: AudioStreamPlayer = _records[ORIGINAL]
	if o.stream != null:
		_frac = fmod(_frac + delta / o.stream.get_length(), 1.0)


func _play_vinyl() -> void:
	if not _vinyl.playing and _vinyl.stream != null:
		_vinyl.play(randf() * _vinyl.stream.get_length())


func _process(delta: float) -> void:
	_t += delta
	_follow(delta)
	_stay += delta
	_mix()
	if get_tree().paused or _amt.level <= 0.0:
		return
	if unit == TENSE:
		_next_ping -= delta
		if _next_ping <= 0.0:
			var p := _hit(&"scan_ping", PING_DB)
			if p != null:
				p.pitch_scale = randf_range(1.0 - PING_WOBBLE, 1.0 + PING_WOBBLE)
			_next_ping = PING_SLOW if _meme == "" else lerpf(PING_SLOW, PING_FAST, smoothstep(0.0, PING_RAMP, _stay))
		_next_d -= delta
		if _next_d <= 0.0:
			var pick: Array = D_EVENTS.keys().filter(func(k: StringName) -> bool: return k != _last_d)
			_last_d = pick[randi() % pick.size()]
			_hit(_last_d, D_EVENTS[_last_d])
			_next_d = randf_range(D_EVERY.x, D_EVERY.y)
	elif unit == ZONE:
		_next_rise -= delta
		if _next_rise <= 0.0:
			_zone_event("tension_rise.mp3", RISE_DB)
			_next_rise = randf_range(RISE_EVERY.x, RISE_EVERY.y)
		_next_thud -= delta
		if _next_thud <= 0.0:
			_zone_event("tension_thud.mp3", THUD_DB)
			_next_thud = randf_range(THUD_EVERY.x, THUD_EVERY.y)


func _mix() -> void:
	var level := _lvl()
	_theme.volume_db = _db(THEME_DB, _curve(_amt.level) * _curve(_amt.theme))
	for r: String in RECORDS:
		_records[r].volume_db = _db(RECORD_DB[r], level * _curve(_amt[r]))
		_records[r].pitch_scale = _pitch[r]
	_vinyl.volume_db = _db(VINYL_DB, level * _curve(_amt.vinyl))
	_vinyl.pitch_scale = _pitch["vinyl"]
	var breath := lerpf(BREATH_DB, 0.0, 0.5 + 0.5 * sin(TAU * _t / BREATH))
	var tense := level * _curve(_amt.D)
	_drone.volume_db = _db(DRONE_DB + breath, tense)
	_ghost.volume_db = _db(GHOST_DB, tense * _curve(_amt.ghost))
	var zone := level * _curve(_amt.F)
	_tension.volume_db = _db(TENSION_DB + _swell(), zone)
	_ticks.volume_db = _db(TICK_DB, zone * _curve(_amt.tick))
	var glass := 0.5 + 0.5 * sin(TAU * _t / GLASS_WAVE + _swell_phase.y)
	_glass.volume_db = _db(GLASS_DB + lerpf(GLASS_SWELL_DB, 0.0, glass), zone)


# F 区脉动现在的起伏（dB）：两条慢波，最高 0，最低 SWELL_DB。
func _swell() -> float:
	var wave := 0.6 * sin(TAU * _t / SWELLS.x + _swell_phase.x) + 0.4 * sin(TAU * _t / SWELLS.y + _swell_phase.y)
	return lerpf(SWELL_DB, 0.0, 0.5 + 0.5 * wave)


# 淡到 k（0～1）时有多响：从 FADE_FLOOR_DB 起按响度均匀地走，0 是无声。
func _curve(k: float) -> float:
	return 0.0 if k <= 0.0 else db_to_linear(FADE_FLOOR_DB * (1.0 - minf(k, 1.0)))


# db 再乘上 amount（0～1，按响度）；不低于 SILENT。
func _db(db: float, amount: float) -> float:
	return maxf(db + linear_to_db(maxf(amount, 0.0001)), SILENT)


# D 区一下一下的声音（声呐、跳针……），Sfx 放，走 Music 总线。
func _hit(id: StringName, db: float) -> AudioStreamPlayer:
	var p := Sfx.play(self, id, db + _db(0.0, _lvl()))
	if p == null:
		return null
	_track(p)
	return p


# F 区隔一阵的一声（涨起来的 / 闷响），和紧张声一样大小。
func _zone_event(file: String, db: float) -> void:
	var s := _load(file)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = BUS
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	p.volume_db = _db(db, _lvl() * _curve(_amt.F))
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
	_track(p)


func _track(p: Node) -> void:
	_events.append(p)
	p.tree_exiting.connect(func() -> void: _events.erase(p))


# 把量 key 在 time 秒里推到 to（trans / ease 是这一段的缓动）；同一个量上还在推的先停掉。返回 Tween（可以接着排）。
# key 以 "pitch:" 开头的是转速（_pitch），别的是响度的量（_amt）。
func _tween_to(key: String, to: float, time: float, trans := Tween.TRANS_LINEAR, ease := Tween.EASE_IN_OUT) -> Tween:
	_kill(key)
	var tw := create_tween()
	if key.begins_with("pitch:"):
		var k := key.trim_prefix("pitch:")
		tw.tween_method(func(v: float) -> void: _pitch[k] = v, float(_pitch[k]), to, maxf(time, 0.01)) \
			.set_trans(trans).set_ease(ease)
	else:
		tw.tween_method(func(v: float) -> void: _amt[key] = v, float(_amt.get(key, 0.0)), to, maxf(time, 0.01)) \
			.set_trans(trans).set_ease(ease)
	_tweens[key] = tw
	return tw


func _kill(key: String) -> void:
	var tw: Tween = _tweens.get(key)
	if tw != null and tw.is_valid():
		tw.kill()


func _player(file: String, loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	var s := _load(file) if file != "" else null
	if s != null:
		p.stream = Sfx.looping(s) if loop else s
	p.volume_db = SILENT
	add_child(p)
	return p


# 文件还没有的话是 null（那一层就不出声）。
static func _load(file: String) -> AudioStream:
	var path := DIR + file
	return load(path) if ResourceLoader.exists(path) else null
