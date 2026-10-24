class_name NightMusic
extends Node

## 背景音乐。Main 下面一个。全在 Music 总线上（设置里的「音乐」）。
## 校园版（作者 2026-10-23：「这个游戏和前作的音乐一样是不是不好」）：前作那套唱片（开始菜单的原版、每个单元一版、
## D 区紧张声、F 区禁区声、黑胶沙沙声，一共 12 个文件，校园版只放得到原版、A 单元、沙沙声三个）全删了，
## 换成作者自己的《未完成的摇滚》（Audio/music/bgm.mp3，81 秒）。开始菜单、字卡、小卖部、值班里都是这一首，
## 换场合（set_unit）不换歌、不打断，接着放。
## 一遍放完不马上重来：空 GAP 秒（随机），中间垫一层很轻的粉噪声（gap_noise.wav，8 秒无缝循环，淡入淡出），
## 下雨天窗外已经有雨声（RoomTone）就不垫；空完从头淡入下一遍。
## 人物主题曲：某些人站在校门口时，背景音乐（和空档的噪声）压下去，换成他的歌（THEMES，按 visitor.people 找）；
## 人走了歌淡出、背景音乐回来。嘉豪、嘉欣（四个都算，教学关冒充嘉欣的那个也是）都放《嘉豪の小曲》（jiahao_song.mp3）。
## 只有一个主题曲播放器，不会两首一起响；同一首接同一首（嘉豪走了马上来嘉欣、两人同框换问）就接着唱。
## 这几个文件都在 Audio/music/，网页版跟着 music.pck 后台下载（Shared/packs.gd），下好了才放；极简画质不下，就一直不放、不报错。
## play(fade)：淡入；stop(fade)：淡出并停在原处（下一晚开机前：开机不要声音），再 play 从停下的地方接着放。
## 每次淡入淡出都按响度均匀地走（_curve）。长文件边解码边放（PLAYBACK_TYPE_STREAM）。
## 调试：--music-log 在输出里打一行「一遍放完、空几秒、下一遍开始」（机器人跑的时候看空档对不对）。

const DIR := "res://Audio/music/"
const ORIGINAL := "original"   # 开始菜单、字卡、小卖部（Main 照旧这么叫；校园版和值班里放的是同一首）
const SONG := "bgm.mp3"
const NOISE := "gap_noise.wav"
const BUS: StringName = &"Music"
const THEMES := {"嘉豪": "jiahao_song.mp3", "嘉欣": "jiahao_song.mp3"}   # visitor.people -> 主题曲
const THEME_DB := -10.0
const THEME_IN := 1.2
const THEME_OUT := 1.5
## 背景音乐多响：bgm.mp3 按《嘉豪の小曲》的响度做的（-9.7 LUFS），压到和前作唱片在游戏里一样响（-14.8 LUFS 的唱片放在 -12 dB）
const SONG_DB := -17.0
## 空档：一遍放完以后空多久（秒，随机）；噪声多响（文件 -22 LUFS，压到 -40 上下，比原来的黑胶沙沙声还轻一点）、淡入淡出多久；
## 下一遍从头淡入多久
const GAP := Vector2(12.0, 18.0)
const NOISE_DB := -18.0
const NOISE_IN := 3.0
const NOISE_OUT := 3.5
const SONG_IN := 3.0
## 淡入淡出从这么低开始按响度均匀地走：直接拉波形的话，听起来像一直不动、最后突然没了
const FADE_FLOOR_DB := -40.0
const SILENT := -80.0

var unit := ORIGINAL

var _song: AudioStreamPlayer
var _noise: AudioStreamPlayer
var _theme: AudioStreamPlayer
var _theme_file := ""
## 各层的量（0～1），由 _tween_to 慢慢推，_mix 每帧按它们算响度。
## level 整体、song 背景音乐、noise 空档的噪声、duck 有主题曲时压下去、theme 主题曲
var _amt := {"level": 0.0, "song": 1.0, "noise": 0.0, "duck": 1.0, "theme": 0.0}
var _tweens := {}            # 量 -> 正在推它的 Tween
var _gap := -1.0             # 空档还剩几秒；< 0 = 不在空档里（正在放歌）
var _noise_out := false      # 这一段空档的噪声已经开始淡出了
var _log := "--music-log" in OS.get_cmdline_user_args()
var _gap_ms := 0             # 这一段空档从什么时候开始（--music-log 量实际空了几秒）


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_song = _player(SONG, false)
	_song.finished.connect(_on_song_end)
	_noise = _player(NOISE, false)                 # wav 按导入时设的循环转（gap_noise.wav.import 的 loop_mode）
	_theme = _player("", true)
	_mix()
	Packs.music_ready.connect(_reload)


## 网页版的背景音乐是后台下载的（Shared/packs.gd）：下好以后装上，正在放的话从头响起来。
func _reload() -> void:
	if _song.stream == null:
		_song.stream = _load(SONG)
	if _noise.stream == null:
		_noise.stream = _load(NOISE)
	if _amt.level > 0.0 and _gap < 0.0:
		_start_song(0.0)


## 从现在的响度在 fade 秒里淡到满。停着的从停下的地方接着放；还没开始放过的从头。
func play(fade := 3.0) -> void:
	if _song.stream_paused or _noise.stream_paused:
		_song.stream_paused = false
		_noise.stream_paused = false
	elif _gap < 0.0 and not _song.playing:
		_start_song(0.0)
	_tween_to("level", 1.0, fade)


## fade 秒里全部淡出，然后停在原处（空档也停着不往下数）。
func stop(fade := 1.2) -> void:
	_tween_to("level", 0.0, fade).tween_callback(func() -> void:
		if _amt.level <= 0.0:
			_song.stream_paused = true
			_noise.stream_paused = true)


## 开始菜单 / 字卡 / 小卖部（"original"）和值班里（"A"…）放的是同一首：只记下来，不换歌。
func set_unit(u: String) -> void:
	unit = u


## 有主题曲的人来了：背景音乐压下去、他的歌从头放；走了：歌淡出、背景音乐回来。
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


# 一遍放完：进空档，GAP 秒以后再从头放。噪声在空档开头淡入、快结束时淡出（下雨天不垫，窗外有雨声）。
func _on_song_end() -> void:
	_gap = randf_range(GAP.x, GAP.y)
	_noise_out = false
	_gap_ms = Time.get_ticks_msec()
	if _log:
		print("NightMusic: 一遍放完，空 %.1f 秒（下雨=%s）" % [_gap, Weather.raining()])
	if _noise.stream != null and not Weather.raining():
		_noise.play()
		_amt.noise = 0.0
		_tween_to("noise", 1.0, NOISE_IN)


func _start_song(from: float) -> void:
	_gap = -1.0
	if _song.stream == null:
		return
	_song.play(from)
	_amt.song = 0.0
	_tween_to("song", 1.0, SONG_IN)


func _process(delta: float) -> void:
	_mix()
	if _gap < 0.0 or _amt.level <= 0.0 or _song.stream_paused:
		return
	_gap -= delta
	if not _noise_out and _gap <= NOISE_OUT:
		_noise_out = true
		_tween_to("noise", 0.0, NOISE_OUT).tween_callback(func() -> void:
			if _amt.noise <= 0.0:
				_noise.stop())
	if _gap <= 0.0:
		if _log:
			print("NightMusic: 空档结束，下一遍开始（实际空了 %.1f 秒）" % ((Time.get_ticks_msec() - _gap_ms) / 1000.0))
		_start_song(0.0)


func _mix() -> void:
	var level := _curve(_amt.level) * _curve(_amt.duck)
	_song.volume_db = _db(SONG_DB, level * _curve(_amt.song))
	_noise.volume_db = _db(NOISE_DB, level * _curve(_amt.noise))
	_theme.volume_db = _db(THEME_DB, _curve(_amt.level) * _curve(_amt.theme))


# 淡到 k（0～1）时有多响：从 FADE_FLOOR_DB 起按响度均匀地走，0 是无声。
func _curve(k: float) -> float:
	return 0.0 if k <= 0.0 else db_to_linear(FADE_FLOOR_DB * (1.0 - minf(k, 1.0)))


# db 再乘上 amount（0～1，按响度）；不低于 SILENT。
func _db(db: float, amount: float) -> float:
	return maxf(db + linear_to_db(maxf(amount, 0.0001)), SILENT)


# 把量 key 在 time 秒里推到 to；同一个量上还在推的先停掉。返回 Tween（可以接着排）。
func _tween_to(key: String, to: float, time: float) -> Tween:
	_kill(key)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _amt[key] = v, float(_amt.get(key, 0.0)), to, maxf(time, 0.01))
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
