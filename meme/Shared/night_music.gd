class_name NightMusic
extends Node

## 背景音乐。Main 下面一个。两种状态：
## 平时（走廊里没人）：远处一张走了调的老唱片，上面一层黑胶的沙沙声。在 Music 总线上（设置里的「音乐」）。
##   music  Audio/music/night.mp3：作者的循环.wav 降调、走音、放远
##   vinyl  Audio/music/vinyl.mp3：黑胶底噪，40 秒一圈，和音乐各转各的
## 有人（tense(true, 梗)：每一位来访者，不管真假，免得一听音乐就知道答案；木木除外）。
## 和《不散》的紧张声（低频脉动 + 钟表 + 玻璃）故意不一样，材料都是这个游戏自己的（全是 Audio/music/make_music.py 做的）：
##   唱机断电   唱片和沙沙声的音高往下掉、慢慢停住（TAPE_*），停在那里（暂停，等会儿从这里接着放）
##   drone     这张唱片自己被拉长：原曲的一段降一个八度、拉成一片暗音（tension_drone.mp3），慢慢一起一伏
##   ghost     梗的幽灵：这一位档案里那个梗的声音被拉成低语（ghost_<梗>.mp3），过一会儿才渗出来。
##             按档案的梗取（visitor.meme），不按它实际发出的声音：假货换了声音也一样，不漏答案。没有声音样本的梗没有幽灵
##   声呐       人脸识别「咚」的一声（Sfx scan_ping），一开始隔得远，它待得越久越密
##   隔一阵     停住的唱片自己跳针（record_skip）、倒放的一小段唱片（reverse_swell）、一下雪花（tension_static），随机一个
## 紧张声在 Sound 总线上（它是这间屋里发生的事，不是配乐；《不散》也这样）。
## 人走了（判完）：幽灵散掉、声呐停，底子沉下去（LULL）但还在；夜班里下一位几秒后就来，来了从这里再涨上去。
## RELEASE_AFTER 秒都没人来（这一晚最后一位、教学关结束）：底子退完，停一下，唱机重新转起来（音高从低滑回来），唱片从停下的地方接着放。
## play(fade)：淡入；stop(fade)：全部淡出（一晚结束关灯时）。游戏暂停时照样放（但不出新的声呐和跳针）。
## 每次淡入淡出都按响度均匀地走（_curve）。长文件在网页上边解码边放（PLAYBACK_TYPE_STREAM）。

const MUSIC := "res://Audio/music/night.mp3"
const VINYL := "res://Audio/music/vinyl.mp3"
const DRONE := "res://Audio/music/tension_drone.mp3"
const GHOST := "res://Audio/music/ghost_%s.mp3"
const BUS: StringName = &"Music"
## 音乐压低多少：night.mp3 和原曲一样响（平均 -17 dB），压到来访者说话（-19 dB 上下）底下
const MUSIC_DB := -12.0
## 黑胶底噪：文件本身很轻（平均 -38 dB），抬一点
const VINYL_DB := 2.0
## 唱机断电：音高在 TAPE_STOP 秒里掉到 TAPE_LOW，响度跟着没；回来时从 SPIN_FROM 在 SPIN_UP 秒里转回正常
const TAPE_STOP := 2.2
const TAPE_LOW := 0.3
const SPIN_FROM := 0.5
const SPIN_UP := 1.6
## 人走了以后：底子退完再停 CALM_GAP 秒，唱片在 CALM_BACK 秒里回来
const CALM_GAP := 1.0
const CALM_BACK := 4.0
## 底子：多响（文件和原曲一样响）、多久进来、多久退掉；自己 BREATH 秒一起一伏，最低压 BREATH_DB
const DRONE_DB := -12.0
const DRONE_IN := 3.0
const DRONE_OUT := 2.5
const BREATH := 13.0
const BREATH_DB := -6.0
## 人走了：底子沉到这么多（0～1，按 _curve），等 RELEASE_AFTER 秒没人来再全退
const LULL := 0.6
const RELEASE_AFTER := 6.0
## 梗的幽灵：多响（文件平均 -20 dB）、来了以后等几秒才渗出来、渗多久
const GHOST_DB := -14.0
const GHOST_DELAY := 5.0
const GHOST_IN := 8.0
## 声呐：多响；第一声在来人后几秒；间隔从 PING_SLOW 秒在 PING_RAMP 秒里缩到 PING_FAST 秒；每声音高随机差一点
const PING_DB := -10.0
const PING_FIRST := 2.5
const PING_SLOW := 3.2
const PING_FAST := 1.3
const PING_RAMP := 60.0
const PING_WOBBLE := 0.03
## 隔多久（秒，随机）来一下跳针 / 倒放 / 雪花，各多响。第一次只等一半，来访者待的时间不长
const EVENT_EVERY := Vector2(14.0, 30.0)
const EVENTS := {&"record_skip": -14.0, &"reverse_swell": -10.0, &"tension_static": -20.0}
## 淡入淡出从这么低开始按响度均匀地走：直接拉波形的话，听起来像一直不动、最后突然没了
const FADE_FLOOR_DB := -40.0
const SILENT := -80.0

var is_tense := false

var _music: AudioStreamPlayer
var _vinyl: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _ghost: AudioStreamPlayer
## 各层的量（0～1），由 _tween_to 慢慢推，_mix 每帧按它们算响度
var _level := 0.0            # 整体：play / stop
var _calm := 1.0             # 唱片和沙沙声
var _tape := 1.0             # 唱片的转速（音高）
var _dread := 0.0            # 底子
var _haunt := 0.0            # 梗的幽灵
var _tweens := {}            # 量的名字 -> 正在推它的 Tween
var _t := 0.0
var _stay := 0.0             # 这一位来了多久（声呐越来越密）
var _next_ping := 0.0
var _next_event := 0.0
var _last_event: StringName = &""
var _events: Array[Node] = []   # 还在响的一下一下的声音（stop 时一起淡掉）
var _left := 0                  # 第几次「人走了」：等 RELEASE_AFTER 的时候又来人、又走，旧的等待作废


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = _player(MUSIC, BUS)
	_vinyl = _player(VINYL, BUS)
	_drone = _player(DRONE, Sfx.BUS)
	_ghost = _player("", Sfx.BUS)
	_mix()


## 从现在的响度在 fade 秒里淡到满。还没开始放的话从头放（平时的唱片；有人的话接着紧张）。
func play(fade := 3.0) -> void:
	for p in [_music, _vinyl]:
		if p.stream != null and not p.playing:
			p.play()
	_tween_to(&"_level", 1.0, fade)


## fade 秒里全部淡出，然后停住；下次 play 回到平时的唱片。
func stop(fade := 1.2) -> void:
	is_tense = false
	_left += 1                   # 还在等的「没人来就放唱片」作废
	for p in _events:
		Sfx.fade_out(p, fade)
	_tween_to(&"_level", 0.0, fade).tween_callback(func() -> void:
		for p in [_music, _vinyl, _drone, _ghost]:
			p.stop()
			p.stream_paused = false
		for n in [&"_calm", &"_tape", &"_dread", &"_haunt"]:
			_kill(n)
		_calm = 1.0
		_tape = 1.0
		_dread = 0.0
		_haunt = 0.0)


## 走廊里有人（meme：档案里是哪个梗，找它的幽灵）/ 没人了。
func tense(on: bool, meme := "") -> void:
	if on == is_tense:
		return
	is_tense = on
	if on:
		_power_down()
		if not _drone.playing and _drone.stream != null:
			_drone.play()
		_tween_to(&"_dread", 1.0, DRONE_IN)
		_haunt_by(meme)
		_stay = 0.0
		_next_ping = PING_FIRST
		_next_event = randf_range(EVENT_EVERY.x, EVENT_EVERY.y) * 0.5
	else:
		_tween_to(&"_haunt", 0.0, DRONE_OUT).tween_callback(func() -> void:
			if not is_tense:
				_ghost.stop())
		_tween_to(&"_dread", minf(_dread, LULL), DRONE_OUT)
		_left += 1
		var id := _left
		get_tree().create_timer(RELEASE_AFTER, true).timeout.connect(func() -> void:
			if id == _left and not is_tense and _level > 0.0:
				_release())


# 唱机断电：音高往下掉，响度跟着没，停住的时候暂停（之后从这里接着放）。
func _power_down() -> void:
	if _calm <= 0.0:              # 已经停着（人走了还没等到放唱片）：把「等会儿转起来」作废
		_kill(&"_calm")
		_kill(&"_tape")
		_music.stream_paused = true
		_vinyl.stream_paused = true
		return
	_tween_to(&"_tape", TAPE_LOW, TAPE_STOP, Tween.TRANS_QUAD, Tween.EASE_IN)
	_tween_to(&"_calm", 0.0, TAPE_STOP).tween_callback(func() -> void:
		if is_tense:
			_music.stream_paused = true
			_vinyl.stream_paused = true)


# 一直没人来：底子退完，停一下，唱机重新转起来。
func _release() -> void:
	_tween_to(&"_dread", 0.0, DRONE_OUT).tween_callback(func() -> void:
		if not is_tense:
			_drone.stop())
	var back := _tween_to(&"_calm", _calm, DRONE_OUT + CALM_GAP)   # 先等底子退完、停一下
	back.tween_callback(func() -> void:
		_music.stream_paused = false
		_vinyl.stream_paused = false
		_tape = SPIN_FROM
		_tween_to(&"_tape", 1.0, SPIN_UP, Tween.TRANS_QUAD, Tween.EASE_OUT))
	back.tween_property(self, ^"_calm", 1.0, CALM_BACK)


# 这一位的幽灵：等 GHOST_DELAY 秒再渗出来。没有声音样本的梗就没有。
func _haunt_by(meme: String) -> void:
	_kill(&"_haunt")
	_haunt = 0.0
	_ghost.stop()
	var path := GHOST % meme
	if meme == "" or not ResourceLoader.exists(path):
		_ghost.stream = null
		return
	_ghost.stream = Sfx.looping(load(path))
	_ghost.play(randf() * _ghost.stream.get_length())   # 从随便哪里开始，同一个梗每次不一样
	var tw := _tween_to(&"_haunt", 0.0, GHOST_DELAY)
	tw.tween_property(self, ^"_haunt", 1.0, GHOST_IN)


func _process(delta: float) -> void:
	_t += delta
	_mix()
	if not is_tense or get_tree().paused or _level <= 0.0:
		return
	_stay += delta
	_next_ping -= delta
	if _next_ping <= 0.0:
		var p := _hit(&"scan_ping", PING_DB)
		if p != null:
			p.pitch_scale = randf_range(1.0 - PING_WOBBLE, 1.0 + PING_WOBBLE)
		_next_ping = lerpf(PING_SLOW, PING_FAST, smoothstep(0.0, PING_RAMP, _stay))
	_next_event -= delta
	if _next_event <= 0.0:
		var pick: Array = EVENTS.keys().filter(func(k: StringName) -> bool: return k != _last_event)
		_last_event = pick[randi() % pick.size()]
		_hit(_last_event, EVENTS[_last_event])
		_next_event = randf_range(EVENT_EVERY.x, EVENT_EVERY.y)


func _mix() -> void:
	var level := _curve(_level)
	_music.volume_db = _db(MUSIC_DB, level * _curve(_calm))
	_vinyl.volume_db = _db(VINYL_DB, level * _curve(_calm))
	_music.pitch_scale = _tape
	_vinyl.pitch_scale = _tape
	var breath := lerpf(BREATH_DB, 0.0, 0.5 + 0.5 * sin(TAU * _t / BREATH))
	_drone.volume_db = _db(DRONE_DB + breath, level * _curve(_dread))
	_ghost.volume_db = _db(GHOST_DB, level * _curve(_haunt))


# 淡到 k（0～1）时有多响：从 FADE_FLOOR_DB 起按响度均匀地走，0 是无声。
func _curve(k: float) -> float:
	return 0.0 if k <= 0.0 else db_to_linear(FADE_FLOOR_DB * (1.0 - minf(k, 1.0)))


# db 再乘上 amount（0～1，按响度）；不低于 SILENT。
func _db(db: float, amount: float) -> float:
	return maxf(db + linear_to_db(maxf(amount, 0.0001)), SILENT)


# 一下一下的紧张声（声呐、跳针……）。
func _hit(id: StringName, db: float) -> AudioStreamPlayer:
	var p := Sfx.play(self, id, db + _db(0.0, _curve(_level)))
	if p == null:
		return null
	_events.append(p)
	p.tree_exiting.connect(func() -> void: _events.erase(p))
	return p


# 把量 name 在 time 秒里推到 to（trans / ease 是这一段的缓动）；同一个量上还在推的先停掉。返回 Tween（可以接着排）。
func _tween_to(name: StringName, to: float, time: float, trans := Tween.TRANS_LINEAR, ease := Tween.EASE_IN_OUT) -> Tween:
	_kill(name)
	var tw := create_tween()
	tw.tween_property(self, NodePath(name), to, maxf(time, 0.01)).set_trans(trans).set_ease(ease)
	_tweens[name] = tw
	return tw


func _kill(name: StringName) -> void:
	var tw: Tween = _tweens.get(name)
	if tw != null and tw.is_valid():
		tw.kill()


func _player(path: String, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if path != "" and ResourceLoader.exists(path):
		p.stream = Sfx.looping(load(path))
	p.volume_db = SILENT
	add_child(p)
	return p
