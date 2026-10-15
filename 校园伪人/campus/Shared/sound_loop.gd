class_name SoundLoop
extends Node

## 自己不能无缝循环的声音，让它一直转：一份接一份叠着放，第一份淡入，后一份淡入的同时前一份淡出，
## stop() 时最后一份淡出。照搬《不散》的 Shared/sound_loop.gd（Bilibili 版，长文件在网页上边解码边放）。
##   every   一份开始到下一份开始隔几秒；0 = 文件长度减去 fade（每份在自己的结尾淡出）
##   fade    每份淡入、淡出多久（等功率，叠的地方不会凹下去）；stop() 按响度均匀地淡
## volume_db 是整体响度，随时可以改（起伏、淡入淡出），每一份都跟着。放在 bus 总线上。
## 用在：F 区紧张声里的玻璃长音（NightMusic）。

var stream: AudioStream
var every := 0.0
var fade := 2.0
var bus: StringName = &"Master"
var volume_db := 0.0

var _copies: Array = []           # [播放器, 放了几秒]
var _next := 0.0
var _playing := false
var _out := -1.0                  # 正在停：淡出还剩几秒；-1 = 没在停
var _out_time := 1.0              # ……一共几秒


## 开始转，第一份淡入。已经在转了就什么都不做。
func play() -> void:
	if _playing and _out < 0.0:
		return
	if _out >= 0.0:
		_clear()
	_playing = true
	_out = -1.0
	_next = 0.0


## 在 time 秒里全部淡出，然后安静。
func stop(time := 2.0) -> void:
	if not _playing or _out >= 0.0:
		return
	if time <= 0.0:
		_clear()
		return
	_out = time
	_out_time = time


## 马上安静。
func cut() -> void:
	_clear()


func is_playing() -> bool:
	return _playing


func _process(delta: float) -> void:
	if not _playing or stream == null:
		return
	var out := 1.0
	if _out >= 0.0:
		_out -= delta
		if _out <= 0.0:
			_clear()
			return
		out = db_to_linear(-40.0 * (1.0 - _out / _out_time))
	else:
		_next -= delta
		if _next <= 0.0:
			_add_copy()
			_next = _every()
	var end := _every() + fade
	for copy in _copies.duplicate():
		var player: AudioStreamPlayer = copy[0]
		copy[1] += delta
		if copy[1] >= end or not is_instance_valid(player):
			_copies.erase(copy)
			if is_instance_valid(player):
				player.queue_free()
			continue
		var ends := sin(clampf(minf(copy[1], end - copy[1]) / fade, 0.0, 1.0) * PI * 0.5)
		player.volume_db = maxf(volume_db + linear_to_db(maxf(ends * out, 0.0001)), -80.0)


func _every() -> float:
	return every if every > 0.0 else maxf(stream.get_length() - fade, fade)


func _add_copy() -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = -80.0   # 响度由 _process 给，从无声开始
	Sfx.stream_if_long(player)
	add_child(player)
	player.play()
	_copies.append([player, 0.0])


func _clear() -> void:
	for copy in _copies:
		if is_instance_valid(copy[0]):
			copy[0].queue_free()
	_copies.clear()
	_playing = false
	_out = -1.0
