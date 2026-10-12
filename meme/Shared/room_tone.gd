class_name RoomTone
extends Node

## 屋里一直响着的底噪（设计草案：风扇嗡嗡、雨声）。Main 下面一个。算音乐，走 Music 总线（设置里的「音乐」；Sfx 按 SOUNDS 分）。
##   fan   机箱风扇：跟着显示器电源走（开机时转起来，一晚结束关机时停），第一页离主机近、响一点，第二页远一点
##   rain  窗外的雨：一直在
## 两个都还没有文件（Audio/sfx/fan.*、rain.*），放进去就会响，不用改代码；响度在 LEVELS 里调。
## 沙沙的黑胶底噪在背景音乐里（NightMusic），这里不再放（原来的电流声和它是同一段录音）。
## 游戏暂停（设置菜单、主菜单）时底噪照样响。

## 名字 -> 响度（dB，叠在 Sfx.SOUNDS 的 db 上）
const LEVELS := {&"fan": -24.0, &"rain": -22.0}
const POWERED := &"fan"      # 跟着电源、跟着页走的那一层
const PAGE2_DB := -8.0       # 第二页：再小这么多
const SILENT := -60.0

var _players := {}           # 名字 -> 播放器
var _power := 0.0            # 屏幕电源 0～1
var _page := 1
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: StringName in LEVELS:
		var p := Sfx.play(self, id, SILENT)
		if p != null:
			_players[id] = p
	_mix()
	for id: StringName in LEVELS:
		if id != POWERED:
			_fade(id, 1.5)


## 通电 / 断电：风扇 fade 秒里转起来或者停下。
func set_power(on: bool, fade := 0.5) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void:
		_power = v
		_mix(), _power, 1.0 if on else 0.0, fade)


## 换页：风扇声跟着远近变。
func set_page(page: int) -> void:
	_page = page
	_mix()


func _mix() -> void:
	var p: AudioStreamPlayer = _players.get(POWERED)
	if p == null:
		return
	var db: float = Sfx.info(POWERED).db + LEVELS[POWERED] + (PAGE2_DB if _page == 2 else 0.0)
	p.volume_db = maxf(db + linear_to_db(maxf(_power, 0.001)), -80.0)


func _fade(id: StringName, time: float) -> void:
	var p: AudioStreamPlayer = _players.get(id)
	if p != null:
		create_tween().tween_property(p, "volume_db", Sfx.info(id).db + LEVELS[id], time)
