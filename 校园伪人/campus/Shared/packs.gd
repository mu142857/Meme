extends Node

## 自动加载「Packs」：分开下载的资源包（作者 2026-10-12：手机上加载太久，先只下必需的）。
## 网页版的主资源包（index.pck）里没有背景音乐、梗图是小一号的；另外两个包放在 index.html 旁边：
## - music.pck  背景音乐（Audio/music/：bgm、嘉豪の小曲、空档噪声，约 4MB；原来前作那套唱片约 14MB）。开机本来就不要声音，
##              所以进游戏以后在后台下载，下好了 NightMusic 才开始放（music_ready）。
##              极简画质（Settings.lite）不下载、也不装（下过的也不装，省得手机上解码音乐）；换出极简时 want_music。
## - hd.pck     清晰模式的高清梗图（同样的路径，导入时不缩小）。只有设置里选了「清晰」才下载；
##              下好以后之后每次开游戏都先装上，从下一张加载的梗图开始变清晰。
## 包和它们的大小、校验码由 bilibili/export_web.sh 写进 res://Data/packs.json。
## 下好的包存在 user://（网页上是浏览器的 IndexedDB），校验码对得上就不再下载：只有更新了内容才重下。
## 不在网页上（编辑器里、桌面版）所有东西都在工程里，这些都直接跳过。

signal music_ready
signal hd_progress(done: int, total: int)   # 高清包下载进度（字节）
signal hd_ready

const MANIFEST := "res://Data/packs.json"
const STATE := "user://packs.cfg"            # 下好的包的校验码

var manifest := {}
var music_loaded := false
var hd_loaded := false
var hd_downloading := false
var _music_req: HTTPRequest
var _hd_req: HTTPRequest


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):                       # 浏览器控制台里看音频缓冲有没有按 project.godot 的 output_latency.web 生效
		print("Packs: 音频输出延迟 %.0f ms，混音 %d Hz" % [AudioServer.get_output_latency() * 1000.0, AudioServer.get_mix_rate()])
	if FileAccess.file_exists(MANIFEST):
		var d = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		manifest = d if d is Dictionary else {}
	if _split("hd") and Settings._phone() and FileAccess.file_exists("user://hd.pck"):
		# 手机 1.6 起不用高清包，可以前下过的还在 user://：网页上 user:// 每次启动都整个读进内存（浏览器 IndexedDB 同步过来），
		# 白占 27MB。删掉，下次启动就省了（1.7，2026-10-25：有玩家启动时内存不够，报 Parameter "mem" is null）。
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://hd.pck"))
		print("Packs: 手机上删掉以前下的高清包")
	if Settings.safe:                               # 安全启动（连着两次没进到开始菜单、或者上次启动内存不够）：分包一个都不装、不下
		print("Packs: 安全启动，跳过分包")
		music_loaded = not _split("music")
		return
	music_loaded = not _split("music") or (not Settings.lite and _mount("music", false))
	if hd_wanted() and not Settings.smooth:
		hd_loaded = _mount("hd", true)
		if not hd_loaded:                            # 清晰模式开机，可是高清包以前没下成功：接着下
			_after_title(want_hd)
	if not music_loaded and not Settings.lite:
		_after_title(_download_music)


## 进到开始菜单（或者已经在上夜班）以后再做：下音乐包、高清包不跟启动抢内存（1.7，2026-10-25）。以前是开机 0.5 秒、2 秒就开始下。
func _after_title(f: Callable) -> void:
	while true:
		await get_tree().create_timer(0.5).timeout
		var s := get_tree().current_scene
		if s != null and (s.get("title") != null or s.get("night") != null or s.get("tutorial") != null):
			break
	await get_tree().create_timer(1.0).timeout
	f.call()


## 这个包是不是分出去了（网页版、清单里有它）。
func _split(key: String) -> bool:
	return OS.has_feature("web") and manifest.has(key)


## 高清包有多大（MB，给教学的提示和设置菜单用）；没分出去的是 0。
func hd_mb() -> float:
	return float(manifest.get("hd", {}).get("bytes", 0)) / 1048576.0 if _split("hd") else 0.0


## 要不要高清包：网页版分出去了、而且不是手机。
## 手机上的「清晰」只提高渲染分辨率，不下也不装高清包，以前下好的也不装（作者 2026-10-25）：玩家发回的诊断记录里
## 丢画面的都是清晰画质，模拟手机上清晰比极简多占约 225MB，高清包让 wasm 堆 67 → 138MB（Toy 手册第八节「玩着玩着黑屏」）。
func hd_wanted() -> bool:
	return _split("hd") and not Settings._phone()


## 清晰模式要的高清包：已经装上 / 不需要 → true。
func hd_ok() -> bool:
	return hd_loaded or not hd_wanted()


var hd_downloaded := false      # 这次下好了、但下完时玩家已经切回流畅：先不装（装上就卸不掉，流畅模式也得解大图）


## 设置里选了「清晰」：没装就开始下载（进度看 hd_progress，下好发 hd_ready）。
func want_hd() -> void:
	if hd_ok() or hd_downloading:
		return
	if _mount("hd", true):                   # 以前下过、只是这次开游戏时是流畅模式没装
		hd_loaded = true
		hd_ready.emit()
		return
	hd_downloading = true
	_hd_req = _fetch("hd", func(ok: bool) -> void:
		hd_downloading = false
		hd_downloaded = ok
		hd_loaded = ok and not Settings.smooth and _mount("hd", true)   # 下完时又切回流畅了：文件留着，下次选清晰再装
		hd_ready.emit())                      # 失败也发：设置菜单收起进度、写「下载失败」（看 hd_loaded / hd_downloaded）


func hd_bytes() -> Vector2i:
	if _hd_req == null or not is_instance_valid(_hd_req):
		return Vector2i.ZERO
	return Vector2i(_hd_req.get_downloaded_bytes(), int(manifest.get("hd", {}).get("bytes", 0)))


func _process(_d: float) -> void:
	if hd_downloading:
		var b := hd_bytes()
		hd_progress.emit(b.x, b.y)


var _music_tries := 0
var _music_busy := false        # 正在下，或者下失败了、等着重试


## 背景音乐包分出去了（网页版）。
func music_split() -> bool:
	return _split("music")


## 设置里从极简换出去：音乐包已经有了就装上、返回 true；没有就开始下载（下好了发 music_ready），返回 false。
func want_music() -> bool:
	if music_loaded:
		return true
	if _mount("music", false):
		music_loaded = true
		music_ready.emit()
		return true
	if not _music_busy:
		_download_music()
	return false


func _download_music() -> void:
	if Settings.lite or music_loaded:          # 等重试的时候换成了极简：不下了
		_music_busy = false
		return
	_music_busy = true
	_music_tries += 1
	_music_req = _fetch("music", func(ok: bool) -> void:
		music_loaded = ok and _mount("music", false)
		if music_loaded:
			_music_busy = false
			music_ready.emit()
		else:                                    # 网不好：过一会儿再试，一直试（间隔最长一分钟）
			get_tree().create_timer(minf(8.0 * _music_tries, 60.0)).timeout.connect(_download_music))


## 下好的包在 user:// 里、校验码对得上 → 装上，返回 true。replace：同名的文件换成包里的（高清图盖掉小图）。
func _mount(key: String, replace: bool) -> bool:
	var path := "user://%s.pck" % key
	if not FileAccess.file_exists(path):
		return false
	var cfg := ConfigFile.new()
	cfg.load(STATE)
	if str(cfg.get_value("md5", key, "")) != str(manifest[key].get("md5", "")):
		print("Packs: %s 是旧的，重新下载" % key)
		return false
	var f := FileAccess.open(path, FileAccess.READ)       # 校验码只是记下来的：再对一下文件本身的大小，下了一半、被别的游戏改过的不装
	var size := f.get_length() if f != null else -1
	if size != int(manifest[key].get("bytes", -2)):
		print("Packs: %s 大小不对（%d），重新下载" % [key, size])
		return false
	var ok := ProjectSettings.load_resource_pack(path, replace)
	print("Packs: 装上 %s：%s" % [key, ok])
	return ok


## 从 index.html 旁边下载 key 的包，对好大小写进 user://、记下校验码。done(ok)。
## 不用 HTTPRequest 的 download_file：网页版上它不会真的写出文件（实测大小对了，文件却不存在）。先收在内存里再自己写。
func _fetch(key: String, done: Callable) -> HTTPRequest:
	var info: Dictionary = manifest[key]
	var url := str(JavaScriptBridge.eval("new URL('%s', document.baseURI).href" % str(info.file), true)) \
			+ "?v=" + str(info.get("md5", ""))       # 内容变了地址就变：别拿到浏览器缓存里的旧包
	var req := HTTPRequest.new()
	req.download_chunk_size = 1 << 18
	req.body_size_limit = int(info.get("bytes", 0)) + 1024
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() == int(info.get("bytes", -1))
		if ok:
			var f := FileAccess.open("user://%s.pck" % key, FileAccess.WRITE)
			ok = f != null
			if ok:
				f.store_buffer(body)
				f.close()                            # 网页上关文件时才写进浏览器存储（IndexedDB）
				var cfg := ConfigFile.new()
				cfg.load(STATE)
				cfg.set_value("md5", key, str(info.get("md5", "")))
				cfg.save(STATE)
		print("Packs: 下载 %s：result=%d code=%d 字节=%d/%d ok=%s" % [key, result, code, body.size(), int(info.get("bytes", -1)), ok])
		done.call(ok))
	if req.request(url) != OK:
		req.queue_free()
		done.call(false)
		return null
	return req
