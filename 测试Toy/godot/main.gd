extends Node2D
## 测试 Toy：启动后告诉网页「第一个场景到了」，然后等网页叫它加载大图和长音乐（window.probeHeavy）。

var _first_frame := true
var _heavy_report := {}      # 第 4 步的结果：等画出一帧再报，看主循环还在不在跑
var _heavy_frames := 0
var _heavy_cb: JavaScriptObject
var _label: Label


func _ready() -> void:
	_label = Label.new()
	_label.text = "Godot 空场景已启动"
	_label.position = Vector2(8, 8)
	add_child(_label)
	if OS.has_feature("web"):
		_heavy_cb = JavaScriptBridge.create_callback(_on_heavy)
		JavaScriptBridge.get_interface("window").probeHeavy = _heavy_cb
		_tell("ready", {"static_mem": OS.get_static_memory_usage()})


func _process(_delta: float) -> void:
	if _first_frame:
		_first_frame = false
		_tell("first_frame", {"static_mem": OS.get_static_memory_usage()})
	if not _heavy_report.is_empty():
		_heavy_frames += 1
		if _heavy_frames >= 2:
			_tell("heavy_frame", {"frames": _heavy_frames})
			_heavy_report = {}


func _tell(what: String, data: Dictionary) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("window").probeFromGodot(what, JSON.stringify(data))


## 网页点了第 4 步：生成一张 4096×4096 的图、一段 3 分钟的立体声 WAV，放出来，报内存。
func _on_heavy(_args: Array) -> void:
	var t0 := Time.get_ticks_msec()
	var img := Image.create_empty(4096, 4096, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.5, 0.3))
	for i in 64:
		img.fill_rect(Rect2i(i * 64, i * 64, 64, 64), Color(1, 1, 1))
	var tex := ImageTexture.create_from_image(img)
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.centered = false
	sprite.scale = Vector2(180.0 / 4096.0, 180.0 / 4096.0)
	sprite.position = Vector2(140, 0)
	add_child(sprite)
	var t_img := Time.get_ticks_msec()
	# 1 秒的正弦波，拼成 180 秒（44.1kHz 立体声 16 位，约 32MB）
	var sec := PackedByteArray()
	sec.resize(44100 * 4)
	for i in 44100:
		var v := int(sin(TAU * 220.0 * i / 44100.0) * 3000.0)
		sec.encode_s16(i * 4, v)
		sec.encode_s16(i * 4 + 2, v)
	var pcm := PackedByteArray()
	for i in 180:
		pcm.append_array(sec)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = 44100
	wav.data = pcm
	var player := AudioStreamPlayer.new()
	player.stream = wav
	player.volume_db = -24.0
	add_child(player)
	player.play()
	_label.text = "大图 + 3 分钟音乐已加载"
	_heavy_report = {
		"image_ms": t_img - t0,
		"audio_ms": Time.get_ticks_msec() - t_img,
		"image_bytes": img.get_data_size(),
		"audio_bytes": pcm.size(),
		"static_mem": OS.get_static_memory_usage(),
		"static_peak": OS.get_static_memory_peak_usage(),
	}
	_heavy_frames = 0
	_tell("heavy", _heavy_report)
