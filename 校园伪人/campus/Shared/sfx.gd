class_name Sfx
extends RefCounted

## 音效，按名字放。照搬《不散》的 Shared/sfx.gd（Linger/house-rules），去掉了按位置放（这里只有一间屋）
## 和混响总线（Toy 网页版不开线程，短音效按 sample 放，总线效果在网页上不生效，所以不靠它）。
## 每个名字（SOUNDS）说它放 DIR 里哪个文件（EXTENSIONS 里哪种都行），怎么放：截一段、大声小声、高一点低一点。
## 一个文件可以当好几种声音用（click 是档案电脑的按钮，也是打字）。
## 文件还没有的声音先不出声，代码里该响的地方已经可以叫它了（比如以后补的风扇、雨声）。
## 录音来自《不散》的 Sound Effects；仪器的电子音（嘀、警报、对讲机）是 Audio/sfx/make_sounds.py 合成的。
## 总线（作者定的）：只有按钮的咔哒（SOUNDS 里 "sound": true 的）和来访者说话算「音效」，走 BUS（设置里的「音效」）；
## 别的全算音乐，走 MUSIC_BUS（设置里的「音乐」）：警报、脚步、开机、纸、雪花、底噪……
## 别处自己建的播放器也照这个分：来访者的声音、档案里的声音样本走 BUS，背景音乐（NightMusic）走 MUSIC_BUS。
## 响度按来访者的声音（平均 -19 dB 上下）对过：static.mp3 本身很响、电子音很尖，所以都压低了。
## 用法：Sfx.play(self, &"click")。返回播放器（没有文件时返回 null），可以拿去提前掐掉（fade_out）。

const BUS: StringName = &"Sound"
const MUSIC_BUS: StringName = &"Music"
const DIR := "res://Audio/sfx/"
const EXTENSIONS := ["mp3", "ogg", "wav"]
## 截一段放时，在结尾这么长里淡出，免得「咔」一声。
const CUT_FADE := 0.04
## 比这个长的声音在网页上改成边解码边放（《不散》Toy 版的教训：sample 会把整个文件解码进内存）。
const STREAM_FROM := 10.0

## 文件 -> 上次开始放的时间（毫秒），给带 gap 的声音用。
static var _started := {}

## 名字 -> 怎么放。除了 file 都可以不写：
##   file    DIR 里的文件名，不带扩展名
##   from    从文件第几秒开始（默认 0）
##   to      放到第几秒停（默认放完）
##   db      比文件本身大声 / 小声多少
##   pitch   pitch_scale：大于 1 又高又快，小于 1 又低又慢
##   loop    true：一直循环，谁开的谁关
##   with    同一刻一起响的别的声音
##   gap     秒：同一个文件上次开始还不到这么久，就不再响（一下操作触发两次时只响一声）
##   sound   true：按钮的咔哒、跟着来访者说话的声音，走「音效」（BUS）；不写就是音乐（MUSIC_BUS）
const SOUNDS := {
	# 通用
	&"click": {"file": "click", "from": 0.04, "db": -8.0, "gap": 0.05, "sound": true},   # 档案电脑、开始菜单、关注卡、设置里点按钮；切页箭头
	&"key_type": {"file": "click", "from": 0.04, "db": -16.0, "pitch": 1.5, "gap": 0.03, "sound": true},   # 档案搜索框打字
	# 第一页：监控屏下边框
	&"key": {"file": "lamp", "from": 0.8, "to": 1.6, "db": -2.0, "sound": true},   # 绿色归档键按下去
	&"cover_open": {"file": "take", "pitch": 1.25, "db": -4.0, "sound": true},   # 掀开封存键上的黄黑翻盖
	&"seal_key": {"file": "hit", "to": 0.6, "pitch": 1.3, "db": -6.0, "sound": true},   # 红色封存键砸下去（后面跟着警报）
	&"ptt": {"file": "ptt", "gap": 0.1, "sound": true},          # 按下对讲机，问它话
	&"ptt_off": {"file": "ptt_off", "sound": true},              # 它答完，对讲机松开
	&"type": {"file": "type", "gap": 0.03, "sound": true},       # 字幕一个字一个字出来
	# 监控画面
	&"glitch": {"file": "static", "to": 0.22, "db": -20.0, "gap": 0.08},   # 画面花一下（换姿势、换人、切画面）
	&"steps": {"file": "steps", "db": -14.0, "pitch": 0.9},   # 有人从通道走过来（新来访者出现前）
	&"scan": {"file": "blip", "db": -6.0, "gap": 0.03},       # 读数窗闪一下
	&"beep": {"file": "beep", "db": -8.0},                    # 读数出结果：识别类型 / 识别到人脸
	&"alarm": {"file": "alarm", "db": -4.0},                  # 封存：监控屏闪红
	&"no_signal": {"file": "static", "from": 1.0, "to": 2.3, "db": -16.0},   # 「无信号」的雪花
	&"purge": {"file": "purge", "db": -6.0},                  # 「清除成功」
	# 开机、关机、关灯
	&"crt_off": {"file": "lamp", "from": 3.1, "to": 3.7, "db": -2.0, "with": [&"glitch"]},   # 一晚结束：两台显示器老电视关机
	&"lights_out": {"file": "hit", "to": 1.5, "pitch": 0.6, "db": -4.0},   # 关灯：整间屋暗下去，像拉了总闸
	&"lights_on": {"file": "lamp", "from": 0.8, "to": 1.6, "pitch": 0.8},   # 下一晚开灯
	# 第二页
	&"delivery": {"file": "cupboard", "from": 2.25, "to": 3.1, "with": [&"ding"]},   # 传送抽屉到件：咚一声……
	&"ding": {"file": "ding"},                    # ……到件灯亮，一声小铃
	&"paper": {"file": "page", "db": -6.0},       # 申请单、馆规、分区对照表拿起来看
	&"paper_down": {"file": "page", "from": 0.3, "db": -14.0, "pitch": 1.2},   # 放下
	&"note": {"file": "page", "db": -16.0, "pitch": 1.35, "gap": 0.3},   # 老员工换一张便利贴
	# 第二晚：木木的关注罩
	&"cover_drop": {"file": "hit", "to": 0.7, "pitch": 1.5, "db": -8.0},   # 罩子扣下来
	&"cover_lift": {"file": "take", "db": -4.0},  # 罩子抬走
	&"cover_tap": {"file": "click", "from": 0.04, "db": -6.0, "pitch": 0.7, "gap": 0.1, "sound": true},   # 点了罩子（敲在亚克力上）
	# 一晚结束的字卡
	&"warning": {"file": "hit", "to": 1.2, "pitch": 0.9, "db": -6.0},   # 这一晚判错了：又记一次警告
	&"fired": {"file": "evil_bell", "db": -4.0},  # 警告攒满，被辞退
	&"buy": {"file": "ding", "pitch": 1.3, "db": -6.0},
	&"coin_jar": {"file": "ding", "pitch": 1.7, "db": -10.0, "gap": 0.1, "sound": true},   # 点硬币罐数钱   # 商店：下单成功
	&"achieve": {"file": "ding", "pitch": 0.9, "db": -4.0},   # 成就解锁（顶上滑下来一条）
	&"dial": {"file": "click", "from": 0.04, "db": -10.0, "pitch": 0.8, "gap": 0.06, "sound": true},   # 电话转盘一格一格转回去
	&"ring": {"file": "beep", "pitch": 0.55, "db": -10.0},   # 电话那头：嘟——
	&"hangup": {"file": "hit", "to": 0.3, "pitch": 1.6, "db": -12.0},   # 挂电话
	&"camera_jam": {"file": "click", "from": 0.04, "db": -6.0, "pitch": 0.5, "sound": true},   # 拍立得坏了：快门按下去，闷闷的一声
	&"lens": {"file": "lamp", "from": 0.8, "to": 1.6, "pitch": 1.4, "db": -8.0},   # 原图透镜照上去
	&"buy_fail": {"file": "click", "from": 0.04, "db": -8.0, "pitch": 0.6, "gap": 0.1, "sound": true},   # 商店：钱不够 / 没有警告，点了灰键
	# D 区的紧张声（NightMusic：底子和梗的幽灵是它自己放的循环，这些是一下一下的；Audio/music/make_music.py 做的）
	&"scan_ping": {"file": "scan_ping"},          # 人脸识别的声呐：低低地「咚」一声，长长的暗尾巴（越来越密）
	&"record_skip": {"file": "record_skip"},      # 停住的唱片自己跳了几下针
	&"reverse_swell": {"file": "reverse_swell"},  # 倒放的一小段唱片，涨到最响突然断掉
	&"tension_static": {"file": "static", "from": 3.0, "to": 3.6},   # 一下雪花，像信号被什么挡了一下
	# 一直响着的底噪（RoomTone）
	&"fan": {"file": "fan", "loop": true},        # 机箱风扇（还没有文件；沙沙的黑胶底噪在背景音乐里，见 NightMusic）
	&"rain": {"file": "rain", "loop": true},      # 窗外的雨（校园版跟着天气，Shared/room_tone.gd）
}


## 这个声音放哪个文件；还没有文件时是 ""。
static func path(id: StringName) -> String:
	if not SOUNDS.has(id):
		return ""
	for ext in EXTENSIONS:
		var p := "%s%s.%s" % [DIR, SOUNDS[id].file, ext]
		if ResourceLoader.exists(p):
			return p
	return ""


## 这个声音的音频；还没有文件时是 null。
## 载过的留着（_streams）：以前每响一次都现载一遍文件（放完播放器释放，没人引用就被放掉了），
## 网页上每次还要重新解码、交给浏览器，问一句话（对讲机、画面花一下、打字）手机上就卡一下（2026-10-13 实测）。
static var _streams := {}


static func stream(id: StringName) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var p := path(id)
	var s: AudioStream = null if p.is_empty() else load(p)
	_streams[id] = s
	return s


## 这个声音怎么放（SOUNDS），没写的键填上默认值。
static func info(id: StringName) -> Dictionary:
	var out := {"from": 0.0, "to": 0.0, "db": 0.0, "pitch": 1.0, "loop": false, "with": [], "gap": 0.0, "sound": false}
	out.merge(SOUNDS.get(id, {}), true)
	return out


## 在 parent 下面放一遍，放完自己释放。返回播放器；还没有文件（或者 gap 内不重复响）时返回 null。
## parent 暂停时声音也跟着停：游戏暂停时还要响的（设置菜单、开始菜单），parent 得是 PROCESS_MODE_ALWAYS。
static func play(parent: Node, id: StringName, volume_db := 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if not _start(player, parent, id, volume_db):
		player.free()
		return null
	for other: StringName in info(id).with:
		play(parent, other, volume_db)
	return player


## s 的一份会循环的拷贝（mp3 / ogg；wav 按导入设置）。拷贝，因为别处可能要把同一个文件只放一遍。
## （退出游戏时还在放的长声音，Godot 会在日志里报 ObjectDB 泄漏：停止要等下一次混音才生效，进程已经没了。无害，网页上不会退出。）
static func looping(s: AudioStream) -> AudioStream:
	if not ("loop" in s) or s.get("loop"):
		return s
	var copy := s.duplicate()
	copy.set("loop", true)
	return copy


## 长的声音在网页上边解码边放；短的照旧按 sample 放（反应快）。
static func stream_if_long(player: Node) -> void:
	var s := player.get("stream") as AudioStream
	if s != null and s.get_length() > STREAM_FROM:
		player.set("playback_type", AudioServer.PLAYBACK_TYPE_STREAM)


## 把 player 在 time 秒里淡出，然后释放（还没放完就要停的声音）。
static func fade_out(player: Node, time := 0.25) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	var tween := player.create_tween()
	tween.tween_property(player, "volume_db", -60.0, time)
	tween.tween_callback(player.queue_free)


# 把 player 设成声音 id，加到 parent 下面，开始放；没有文件时返回 false。
static func _start(player: AudioStreamPlayer, parent: Node, id: StringName, volume_db: float) -> bool:
	var s := stream(id)
	if s == null:
		return false
	var how := info(id)
	var now := Time.get_ticks_msec()
	var key := "%s@%s" % [how.file, how.from]      # 同一个文件截不同段（开灯 / 关灯）互不挡
	if how.gap > 0.0 and now - int(_started.get(key, -100000)) < how.gap * 1000.0:
		return false
	_started[key] = now
	player.stream = looping(s) if how.loop else s
	player.volume_db = how.db + volume_db
	player.pitch_scale = how.pitch
	player.bus = BUS if how.sound else MUSIC_BUS
	stream_if_long(player)
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	player.play(how.from)
	if how.to > how.from:
		var cut := player.create_tween()
		cut.tween_interval(maxf((how.to - how.from) / how.pitch - CUT_FADE, 0.0))
		cut.tween_property(player, "volume_db", -60.0, CUT_FADE)
		cut.tween_callback(player.queue_free)
	return true
