class_name CctvFeed
extends Node

## 监控画面：单元走廊 + 来访者 + 老电视滤镜 + 问话。放在 PageMonitors 下面（做成它的子节点），
## 第一页隐藏时这些也跟着隐藏。教学关和测试场景共用。
## - 来访者（set_visitor）：一个字典，见 Data/test_visitors.json：idle 平时的图、talk 说话的图、loop 动作循环、
##   voice 声音、answers 问题 -> 回答、meme 档案 id。
## - 摆放看图的边：图被切齐的那条边贴到画面的同一条边上（胸像贴底边，头像撑满宽度，全身像站在地上）。
## - 换姿势时画面花一下（滤镜的 burst），最花的时候换图。
## - 直接点监控画面（或按住说话键、空格）弹出问题列表，点一个问；画面上先出你的问题，再一个字一个字出回答。
##   列表分两层：「问身份 →」「问学校 →」「问外貌 →」，外貌问题是 visitor.look_qs（Shared/anomaly.gd 的「外貌问话」），
##   学校问题是 visitor.school_qs（Shared/school.gd）。
## - 走廊：来访者走进它要去的单元（Game.UNITS，按档案里的 kind；假货可能走错：unit_override），
##   背景换成那个单元的走廊（Art/feed/feed_corridor_A～F.png），左上角机位跟着变。
##   F 是禁区（Game.FORBIDDEN）：任何东西都不该出现在那里；那条走廊上会动的部分在 Shared/forbidden_zone.gd。
## - 来访者可以自带背景（backdrop：走进单元后背景换成它，比如木木用他的头像）、按像素画显示（pixel：最近邻，
##   不平滑）；stand = true 时不管图边切没切齐，都站在地上。
## - 它也会主动开口（prompt）：字幕一个字一个字出它的话，下面出几个回答让你选，选完画面上出「你：……」。
## - 人脸识别读数：识别中 → 未识别到人脸 → 读数窗闪几下 → 识别类型：××（档案里的 kind；假货可能被改过：kind_override）。
## - 假货的怪异（VisitorGen + Shared/anomaly.gd，目录在 Data/anomalies.json）在这里表现出来：
##   visitor.fx    → 来访者图上的着色器参数（Shared/visitor_fx.gdshader），每次换来访者先全部重置再套
##   visitor.act   → 动作：站位/大小/呼吸（真身也有一点随机）、飘、陷、抖、摇、歪、闪、瞬移、没影子、两个影子、
##                   一说话就转身、一胀一缩、往前凑、动作循环停住或太快
##   visitor.audio / audio_fx / pitch → 声音：变调、回声、空房间、破音、隔墙、电话音、双声、卡顿、迟到、断掉、没声
##   talk_speed / talk_pause → 说话快慢；visitor.read → 读数：闪过「识别到人脸」、卡住、乱码、两个类型来回跳
## - 音效（Shared/sfx.gd）：画面花一下是一小段雪花声；读数窗闪是「嘀」的短音、出结果是一声「嘀」；问话按下对讲机沙一下、
##   答完松开再沙一下；字幕一个字一个字出来时轻轻地嗒（它自己的声音正在放时不嗒）；封存是警报 → 无信号的雪花 → 清除成功。
##   来访者出现前先听到通道里的脚步声（arrive）。切到第二页时这块屏幕上的声音小一点（PAGE2_DB）。
## - 来访者的声音走 FX_BUS（怪异的回声、破音……），播放器设成 PLAYBACK_TYPE_STREAM：网页上 sample 不吃总线效果，stream 吃。

signal asked(question: String)
signal answered(question: String)
signal scanned(kind: String)
signal chosen(option: String)
signal unit_changed(unit: String)       # 监控切到了另一个单元（NightMusic 跟着换这个单元的音乐）
signal visitor_changed(v: Dictionary)   # 走廊里换人了；空字典 = 没人了（NightMusic 的 D 区跟着换梗的幽灵）
signal mate_clicked                     # 两人同框（同桌结伴）：点了画面另一边 / 列表里「换问另一位」（Night 切换问话对象）
signal ask_blocked                      # 它还在说话时点了画面（问话列表不出来）：夜班贴张便利贴说一声，不然像卡死了

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const SHADER: Shader = preload("res://Shared/cctv.gdshader")
const FX: Shader = preload("res://Shared/visitor_fx.gdshader")
const VISITOR_H := 150.0
const FLOOR_Y := 190.0
const SHADOW_TEX := Vector2i(64, 16)
const TYPE_SPEED := 0.05
const HOLD := 2.2
const BURST_TIME := 0.22
const EDGE_CUT := 0.25
const BUST_H := 0.9
## 着色器参数的默认值：换来访者时先全部恢复，再套这一位的 fx
const FX_DEFAULTS := {
	"seed": 0.0, "hue_shift": 0.0, "gray": 0.0, "saturate": 0.0, "invert": 0.0, "posterize": 0.0, "channel_swap": 0.0,
	"tint": Color(1, 1, 1, 0), "pale": 0.0, "dark": 0.0, "symmetric": 0.0, "flip_v": 0.0, "warp_head": 0.0,
	"warp_long": 0.0, "squash": 0.0, "wave": 0.0, "melt": 0.0, "slices": 0.0, "twist": 0.0, "pixelate": 0.0, "blur": 0.0,
	"lean": 0.0, "stain": 0.0, "stain_color": Color(0.32, 0.05, 0.07), "stain_scale": 9.0, "stripes": 0.0,
	"stripe_color": Color(0.1, 0.1, 0.12), "spots": 0.0, "spot_color": Color(0.1, 0.1, 0.12), "cracks": 0.0, "holes": 0.0,
	"fade": 0.0, "ghost": 0.0, "ghost_offset": Vector2(0.06, 0), "outline": 0.0, "outline_color": Color(0.9, 0.2, 0.2),
	"static_skin": 0.0, "scan_skin": 0.0, "pulse": 0.0, "eye_glow": 0.0, "eye_color": Color(1, 0.12, 0.08), "eye_hollow": 0.0,
	"eye_white": 0.0, "eye_big": 0.0, "eye_small": 0.0, "eye_shift": Vector2.ZERO, "eye_one": 0.0,
	"eye_extra": Vector3(-1, -1, -1), "eye_tears": 0.0, "tears_color": Color(0.05, 0.03, 0.06), "eye_spin": 0.0,
	"mouth_gone": 0.0, "mouth_wide": 0.0, "mouth_dark": 0.0, "mouth_extra": Vector2(-1, -1), "mouth_up": 0.0,
}
## 声音效果的总线（第一次用时建，接到 Sound 上）；audio_fx 选开哪一个
const FX_BUS := &"VisitorFX"
const BUS_EFFECTS := ["echo", "reverb", "distort", "lowpass", "bandpass"]
## 脚步声先响多久，来访者才出现在画面里
const STEPS_LEAD := 0.8          # 每晚第一位：先听到脚步声，这么久以后人才出现（判完一位接下一位用 NEXT_LEAD）
const NEXT_LEAD := 0.45          # 判完一位、下一位接着来（作者 2026-10-23：判完到下一位等太久，压到 1 秒左右）
const LOOP_HOLD := 2.5         # 「从头识别」：类型显示几秒后重新识别
## 在第二页时，监控屏上的音效小这么多（人在下面，屏幕在上面）
const PAGE2_DB := -8.0

var visitor: Dictionary = {}
var talking := false
var can_ask := true            # 为 false 时点画面不出问题列表
var _menu_shown_at := 0        # 问题 / 回答列表刚出来的一小会儿不认点击：连点画面时第二下不会直接点中某一条
var voice_on_answer := true    # 回答时放不放它的声音（教学关前半段不放，免得笑声提前露馅）
var choosing := false          # 它主动问你话、等你选回答的时候（这时点画面不会收起选项）
## 问题列表分两层（作者 2026-10-12）：先选问身份还是问外貌，再选具体问题。"" = 第一层
var _menu_group := ""
const GROUP_ID := "问身份"
const GROUP_LOOK := "问外貌"
const GROUP_SCHOOL := "问学校"   # 校园版：同桌、学号、课表、班主任（visitor.school_qs，Shared/school.gd）
const MENU_BACK := "← 返回"

var _page: Node2D
var _screen := Rect2()
var _feed: Control
var _bg: TextureRect
var _light: ColorRect             # 走廊的灯：正片叠底盖在走廊和来访者上面（变暗、泛红、乱闪），画面上的字不受影响
var unit := "A"                # 现在监控切在哪个单元
var _zone: ForbiddenZone       # F 区会动的部分：滴落、暗红底光、灯闪、背后的黑影、留下的液体
var _body: Sprite2D
var _holder: Node2D
var _shadow: Sprite2D
var _caption: Label
const CAPTION_H := 52.0      # 字幕框高：放得下三行，字从底下往上排
const MENU_INSET := 6.0       # 问话列表离监控画面左边、下边的距离
var _cam: Label
var _rec: Label
var _tv: ShaderMaterial
var _cheap: CheapTV          # 极简画质的便宜滤镜（Shared/cheap_tv.gd）
var _menu: PanelContainer
var _menu_list: VBoxContainer
var _voice: AudioStreamPlayer
var _base := 1.0
var weather := "晴"             # 今天的天气（Shared/weather.gd）：下雨时画面上有雨丝、地面发暗，打伞的人头上有伞
var _wet: ColorRect            # 下雨：校门口整片暗一点、偏冷
var _rain: Array = []          # 两层雨丝（近的快、远的慢），往下滚
var _rain_y := 0.0
var _umbrella: Sprite2D
var _dark: ColorRect           # 特殊日「停电晚自习」：整片黑，只有手电筒照着的一圈亮（set_blackout）
var _blackout := false
var _torch := Vector2(121, 110)
var _bib: Bib                  # 特殊日「运动会」：胸前的号码布（_place_bib）
## 两人同框（同桌结伴，Night 管谁是选中的）：选中的那位是 visitor，照常用 _holder/_body 那一整套（动作、问话、识别）；
## 旁边那位是 _mate，静止站着、暗一点（_mate_body 有自己的着色器参数，五官怪异照样在它脸上）。两人各站一边、缩小一点。
var _mate: Dictionary = {}
var _pair_side := 0            # 选中这位站哪边：-1 左、1 右；0 = 一个人
var _mate_holder: Node2D
var _mate_body: Sprite2D
var _mate_fx: ShaderMaterial
var _mate_bib: Bib
var _mate_base := 1.0
const PAIR_DX := 0.25          # 两人各离画面中线多远（画面宽的比例）
const PAIR_SCALE := 0.8
const MATE_DARK := 0.3
const MATE_ITEM := "换问另一位 ⇄"
const TORCH_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform vec2 center;
uniform vec2 size;
uniform float radius = 66.0;
void fragment() {
	float d = distance(UV * size, center);
	float a = smoothstep(radius * 0.55, radius, d);
	COLOR = vec4(0.0, 0.0, 0.02, mix(0.0, 0.93, a));
}
"""
const RAIN_TEX := preload("res://Art/feed/rain.png")
const UMBRELLA_TEX := preload("res://Art/feed/umbrella.png")
const UMBRELLA_TOP := 34.0     # 伞面下沿最高放到画面这一行（再往上就看不见伞了）
var _body_w := 0.0                # 来访者在画面里有多宽（像素），影子按它定大小和偏移
var _shadow_scale := Vector2(1.6, 1.0)
var _edges := {}
static var _pre_edges = null


## Data/edges.json：每张梗图四条边切没切（美术/_工具/预算图.gd 算的）。
static func pre_edges() -> Dictionary:
	if _pre_edges == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://Data/edges.json")) if FileAccess.file_exists("res://Data/edges.json") else {}
		_pre_edges = d if d is Dictionary else {}
	return _pre_edges
var _loop: Array = []
var _loop_paths: Array = []      # 这一位的动画帧路径；_loop 里是已经载好的那几张
var _loop_t := 0.0
var _t := 0.0
var _scan_id := 0
var _memes: Array = []
var _fx: ShaderMaterial
var _card: Control             # 封存后盖在画面上的「无信号 / 清除成功」
var _card_title: Label
var _card_sub: Label
var _alarm: ColorRect          # 封存时监控屏闪红
var _boot: Control             # 开机黑板屏：进度条 + 自检的字
var _boot_status: Label
var _boot_pct: Label
var _boot_head: Label           # 蓝屏中间那行：「正在开机」/「正在重启」
var _boot_bar: Control
var _boot_p := 0.0
var _act: Dictionary = {}         # 这位来访者的动作（visitor.act）
var _shadow2: Sprite2D            # 「两个影子」的第二个
var _voice2: AudioStreamPlayer    # 「两个声音叠在一起」的第二个
var _turned := false              # 「一说话就转身」：现在是不是转过去了
var _flicker_t := 0.0
var _teleport_t := 0.0
var _creep := 0.0
var _twin: Sprite2D               # 「一模一样的站着两个」的第二个
var _clock := 0.0                 # 监控上显示的时间：开机以后过了几秒（倒着走的来访者会往回减）
const START_SECONDS := 2 * 3600 + 47 * 60    # 开机时是 02:47:00


func _ready() -> void:
	_page = get_parent()
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Art/page1.json"))
	var s: Array = g.cctv.screen
	_screen = Rect2(s[0], s[1], s[2], s[3])
	_memes = JSON.parse_string(FileAccess.get_file_as_string("res://Data/memes.json"))
	_ensure_fx_bus()
	_voice = AudioStreamPlayer.new()
	_voice.bus = FX_BUS
	_voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_voice)
	_voice2 = AudioStreamPlayer.new()
	_voice2.bus = FX_BUS
	_voice2.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_voice2)
	_build_feed()
	_build_input(g)
	clear_visitor()


func _process(delta: float) -> void:
	_t += delta
	if _body.texture != null and not visitor.get("no_body", false):   # 不能按 _body.visible 判：「时不时消失」「一说话就不见」
		_animate_act(delta)                                           # 把它藏起来以后，要靠这里每帧再把它放出来
		_place_umbrella()
	elif _umbrella != null:
		_umbrella.visible = false
	elif _light == null:
		pass
	elif _lights_broken():                         # 今夜快讯说这个单元的灯坏了：没人的时候走廊也在闪
		_light.color = Color(Color.WHITE * _flicker(), 1.0)
	elif _light.color != Color.WHITE:              # 人走了：上一位带来的灯光（闪、暗、红）别留在空走廊上
		_light.color = Color.WHITE
	_rec.visible = fmod(_t, 1.2) < 0.7 or _act.get("rec_off", false)
	_scroll_rain(delta)
	if _blackout:
		_move_torch(delta)
	if _mate_holder.visible:                         # 旁边那位：只轻轻呼吸
		_mate_body.scale.y = _mate_base * (1.0 + 0.008 * sin(_t * 1.7))
	if not _act.get("time_freeze", false):
		_clock += -delta if _act.get("time_back", false) else delta
	var c := START_SECONDS + int(floorf(maxf(_clock, -START_SECONDS)))   # 倒着走也能一直往回退（不会卡在开机那一刻）
	_cam.text = "CAM-01 校门口 %s  %02d:%02d:%02d" % [weather, (c / 3600) % 24, (c / 60) % 60, c % 60]
	if _loop.size() < _loop_paths.size():          # 还没载完的动画帧：一帧载一张
		_loop.append(load(_loop_paths[_loop.size()]))
	elif not _warm.is_empty():                     # 动画帧载完了：说话的姿势、声音也先一帧载一样，问话时就不用现载
		_res(_warm.pop_back())
	if not _loop.is_empty() and not talking and not _act.get("frozen", false):
		_loop_t += delta * float(_act.get("loop_speed", 1.0))
		var f: Texture2D = _loop[int(_loop_t * float(visitor.get("loop_fps", 8))) % _loop.size()]
		if f != _body.texture:
			_place(f)


func _unhandled_input(event: InputEvent) -> void:
	if _page.visible and event.is_action_pressed(&"ui_accept") and not event.is_echo():
		toggle_menu()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# 来访者
# ---------------------------------------------------------------------------

## 这位来访者的图和声音：载过一次就留着，换人时才放掉。
## 以前每问一句都现载说话的姿势、答完再现载平时的样子（上一张没人引用就被放掉了），
## 手机上每句话卡两下（2026-10-13 实测：CPU 降速 6 倍时每句 120~170ms）。
var _held := {}
var _warm: Array = []           # 还没载的（_process 里一帧载一样）


func _res(path: String) -> Resource:
	if path == "":
		return null
	if not _held.has(path):
		_held[path] = load(path)
	return _held[path]


## 换来访者（画面花一下）。scan = true 时顺便跑一遍人脸识别读数。
func set_visitor(v: Dictionary, scan := true) -> void:
	visitor = v
	_held = {}
	_warm = []
	for p in v.get("talk", []):
		_warm.append(str(p))
	if str(v.get("voice", "")) != "":
		_warm.append(str(v.voice))
	visitor_changed.emit(v)
	_voice.stop()
	talking = false
	_caption.text = ""
	_menu.visible = false
	_loop = []
	_loop_t = 0.0
	_loop_paths = Array(v.get("loop", []))         # 动画帧一帧一帧载（_process 里每帧载一张）：一下全载完，
	if not _loop_paths.is_empty():                  # 网页上主线程会卡上百毫秒，背景音乐的缓冲就断了
		_loop.append(load(_loop_paths[0]))
	_fill_menu()
	_voice.pitch_scale = float(v.get("pitch", 1.0))
	_apply_fx(v.get("fx", {}))
	_act = v.get("act", {})
	_turned = false
	_creep = 0.0
	_set_audio_fx(str(v.get("audio_fx", "")))
	var u := unit_of_visitor(v)
	burst(func() -> void:
		_set_unit(u)
		if v.has("cam_backdrop_unit"):                # 左上角是对的单元，画面是别的单元的走廊
			_bg.texture = load("res://Art/feed/feed_corridor_%s.png" % str(v.cam_backdrop_unit))
		if v.has("backdrop"):
			_bg.texture = load(str(v.backdrop))
		_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if v.get("pixel", false) else CanvasItem.TEXTURE_FILTER_LINEAR
		_card.visible = false
		_body.visible = not v.get("no_body", false)   # no_body：只有背景（木木只用他的头像当画面）
		_place(_res(v.idle))
		_place_mate())
	if scan:
		run_scan()


## 先听到通道里的脚步声，lead 秒后它才出现（set_visitor）。可以 await。
func arrive(v: Dictionary, scan := true, lead := STEPS_LEAD) -> void:
	_sfx(&"steps")
	await get_tree().create_timer(lead, false).timeout
	set_visitor(v, scan)


## 监控屏上的音效：人在第二页时小一点。
func _sfx(id: StringName) -> void:
	Sfx.play(self, id, 0.0 if _page.visible else PAGE2_DB)


## 走廊里没人。
## 返回主菜单时（Main._back_to_title）：监控上只剩空走廊——来访者（连影子、分身）、字幕、问题列表、
## 「无信号」卡、红色警报都藏起来，走廊的灯色也先恢复正常；继续游戏时原样放回来。游戏这时是暂停的，画面不会自己再改。
var _standby := {}


func set_standby(on: bool) -> void:
	if on == not _standby.is_empty():
		return
	var parts := {"holder": _holder, "caption": _caption, "menu": _menu, "mate": _mate_holder}
	if on:
		for k: String in parts:
			_standby[k] = parts[k].visible
			parts[k].visible = false
		_standby["bg"] = _bg.modulate
		_bg.modulate = Color.WHITE
	else:
		for k: String in parts:
			parts[k].visible = _standby[k]
		_bg.modulate = _standby.bg
		_standby = {}
	# 「无信号 / 清除成功」字卡和红光不记 visible、只调透明度：返回主菜单再继续时（重启那几秒监控这一页在动），
	# 封存动画后半截可能正好把字卡收掉；要是按进待机前记下的「开着」放回去，字卡会一直盖在监控上
	for n: CanvasItem in [_card, _alarm]:
		n.modulate.a = 0.0 if on else 1.0


func clear_visitor() -> void:
	_scan_id += 1                    # 上一位的人脸识别还在跑的话就此作废，别把「已归档」冲掉、别对着空走廊一直嘀
	if _zone != null:
		_zone.leave_stain()
	visitor = {}
	visitor_changed.emit({})
	_act = {}
	if _bg != null:
		_bg.modulate = Color.WHITE
	_loop = []
	_loop_paths = []
	_body.visible = false
	_body.texture = null                       # 人走了，图也放掉（不然上一位的几张高清图一直占着显存）
	_twin.visible = false
	_twin.texture = null
	_bib.visible = false
	_shadow.visible = false
	_caption.text = ""
	_menu.visible = false


## 前摇（作者 2026-10-12：要留时间看场景）：下一位来之前，镜头先切到它要去的那个单元，空走廊摆 look 秒
## （哪个单元、走廊什么样），然后才响脚步声、人才进来（arrive）。封存后停在「清除成功」卡上的，也在这里一花切走。可以 await。
## 校园版只有校门一个机位：每晚第一位看一眼 PRE_LOOK；判完接下一位 look = 0（作者 2026-10-23：间隔太长），
## 放行后画面已经是空校门，不再花一下（不然连着两下雪花），读数也留着「已放行」直到下一位开始识别。
const PRE_LOOK := 1.0


func preview_unit(v: Dictionary, look := PRE_LOOK) -> void:
	var u := unit_of_visitor(v)
	var back := str(v.get("cam_backdrop_unit", ""))
	if look <= 0.0 and not _card.visible and back == "" and u == unit:
		return
	burst(func() -> void:
		_card.visible = false
		_set_unit(u)
		if back != "":                                   # 左上角写着对的单元，画面是别的单元的走廊：前摇里就是这样
			_bg.texture = load("res://Art/feed/feed_corridor_%s.png" % back))
	if look <= 0.0:
		return
	_page.set_readout("待机中")
	await get_tree().create_timer(look, false).timeout


## 封存（约 1.3 秒，可以 await；作者 2026-10-23 嫌判完等太久，原来约 2.7 秒）：监控屏整块红光闪几下（警报；只闪这块屏，不是整个画面），监控画面猛花一下、人没了，
## 换成「无信号」（雪花 + 字闪），再花一下变「清除成功」，最后回到空走廊。读数跟着走：无信号 → 清除成功。
## hold_card = true（夜班里）：停在「清除成功」上就结束，不再花回这位的空走廊（作者：看着不对，应该直接下一个），
## 下一位的前摇（preview_unit）直接从卡上切走。教学关照旧回到空走廊。
func capture(hold_card := false) -> void:
	_scan_id += 1
	_voice.stop()
	talking = false
	_menu.visible = false
	_sfx(&"alarm")
	_alarm.visible = true
	var red := create_tween()
	for a: Array in [[0.7, 0.05], [0.15, 0.28], [0.6, 0.06], [0.1, 0.28], [0.45, 0.06], [0.0, 0.5]]:
		red.tween_property(_alarm, "color:a", a[0], a[1])
	red.tween_callback(func() -> void: _alarm.visible = false)

	var tw := create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, 0.12)
	tw.tween_callback(func() -> void:
		clear_visitor()
		_show_card("无信号", "NO SIGNAL", Color8(235, 70, 60))
		_sfx(&"no_signal")
		_tv.set_shader_parameter("noise_amount", 0.32)
		_tv.set_shader_parameter("glitch", 4.0)
		_page.set_readout("无信号"))
	tw.tween_method(_set_burst, 1.0, 0.0, 0.2)
	await tw.finished
	for i in 4:                                     # 「无信号」闪两下
		_card_title.visible = i % 2 == 0
		await get_tree().create_timer(0.1, false).timeout
	_card_title.visible = true

	tw = create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, 0.1)
	tw.tween_callback(func() -> void:
		_show_card("清除成功", "PURGE COMPLETE", Color8(150, 235, 160))
		_sfx(&"purge")
		_tv.set_shader_parameter("noise_amount", 0.05)
		_tv.set_shader_parameter("glitch", 1.0)
		_page.set_readout("清除成功"))
	tw.tween_method(_set_burst, 1.0, 0.0, 0.2)
	await tw.finished
	await get_tree().create_timer(0.3 if hold_card else 1.5, false).timeout
	if hold_card:
		return
	burst(func() -> void: _card.visible = false)


## 开机蓝屏摆出来，进度 0%（屏幕还黑着的时候先摆好，屏幕一闪露出来的就是它）。
## reboot = true：开始菜单点了「继续」，蓝屏上写「正在重启」。
func show_boot(reboot := false) -> void:
	_boot.visible = true
	_boot_head.text = "正在重启" if reboot else "正在开机"
	_set_boot(0.0, "")


## 跑开机进度条（约 1 秒，可以 await；作者 2026-10-23：没用的开机动画要快）：一段一段往前走，中间卡一下，每段换一行自检的字；
## 到 100% 停一下，画面花一下切到走廊。
func run_boot(reboot := false) -> void:
	for step: Array in [[0.12, 0.1, "检测内存……"], [0.31, 0.12, "检测硬盘……"], [0.38, 0.16, "连接 CAM-01 校门口……"],
			[0.66, 0.1, "载入人脸识别模块……"], [0.9, 0.14, "载入学生卡……"], [1.0, 0.08, "重启完成" if reboot else "启动完成"]]:
		_boot_status.text = step[2]
		var tw := create_tween()
		tw.tween_method(_set_boot.bind(step[2]), _boot_p, step[0], step[1])
		await tw.finished
		await get_tree().create_timer(randf_range(0.02, 0.06)).timeout
	await get_tree().create_timer(0.12).timeout
	burst(func() -> void: _boot.visible = false, true)   # 开机不要声音
	await get_tree().create_timer(BURST_TIME).timeout


func _set_boot(p: float, status: String) -> void:
	_boot_p = p
	_boot_status.text = status
	_boot_pct.text = "%d%%" % int(p * 100.0)
	_boot_bar.queue_redraw()


func _show_card(title: String, sub: String, color: Color) -> void:
	_card.visible = true
	_card_title.text = title
	_card_title.add_theme_color_override("font_color", color)
	_card_sub.text = sub
	_card_sub.add_theme_color_override("font_color", color.darkened(0.25))


func ask(question: String) -> void:
	if talking or visitor.is_empty():
		return
	var v := visitor                               # 这一问是问它的；中途换人或被封存就安静地停下
	talking = true
	_menu.visible = false
	asked.emit(question)
	_sfx(&"ptt")
	_page.get_node("CCTV/PttDown").visible = true
	_caption.add_theme_color_override("font_color", Color8(170, 200, 255))
	_caption.text = "你：" + question
	if visitor.get("talk_interrupt", false):        # 你还没问完它就答了
		_caption.text = "你：" + question.left(maxi(1, question.length() / 2)) + "——"
		await get_tree().create_timer(0.25, false).timeout
	else:
		await get_tree().create_timer(0.9, false).timeout
	_page.get_node("CCTV/PttDown").visible = false
	if _gone(v):
		return
	var pause := float(v.get("talk_pause", 0.0))
	if pause > 0.0:                                 # 「问完要愣很久才答」
		await get_tree().create_timer(pause, false).timeout
		if _gone(v):
			return
	var talk: Array = v.talk
	if _act.get("turn_talk", false):
		_turned = true
	swap_pose(_res(talk[randi() % talk.size()]))
	if voice_on_answer:
		play_voice(str(v.get("answers", {}).get(question, "")).begins_with("（小声）"))   # 今夜快讯「嗓子哑了」：真身小声说
	_caption.add_theme_color_override("font_color", Color8(240, 240, 220))
	var answer: String = str(v.answers.get(question, "……"))
	var speed := float(v.get("talk_speed", TYPE_SPEED))
	_caption.text = ""
	if speed <= 0.0:
		_caption.text = answer
	else:
		for ch in answer:
			_caption.text += ch
			_type_tick(ch)
			await get_tree().create_timer(speed, false).timeout
			if _gone(v):
				return
	if Game.has_buff("liedetector"):               # 商店的测谎服务：答完直接告诉你
		var lie: bool = v.get("lies", false)
		_caption.text = answer + ("【说谎】" if lie else "【真话】")
		_caption.add_theme_color_override("font_color", Color8(255, 120, 110) if lie else Color8(150, 236, 170))
	await get_tree().create_timer(HOLD, false).timeout
	if _gone(v):
		return
	_sfx(&"ptt_off")
	_caption.text = ""
	_turned = false
	swap_pose(_res(v.idle))
	talking = false
	answered.emit(question)


## 问着问着来访者没了（换人、被封存、一晚结束）：收起字幕，算这一问结束。
func _gone(v: Dictionary) -> bool:
	if is_same(visitor, v):
		return false
	_page.get_node("CCTV/PttDown").visible = false
	if visitor.is_empty():
		_caption.text = ""
	talking = false
	_turned = false
	return true


## 它主动问你一句，等你从 options 里选一个，返回选了哪个。
## color：字幕颜色，几个人轮流说话时用来分人（木木和三位 AI 姐姐）。
func say(line: String, hold := 2.0, color := Color8(240, 240, 220)) -> void:
	talking = true
	_menu.visible = false
	_caption.add_theme_color_override("font_color", color)
	_caption.text = ""
	for ch in line:
		_caption.text += ch
		_type_tick(ch)
		await get_tree().create_timer(TYPE_SPEED, false).timeout
	await get_tree().create_timer(hold, false).timeout
	_caption.text = ""
	talking = false


## （prompt 见下）它自己说一句不用你选的话用 say()，说完停 hold 秒。
func prompt(line: String, options: Array, color := Color8(240, 240, 220)) -> String:
	talking = true
	choosing = true
	_menu.visible = false
	_caption.add_theme_color_override("font_color", color)
	_caption.text = ""
	for ch in line:
		_caption.text += ch
		_type_tick(ch)
		await get_tree().create_timer(TYPE_SPEED, false).timeout
	_fill_menu(options)
	_menu.visible = true
	if "--auto-choose" in OS.get_cmdline_user_args():     # 调试截图：自动选第一个
		get_tree().create_timer(0.5).timeout.connect(func() -> void: chosen.emit(options[0]))
	var opt: String = await chosen
	_menu.visible = false
	choosing = false
	_caption.add_theme_color_override("font_color", Color8(170, 200, 255))
	_caption.text = "你：" + opt
	await get_tree().create_timer(1.2, false).timeout
	_caption.text = ""
	_fill_menu()
	talking = false
	return opt


## 字幕出一个字，轻轻嗒一下（空格、标点不嗒；它自己的声音正在放时也不嗒）。
func _type_tick(ch: String) -> void:
	if _voice.playing or ch in " ，。、！？…—「」：":
		return
	_sfx(&"type")


## 放它的声音（visitor.voice）。
func play_voice(quiet := false) -> void:
	if str(visitor.get("voice", "")) == "":
		return
	_voice.volume_db = -14.0 if quiet else 0.0
	_voice2.volume_db = _voice.volume_db
	var au: Dictionary = visitor.get("audio", {})
	if au.get("silent", false):                     # 「该出声的时候没声音」
		return
	_voice.stream = _res(visitor.voice)
	var late := float(au.get("late", 0.0))
	if late > 0.0:
		await get_tree().create_timer(late, false).timeout
	_voice.play()
	if au.get("double", false):                     # 第二个声音晚一点、低一点叠上去
		_voice2.stream = _voice.stream
		_voice2.pitch_scale = _voice.pitch_scale * 0.86
		get_tree().create_timer(0.09, false).timeout.connect(_voice2.play)
	var len := _voice.stream.get_length() / maxf(0.1, _voice.pitch_scale)
	if au.get("cut", false):                        # 说到一半断了
		get_tree().create_timer(len * 0.45, false).timeout.connect(_voice.stop)
	if au.get("stutter", false):                    # 开头卡两下
		for i in 2:
			await get_tree().create_timer(0.22, false).timeout
			if _voice.playing:
				_voice.seek(0.0)


## 它自己开始笑（教学关）：换几次说话的姿势，同时放声音 times 遍，最后回到平时的样子。
func laugh(times := 2) -> void:
	if visitor.is_empty():
		return
	talking = true
	_menu.visible = false
	var v := visitor
	var talk: Array = v.talk
	for i in times:
		swap_pose(_res(talk[i % talk.size()]))
		play_voice()
		var len := 2.0
		if _voice.stream != null:
			len = maxf(1.0, _voice.stream.get_length())
		await get_tree().create_timer(len * 0.5, false).timeout
		if _gone(v):
			return
		swap_pose(_res(talk[(i + 1) % talk.size()]))
		await get_tree().create_timer(len * 0.5 + 0.2, false).timeout
		if _gone(v):
			return
	swap_pose(_res(v.idle))
	talking = false


func swap_pose(tex: Texture2D) -> void:
	if tex == _body.texture:
		return
	burst(_place.bind(tex))


## 画面花一下，最花的时候执行 at_peak。quiet = true 时不出雪花声（开机时：开机不要声音）。
func burst(at_peak: Callable = Callable(), quiet := false) -> void:
	if not quiet:
		_sfx(&"glitch")
	var tw := create_tween()
	tw.tween_method(_set_burst, 0.0, 1.0, BURST_TIME * 0.5)
	if at_peak.is_valid():
		tw.tween_callback(at_peak)
	tw.tween_method(_set_burst, 1.0, 0.0, BURST_TIME * 0.5)


func toggle_menu() -> void:
	if choosing:
		return
	if talking or visitor.is_empty() or not can_ask:
		_menu.visible = false
		if talking and not visitor.is_empty():
			ask_blocked.emit()
		return
	_menu.visible = not _menu.visible
	if _menu.visible:                          # 每次打开都从第一层开始
		_menu_group = ""
		_fill_menu()
	_sfx(&"click")


## 它实际走进了哪个单元：档案类型对应的单元，假货可能走错。
func unit_of_visitor(v: Dictionary) -> String:
	return str(v.get("unit_override", Game.unit_of(kind_of(str(v.get("meme", ""))))))


func _set_unit(u: String) -> void:
	var changed := u != unit
	unit = u
	if changed:
		unit_changed.emit(u)
	_bg.texture = load("res://Art/feed/feed_corridor_%s.png" % u)
	if _zone != null:
		_zone.set_active(u == Game.FORBIDDEN)


## 今天的天气（Night 开班时调）：下雨时雨丝、地面发暗；大雨更密更暗。
func set_weather(w: String) -> void:
	weather = w
	var heavy := w == Weather.HEAVY
	var wet := w == Weather.RAIN or heavy
	for i in _rain.size():
		_rain[i].visible = wet and (i == 0 or heavy)
		_rain[i].modulate.a = 0.75 if heavy else 0.55
	_wet.color.a = (0.32 if heavy else 0.2) if wet else (0.1 if w == Weather.CLOUDY else 0.0)


func _scroll_rain(delta: float) -> void:
	if _rain.is_empty() or not _rain[0].visible:
		return
	_rain_y -= delta * (520.0 if weather == Weather.HEAVY else 380.0)
	for i in _rain.size():
		var r: Sprite2D = _rain[i]
		r.region_rect.position = Vector2(-_rain_y * 0.18 * (1.0 + i), _rain_y * (1.0 + i * 0.4))


## 停电晚自习：手电筒那一圈（门卫拿着手电照校门口）。
func set_blackout(on: bool) -> void:
	_blackout = on
	_dark.visible = on


## 手电筒：有人的时候照着它的脸晃（手不稳），没人的时候在校门口扫来扫去。
func _move_torch(delta: float) -> void:
	var target := Vector2(_screen.size.x * (0.5 + 0.3 * sin(_t * 0.4)), _screen.size.y * (0.55 + 0.1 * sin(_t * 0.9)))
	if _body.visible and _body.texture != null:
		var pts: Dictionary = visitor.get("points", {}).get(_body.texture.resource_path, {})
		var eyes: Array = pts.get("eyes", [])
		var uv := Vector2(0.5, 0.45)
		if eyes.size() >= 2:
			uv = Vector2((eyes[0][0] + eyes[1][0]) * 0.5, (eyes[0][1] + eyes[1][1]) * 0.5)
		var local := _body.offset + Vector2(_body.texture.get_width() * uv.x, _body.texture.get_height() * uv.y)
		target = _holder.position + _body.position + local * _body.scale + Vector2(14.0 * sin(_t * 0.7), 14.0 + 10.0 * cos(_t * 0.9))
	_torch = _torch.lerp(target, clampf(delta * 2.5, 0.0, 1.0))
	(_dark.material as ShaderMaterial).set_shader_parameter("center", _torch)


## 运动会：号码布别在胸口，跟着身子走（是 _body 的子节点）。位置、大小、倾角、白有多亮按 Data/bibs.json
## （美术/_工具/号码布位置.py 逐张图找的：下巴往下、躲开手和拿着的东西）；没有的图退回按嘴往下的老算法。
static var _bibs = null


func _place_bib(tex: Texture2D, pts: Dictionary, bib: Bib = null, v: Dictionary = {}, body: Sprite2D = null) -> void:
	if bib == null:                                  # 默认是选中的那位
		bib = _bib
		v = visitor
		body = _body
	var num := str(v.get("bib", ""))
	bib.visible = num != "" and v.get("sports", false)
	if not bib.visible:
		return
	if _bibs == null:
		_bibs = JSON.parse_string(FileAccess.get_file_as_string("res://Data/bibs.json")) if FileAccess.file_exists("res://Data/bibs.json") else {}
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	var spot: Array = _bibs.get(tex.resource_path, [])
	if spot.size() >= 5:
		bib.position = body.offset + Vector2(w * float(spot[0]), h * float(spot[1]))
		bib.w = w * float(spot[2])
		bib.rotation_degrees = float(spot[3])
		bib.white = float(spot[4])
	else:
		var frame: Array = pts.get("frame", [])
		var fw := float(frame[2]) if frame.size() == 4 else 1.0   # 加宽画布的下雨版：按正常版那一块的大小算
		var fh := float(frame[3]) if frame.size() == 4 else 1.0
		var m: Array = pts.get("mouth", [])
		var eyes: Array = pts.get("eyes", [])
		var uv := Vector2(0.5, 0.7)
		if m.size() == 4:
			uv = Vector2(m[0], m[1] + 0.17 * fh)
		elif eyes.size() >= 2:
			uv = Vector2((eyes[0][0] + eyes[1][0]) * 0.5, (eyes[0][1] + eyes[1][1]) * 0.5 + 0.24 * fh)
		bib.position = body.offset + Vector2(w * uv.x, h * uv.y)
		bib.w = w * fw * 0.2
		bib.rotation_degrees = 0.0
		bib.white = 0.92
	var dark := float(v.get("fx", {}).get("dark", 0.0))   # 「整个人发黑」的假货：号码布跟着暗
	if body == _mate_body and not v.get("fx", {}).has("dark"):
		dark = MATE_DARK
	bib.modulate = Color(Color.WHITE * (1.0 - dark * 0.75), 1.0)
	bib.text = num
	bib.queue_redraw()


## 号码布：米白的布（下沿暗一点、细细的织纹、顶上一条红边），红字，四角别针，底下一点投影。
## 颜色按这张图里白衣服的亮度（white）压暗，和人一样受走廊的灯、停电、监控滤镜影响（这些都盖在人上面）。
class Bib extends Node2D:
	const NUM_FONT: FontFile = preload("res://Shared/PixelFont.ttf")
	var text := ""
	var w := 100.0
	var white := 0.92

	func _draw() -> void:
		var h := w * 0.62
		var r := Rect2(-w * 0.5, -h * 0.5, w, h)
		var k := clampf(white, 0.4, 1.0)
		var cloth := Color(0.93 * k, 0.92 * k, 0.87 * k)
		draw_rect(Rect2(r.position + Vector2(w * 0.02, w * 0.03), r.size), Color(0, 0, 0, 0.22))   # 投影
		var strips := 8
		for i in strips:                                 # 布：往下一点点变暗
			var t := float(i) / strips
			draw_rect(Rect2(r.position.x, r.position.y + h * t, w, h / strips + 1.0), cloth.darkened(0.12 * t))
		var weave := Color(0, 0, 0, 0.05)
		var y := r.position.y + w * 0.05
		while y < r.end.y:                               # 织纹
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), weave, maxf(1.0, w * 0.006))
			y += w * 0.05
		draw_rect(Rect2(r.position, Vector2(w, h * 0.13)), Color(0.72, 0.16, 0.16) * Color(k, k, k))   # 顶上一条红边
		draw_rect(r, cloth.darkened(0.3), false, maxf(1.0, w * 0.012))
		var fs := int(w * 0.36)
		draw_string(NUM_FONT, Vector2(r.position.x, h * 0.22 + fs * 0.18), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0.62, 0.1, 0.1) * Color(k, k, k))
		var pin := Color(0.78, 0.8, 0.84) * Color(k, k, k)
		var inset := w * 0.07
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:   # 四角别针
			var p := Vector2(c.x * (w * 0.5 - inset), c.y * (h * 0.5 - inset))
			var d := Vector2(-c.x, 0.35) * w * 0.07
			draw_line(p, p + d, pin, maxf(1.0, w * 0.014))
			draw_circle(p + d, maxf(1.0, w * 0.012), pin)


## 两人同框：mate 是旁边那位（空 = 一个人），my_side 是选中这位站哪边（-1 左、1 右）。
## 先调这个再 set_visitor：选中那位按 _pair_side 摆，旁边那位在 set_visitor 换完人时一起摆好（_place_mate）。
func set_pair(mate: Dictionary, my_side: int) -> void:
	_mate = mate
	_pair_side = my_side if not mate.is_empty() else 0
	if mate.is_empty():
		_mate_holder.visible = false
		_mate_body.texture = null


## 旁边那位：和 _place 里校园版同学一样的摆法（按高度放、下雨版按 frame），站另一边，静止、暗一点。
func _place_mate() -> void:
	_mate_holder.visible = not _mate.is_empty()
	if _mate.is_empty():
		return
	var tex: Texture2D = _res(str(_mate.idle))
	_mate_body.texture = tex
	_mate_body.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
	for k: String in FX_DEFAULTS:
		_mate_fx.set_shader_parameter(k, FX_DEFAULTS[k])
	var fx: Dictionary = _mate.get("fx", {})
	for k: String in fx:
		if k == "mirror" or k.ends_with("_rel"):
			continue
		var val = fx[k]
		if val is Array:
			match val.size():
				2: val = Vector2(val[0], val[1])
				3: val = Vector3(val[0], val[1], val[2])
				4: val = Color(val[0], val[1], val[2], val[3])
		_mate_fx.set_shader_parameter(k, val)
	_mate_body.flip_h = bool(fx.get("mirror", false))
	_face_params(_mate_fx, _mate, tex)
	var size := _screen.size
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	var mid := size.x * (0.5 - _pair_side * PAIR_DX)
	var pts: Dictionary = _mate.get("points", {}).get(tex.resource_path, {})
	var frame: Array = pts.get("frame", [])
	if frame.size() == 4:
		var fh := h * float(frame[3])
		_mate_base = size.y * BUST_H / fh * PAIR_SCALE
		var cx := w * float(frame[0]) + w * float(frame[2]) * 0.5
		var by := h * float(frame[1]) + fh
		_mate_holder.position = Vector2(mid + (w * 0.5 - cx) * _mate_base, size.y + (h - by) * _mate_base)
	else:
		_mate_base = size.y * BUST_H / h * PAIR_SCALE
		_mate_holder.position = Vector2(mid, size.y)
	_mate_base *= float(_mate.get("act", {}).get("scale_mul", 1.0))
	_mate_body.scale = Vector2(_mate_base, _mate_base)
	if not fx.has("dark"):                            # 没选中的暗一点（着色器不看 modulate，用它自己的 dark）
		_mate_fx.set_shader_parameter("dark", MATE_DARK)
	_place_bib(tex, pts, _mate_bib, _mate, _mate_body)


## 伞跟着头顶：身子的图顶边就是头顶（梗图、同学立绘都是贴着头顶裁的），伞面下沿压住头顶一点点。
func _place_umbrella() -> void:
	var on: bool = bool(visitor.get("umbrella", false)) and not visitor.get("umbrella_art", false) and _body.visible   # 立绘里已经画了伞的不叠
	_umbrella.visible = on
	if not on:
		return
	var h := float(_body.texture.get_height()) * _body.scale.y
	var w := float(_body.texture.get_width()) * absf(_body.scale.x)
	var s := clampf(w * 1.25, 70.0, 170.0) / UMBRELLA_TEX.get_width()
	_umbrella.scale = Vector2(s, s)
	_umbrella.position = _body.position + Vector2(0.0, -h + h * 0.06)
	var top := UMBRELLA_TOP - _holder.position.y                # 贴脸的特写：头顶在画面外，伞面下沿至少露在画面最上面
	_umbrella.position.y = maxf(_umbrella.position.y, top)


func kind_of(meme_id: String) -> String:
	for m: Dictionary in _memes:
		if m.id == meme_id:
			return str(m.get("kind", "？"))
	return "？"


## 商店的外貌检测仪：识别完过一会儿再报一次这位对不对（visitor.looks_odd：样子或读数有怪异）。
## 读数卡住的（一直「识别中」、一直「识别到人脸」）也报。id 是这一轮识别的编号，换人了就不报。
func _lookscan(id: int) -> void:
	if not Game.has_buff("lookscan"):
		return
	await get_tree().create_timer(1.6, false).timeout
	if id == _scan_id:
		_page.set_readout("外貌:异常！" if visitor.get("looks_odd", false) else "外貌:正常")


## 人脸识别读数：识别中 → 未识别到人脸 → 闪 → 识别类型。换来访者时上一轮作废。
## 嘉豪、嘉欣口罩不摘：中间那一步是「只识别到口罩」（作者宣传视频口播稿，2026-10-24），后面照样出「人类」。
const NO_FACE_MASK := "只识别到口罩"
func run_scan() -> void:
	_scan_id += 1
	var id := _scan_id
	_sfx(&"scan")
	_page.set_readout("识别中……")
	await get_tree().create_timer(0.6, false).timeout     # 识别读数和人进场同时跑，一共约 1.9 秒（原来 2.9）
	if id != _scan_id:
		return
	var rd: Dictionary = visitor.get("read", {})
	if rd.get("stuck", false):                      # 「读数一直卡在识别中」
		_page.set_readout("识别中……")
		scanned.emit("？")
		_lookscan(id)
		return
	if rd.get("face_stay", false):                  # 一直「识别到人脸」
		_page.set_readout("识别到人脸")
		_sfx(&"beep")
		scanned.emit("？")
		_lookscan(id)
		return
	if rd.get("flash", false):                      # 闪过一下「识别到人脸」
		_page.set_readout("识别到人脸")
		_sfx(&"beep")
		await get_tree().create_timer(0.18, false).timeout
	if not rd.get("skip", false):
		_page.set_readout(NO_FACE_MASK if str(visitor.get("people", "")) in ["嘉豪", "嘉欣"] else "未识别到人脸")
		_sfx(&"scan")
		await get_tree().create_timer(0.9, false).timeout
	if id != _scan_id:
		return
	var readout: CanvasItem = _page.get_node("CCTV/Readout")
	var glow: CanvasItem = _page.get_node("CCTV/DisplayOn")
	for i in 6:
		readout.visible = i % 2 == 1
		glow.visible = i % 2 == 1
		if i % 2 == 1:
			_sfx(&"scan")
		await get_tree().create_timer(0.06 + randf() * 0.05, false).timeout
	readout.visible = true
	glow.visible = true
	if id == _scan_id:
		var kind := str(visitor.get("kind_override", kind_of(str(visitor.get("meme", "")))))
		if rd.get("garble", false):
			kind = ["＃％", "？？", "人兽", "画画"][randi() % 4]
		if rd.get("none", false):
			kind = "无"
		if rd.get("meme", false):
			kind = "梗"
		_page.set_readout("识别类型:" + kind)     # 半角冒号：读数窗只有 103 像素，全角的话「画中人」「画中兽」会冲出去
		_sfx(&"beep")
		scanned.emit(kind)
		await _lookscan(id)
		var loop: bool = rd.get("loop", false)     # 识别了一遍又从头识别：出了类型过一会儿又从「识别中」重来，一直这样
		var shown := 0.0
		if rd.get("double", false):                 # 两个类型来回跳（同时「从头识别」的话，跳一阵再重来）
			var other := ["人类", "画中人", "动物", "画中兽", "实体"].filter(func(k: String) -> bool: return k != kind)
			var alt: String = other[randi() % other.size()]
			while id == _scan_id and not (loop and shown >= LOOP_HOLD):
				await get_tree().create_timer(0.7, false).timeout
				shown += 0.7
				if id != _scan_id:
					return
				_sfx(&"scan")
				_page.set_readout("识别类型:" + (alt if _page.get_node("CCTV/Readout").text.ends_with(kind) else kind))
		if loop:
			if shown < LOOP_HOLD:
				await get_tree().create_timer(LOOP_HOLD - shown, false).timeout
			if id == _scan_id:
				run_scan()


# ---------------------------------------------------------------------------
# 摆放
# ---------------------------------------------------------------------------

## 这张图上五官在哪（着色器的眼睛、嘴、多出来的眼睛嘴）：选中的那位、旁边那位各用自己的材质。
func _face_params(mat: ShaderMaterial, v: Dictionary, tex: Texture2D) -> void:
	mat.set_shader_parameter("aspect", float(tex.get_height()) / tex.get_width())
	var pts: Dictionary = v.get("points", {}).get(tex.resource_path, {})
	var eyes: Array = pts.get("eyes", [])
	mat.set_shader_parameter("eye1", Vector3(eyes[0][0], eyes[0][1], eyes[0][2]) if eyes.size() > 0 else Vector3(-1, -1, -1))
	mat.set_shader_parameter("eye2", Vector3(eyes[1][0], eyes[1][1], eyes[1][2]) if eyes.size() > 1 else Vector3(-1, -1, -1))
	var m: Array = pts.get("mouth", [])
	mat.set_shader_parameter("mouth", Vector4(m[0], m[1], m[2], m[3]) if m.size() == 4 else Vector4(-1, -1, -1, -1))
	var vfx: Dictionary = v.get("fx", {})
	var asp := float(tex.get_height()) / tex.get_width()
	if vfx.has("eye_extra_rel"):
		var ex := Anomaly.eye_extra_at(pts, asp, str(vfx.eye_extra_rel))
		mat.set_shader_parameter("eye_extra", Vector3(ex[0], ex[1], ex[2]))
	if vfx.has("mouth_extra_rel"):
		var mx := Anomaly.mouth_extra_at(pts, asp, str(vfx.mouth_extra_rel))
		mat.set_shader_parameter("mouth_extra", Vector2(mx[0], mx[1]))


func _place(tex: Texture2D) -> void:
	_body.texture = tex
	_face_params(_fx, visitor, tex)
	_body.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
	_body.region_enabled = false                   # 「陷进地里」每帧再切
	var e := _edge_cut(tex)
	if visitor.get("stand", false):
		e = {"bottom": false, "top": false, "left": false, "right": false}
	var size := _screen.size
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	if visitor.has("people") and not visitor.get("squat_pose", false):   # 校园版：Codex 画的人都是同一种半身像，一律按高度放、站在正中
		e = {"bottom": true, "top": false, "left": false, "right": false}   # （肩膀碰到画布两边的按宽度放，头会出画面）
	var frame: Array = visitor.get("points", {}).get(tex.resource_path, {}).get("frame", [])
	var ps := PAIR_SCALE if _pair_side != 0 else 1.0                  # 两人同框：缩小一点、站到一边
	var mid := size.x * (0.5 + _pair_side * PAIR_DX)
	if frame.size() == 4 and visitor.has("people"):  # 校园版：加宽画布的下雨版（伞比正常版宽）：人按正常版的大小、位置放，伞伸到外面
		var fw := w * float(frame[2])                # 正常版画布在这张图里有多宽、多高（像素）
		var fh := h * float(frame[3])
		_base = size.y * BUST_H / fh * ps
		var cx := (w * float(frame[0]) + fw * 0.5)   # 正常版画布中线在这张图里的 x
		var by := (h * float(frame[1]) + fh)         # 正常版画布底边在这张图里的 y
		_holder.position = Vector2(mid + (w * 0.5 - cx) * _base, size.y + (h - by) * _base)
		_shadow.visible = false
	elif e.bottom:
		_base = (size.x / w if e.left and e.right else size.y * BUST_H / h) * ps
		var half := w * _base * 0.5
		var x := mid
		if e.left and not e.right:
			x = half
		elif e.right and not e.left:
			x = size.x - half
		_holder.position = Vector2(x, size.y)
		_shadow.visible = false
	else:
		_base = VISITOR_H / h
		_holder.position = Vector2(size.x * 0.5, FLOOR_Y)
		_shadow.visible = not _act.get("no_shadow", false) and not visitor.get("no_body", false)
	_base *= float(_act.get("scale_mul", 1.0))
	_holder.position.x += float(_act.get("offset_x", 0.0))
	if _act.has("edge"):                             # 站在画面最边上，半个身子在外面
		_holder.position.x = size.x * 0.5 + float(_act.edge) * size.x * 0.5
	if _act.get("ceiling", false):                   # 倒挂：脚贴着天花板
		_holder.position.y = 22.0
		_shadow.visible = false
	if _act.get("twin", false):
		_twin.texture = tex
		_twin.offset = _body.offset
		_twin.flip_h = _body.flip_h
		_twin.visible = true
		_twin.position.x = (w * _base * 0.55 + 6.0) * (-1.0 if _holder.position.x > size.x * 0.5 else 1.0)
	else:
		_twin.visible = false
	# 影子按身宽来：平时比脚宽一圈；歪到一边、第二个影子都挪到身子外面，不然被身子挡住看不见
	_body_w = w * _base
	_shadow_scale = Vector2(maxf(_body_w * 1.1, 60.0) / SHADOW_TEX.x, 1.5)
	var dx := float(_act.get("shadow_dx", 0.0))
	_shadow.position.x = signf(dx) * maxf(absf(dx), _body_w * 0.8)
	_shadow2.visible = _shadow.visible and _act.get("two_shadows", false)
	_shadow2.position = Vector2(-_body_w * 0.8, 2.0)
	_shadow2.scale = _shadow_scale
	_body.scale = Vector2(_base, _base)
	_place_bib(tex, visitor.get("points", {}).get(tex.resource_path, {}))


## 结果按图的路径记（不按贴图本身记）：拿贴图当键会把每张出现过的梗图一直抓在内存里放不掉，
## 无尽夜班玩久了 100 多张高清图全留着（实测约 280MB 显存），手机会被杀掉。按路径记，贴图用完就能释放。
func _edge_cut(tex: Texture2D) -> Dictionary:
	var key: String = tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if _edges.has(key):
		return _edges[key]
	if CctvFeed.pre_edges().has(key):             # 美术/_工具/预算图.gd 预先算好的：网页上不用把图从显卡读回来
		_edges[key] = CctvFeed.pre_edges()[key]
		return _edges[key]
	var img := tex.get_image()
	img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	# 抠图的边是软的，每条边看最靠边的 4 排，取最满的那一排
	var cut := func(side: String) -> bool:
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
		return best > EDGE_CUT
	var r := {"bottom": cut.call("bottom"), "top": cut.call("top"), "left": cut.call("left"), "right": cut.call("right")}
	_edges[key] = r
	return r


# ---------------------------------------------------------------------------
# 怪异：画面参数、动作、声音效果
# ---------------------------------------------------------------------------

func _apply_fx(fx: Dictionary) -> void:
	for k: String in FX_DEFAULTS:
		_fx.set_shader_parameter(k, FX_DEFAULTS[k])
	for k: String in fx:
		if k == "mirror" or k.ends_with("_rel"):     # _rel：多出来的眼睛、嘴放哪个部位，_place 里按当前图算
			continue
		var val = fx[k]
		if val is Array:
			match val.size():
				2: val = Vector2(val[0], val[1])
				3: val = Vector3(val[0], val[1], val[2])
				4: val = Color(val[0], val[1], val[2], val[3])
		_fx.set_shader_parameter(k, val)
	_body.flip_h = bool(fx.get("mirror", false))


## 每帧：呼吸、飘、抖、摇、歪、闪、瞬移、一胀一缩、往前凑、说话转身。
func _animate_act(delta: float) -> void:
	var breath := float(_act.get("breath", 1.0))
	var k := 1.0 + sin(_t * 2.2 * breath) * (0.008 if breath > 0.0 else 0.0) * minf(breath, 2.5)
	var s := _base
	if _act.has("scale_pulse"):
		s *= 1.0 + sin(_t * 3.0) * float(_act.scale_pulse)
	if _act.get("creep", false):
		_creep = minf(_creep + delta * 0.012, 0.35)
		s *= 1.0 + _creep
	_body.scale = Vector2(s, s * k)
	var mirrored := bool(visitor.get("fx", {}).get("mirror", false)) or bool(_act.get("mirror", false))
	_body.flip_h = mirrored != _turned
	var pos := Vector2.ZERO
	pos.y -= float(_act.get("hover", 0.0)) + sin(_t * 1.3) * (2.0 if _act.has("hover") else 0.0)
	if _act.has("shake"):
		pos += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * float(_act.shake)
	if _act.has("bob"):
		pos.y -= absf(sin(_t * 4.0)) * float(_act.bob)
	if _act.has("wander"):
		pos.x += sin(_t * 0.5) * float(_act.wander)
	if _act.get("backs", false):
		_creep = maxf(_creep - delta * 0.01, -0.4)
		s = _base * (1.0 + _creep)
		_body.scale = Vector2(s, s * k)
	if _act.has("sx") or _act.has("sy"):              # 身子被拉长 / 压扁：整张图按比例拉，脚还踩在原地
		_body.scale *= Vector2(float(_act.get("sx", 1.0)), float(_act.get("sy", 1.0)))
	if _act.get("jitter_size", false) and randf() < 0.04:
		_body.scale *= randf_range(0.8, 1.25)
	if _act.get("slide", false):
		pos.x += sin(_t * 0.35) * 40.0
		_body.scale = Vector2(s, s)                  # 滑的时候连呼吸都没有
	_body.position = pos
	var sink := float(_act.get("sink", 0.0))
	if sink > 0.0:                                   # 陷进地里：地面以下那截切掉，不是整个往下挪
		var th := float(_body.texture.get_height())
		var keep := th - minf(sink / maxf(_body.scale.y, 0.001), th * 0.6)
		_body.region_enabled = true
		_body.region_rect = Rect2(0, 0, _body.texture.get_width(), keep)
		_body.offset.y = -keep
	if _twin.visible:
		_twin.scale = _body.scale
	var rot := float(_act.get("tilt", 0.0)) + sin(_t * 1.6) * float(_act.get("sway", 0.0))
	var turn := 0.0                                  # 绕身体中心转的部分（倒立、转圈）
	if _act.get("upside", false) or _act.get("ceiling", false):
		turn += PI
	if _act.has("spin"):
		turn += _t * float(_act.spin)
	if turn != 0.0 and not _act.get("ceiling", false):
		var center := Vector2(0.0, -_body.texture.get_height() * _body.scale.y * 0.5)
		_body.position += center - center.rotated(turn)
	_body.rotation = rot + turn
	# 监控环境：走廊的灯。照着整个走廊连同来访者（来访者占满画面时也看得出来），不动画面上的字
	var bgc := Color.WHITE
	if _act.has("lights_dim"):
		bgc = Color(1, 1, 1) * float(_act.lights_dim)
	if _act.get("red_light", false):
		bgc = Color(1.0, 0.45, 0.42)
	if _act.get("lights_flicker", false) or _lights_broken():
		bgc = bgc * _flicker()
	bgc.a = 1.0
	_light.color = bgc
	if _act.get("static_burst", false) and randf() < delta * 0.5:
		burst()
	if _act.get("talk_vanish", false):
		_body.visible = not talking
	if _act.get("shadow_wander", false):
		_shadow.position.x = sin(_t * 0.9) * maxf(26.0, _body_w * 0.8)
	_shadow.scale = _shadow_scale * (Vector2(2.25, 2.2) if _act.get("shadow_big", false) else Vector2.ONE)
	if _act.has("flicker"):
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			_body.visible = randf() > float(_act.flicker) * 4.0
			_flicker_t = randf_range(0.05, 0.25)
	if _act.get("teleport", false):
		_teleport_t -= delta
		if _teleport_t <= 0.0:
			_teleport_t = randf_range(1.5, 3.0)
			burst(func() -> void: _holder.position.x = _screen.size.x * 0.5 + randf_range(-60.0, 60.0))


func _ensure_fx_bus() -> void:
	if AudioServer.get_bus_index(FX_BUS) >= 0:
		return
	AudioServer.add_bus()
	var b := AudioServer.bus_count - 1
	AudioServer.set_bus_name(b, FX_BUS)
	AudioServer.set_bus_send(b, &"Sound" if AudioServer.get_bus_index(&"Sound") >= 0 else &"Master")
	var echo := AudioEffectDelay.new()
	echo.tap1_delay_ms = 260.0
	echo.tap1_level_db = -5.0
	echo.tap2_delay_ms = 520.0
	echo.tap2_level_db = -10.0
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.95
	reverb.wet = 0.7
	var distort := AudioEffectDistortion.new()
	distort.mode = AudioEffectDistortion.MODE_OVERDRIVE
	distort.drive = 0.8
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 550.0
	var band := AudioEffectBandPassFilter.new()
	band.cutoff_hz = 1500.0
	band.resonance = 0.8
	for e in [echo, reverb, distort, low, band]:
		AudioServer.add_bus_effect(b, e)
	_set_audio_fx("")


func _set_audio_fx(which: String) -> void:
	var b := AudioServer.get_bus_index(FX_BUS)
	for i in BUS_EFFECTS.size():
		AudioServer.set_bus_effect_enabled(b, i, BUS_EFFECTS[i] == which)


func _set_burst(v: float) -> void:
	_tv.set_shader_parameter("burst", v)
	if _cheap != null:
		_cheap.burst(v)


# ---------------------------------------------------------------------------
# 搭画面
# ---------------------------------------------------------------------------

func _build_feed() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_feed = Control.new()
	_feed.name = "Feed"
	_feed.position = _screen.position
	_feed.size = _screen.size
	_feed.clip_contents = true
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.material = unshaded
	var cctv := _page.get_node("CCTV")
	cctv.add_child(_feed)
	cctv.move_child(_feed, cctv.get_node("Frame").get_index())

	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_feed.add_child(_bg)
	_bg.size = _screen.size
	_wet = ColorRect.new()
	_wet.size = _screen.size
	_wet.color = Color(0.08, 0.1, 0.14, 0.0)
	_wet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.add_child(_wet)
	_zone = ForbiddenZone.new()
	_feed.add_child(_zone)

	_holder = Node2D.new()
	_feed.add_child(_holder)
	_light = ColorRect.new()
	_light.size = _screen.size
	_light.color = Color.WHITE
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow = Sprite2D.new()
	var img := Image.create(SHADOW_TEX.x, SHADOW_TEX.y, false, Image.FORMAT_RGBA8)
	for y in SHADOW_TEX.y:
		for x in SHADOW_TEX.x:
			var d := Vector2((x - 31.5) / 32.0, (y - 7.5) / 8.0).length()
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, clampf((1.0 - d) * 2.5, 0.0, 1.0) * 0.85))   # 边缘收紧、够黑：监控滤镜会把暗部洗白
	_shadow.texture = ImageTexture.create_from_image(img)
	_shadow.scale = Vector2(1.6, 1.0)
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_holder.add_child(_shadow)
	_shadow2 = Sprite2D.new()
	_shadow2.texture = _shadow.texture
	_shadow2.scale = Vector2(1.6, 1.0)
	_shadow2.position = Vector2(-34, 3)
	_shadow2.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow2.visible = false
	_holder.add_child(_shadow2)
	_twin = Sprite2D.new()
	_twin.centered = false
	_twin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_twin.visible = false
	_holder.add_child(_twin)
	_body = Sprite2D.new()
	_body.centered = false
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fx = ShaderMaterial.new()
	_fx.shader = FX
	_body.material = _fx
	_holder.add_child(_body)
	_umbrella = Sprite2D.new()                       # 打伞的人头上那把伞：每帧跟着身子的头顶走（_place_umbrella）
	_umbrella.texture = UMBRELLA_TEX
	_umbrella.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_umbrella.offset = Vector2(-UMBRELLA_TEX.get_width() * 0.5, -150.0)   # 原点在伞面下沿正中
	_umbrella.centered = false
	_umbrella.visible = false
	_holder.add_child(_umbrella)
	_bib = Bib.new()
	_bib.visible = false
	_body.add_child(_bib)
	_mate_holder = Node2D.new()                      # 两人同框：旁边那位（在选中那位后面）
	_mate_holder.visible = false
	_feed.add_child(_mate_holder)
	_feed.move_child(_mate_holder, _holder.get_index())
	_mate_body = Sprite2D.new()
	_mate_body.centered = false
	_mate_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mate_fx = ShaderMaterial.new()
	_mate_fx.shader = FX
	_mate_body.material = _mate_fx
	_mate_holder.add_child(_mate_body)
	_mate_bib = Bib.new()
	_mate_bib.visible = false
	_mate_body.add_child(_mate_bib)
	_zone.setup(_body, _holder)
	_set_unit(unit)
	for i in 2:                                      # 雨丝：盖在来访者前面
		var r := Sprite2D.new()
		r.texture = RAIN_TEX
		r.centered = false
		r.region_enabled = true
		r.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		r.region_rect = Rect2(Vector2.ZERO, _screen.size)
		r.scale = Vector2.ONE * (1.0 if i == 0 else 1.6)
		r.visible = false
		_feed.add_child(r)
		_rain.append(r)
	_feed.add_child(_light)         # 在来访者上面、画面上的字下面
	_dark = ColorRect.new()         # 停电晚自习的黑：盖在灯上面、字下面
	_dark.size = _screen.size
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var torch := ShaderMaterial.new()
	torch.shader = Shader.new()
	torch.shader.code = TORCH_SHADER
	torch.set_shader_parameter("size", _screen.size)
	torch.set_shader_parameter("center", _torch)
	_dark.material = torch
	_dark.visible = false
	_feed.add_child(_dark)

	_cam = _label(Color8(230, 236, 220))
	_outline(_cam)                  # 叠在亮色走廊（D 区卡通）上也看得清
	_cam.position = Vector2(5, 2)
	_feed.add_child(_cam)
	_buffs = _label(Color8(150, 236, 170))     # 今晚生效的商店道具：「已激活：外貌检测仪→读数、测谎→字幕……」
	_outline(_buffs)
	_buffs.position = Vector2(5, 18)
	_buffs.add_theme_constant_override("line_spacing", -3)
	_feed.add_child(_buffs)
	Game.buffs_changed.connect(_refresh_buffs)
	_refresh_buffs()
	_rec = _label(Color8(240, 90, 90))
	_rec.text = "● REC"
	_outline(_rec)
	_rec.position = Vector2(_screen.size.x - 46, 2)
	_feed.add_child(_rec)
	_caption = _label(Color8(240, 240, 220))
	# 字幕：比画面宽就换行。框子底边贴着画面下沿，字靠底对齐，多出来的行往上长
	_caption.position = Vector2(6, _screen.size.y - 2 - CAPTION_H)
	_caption.size = Vector2(_screen.size.x - 12, CAPTION_H)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART     # 按词断：句号、问号不会单独落到下一行开头
	_caption.add_theme_constant_override("line_spacing", -2)
	_caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_caption.add_theme_constant_override("shadow_offset_x", 1)
	_caption.add_theme_constant_override("shadow_offset_y", 1)
	_feed.add_child(_caption)

	_card = ColorRect.new()
	(_card as ColorRect).color = Color8(8, 8, 12)
	_card.size = _screen.size
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	_feed.add_child(_card)
	_card_title = _label(Color.WHITE)
	_card_title.add_theme_font_size_override("font_size", 28)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_title.position = Vector2(0, _screen.size.y * 0.5 - 26)
	_card_title.size = Vector2(_screen.size.x, 30)
	_card_title.use_parent_material = true
	_card.add_child(_card_title)
	_card_sub = _label(Color.WHITE)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_sub.position = Vector2(0, _screen.size.y * 0.5 + 6)
	_card_sub.size = Vector2(_screen.size.x, 16)
	_card_sub.use_parent_material = true
	_card.add_child(_card_sub)

	_build_boot()

	var tv := ColorRect.new()
	tv.size = _screen.size
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv = ShaderMaterial.new()
	_tv.shader = SHADER
	tv.material = _tv
	_feed.add_child(tv)
	for c in _feed.get_children():
		if c != tv and c is CanvasItem:
			(c as CanvasItem).use_parent_material = true
	_shadow.use_parent_material = true
	_shadow2.use_parent_material = true
	_twin.use_parent_material = true
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	mul.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_light.use_parent_material = false
	_light.material = mul
	_dark.use_parent_material = false               # 停电的手电筒用自己的着色器（上面那一圈 use_parent_material 会把它盖掉，画成一整块白）
	_cheap = CheapTV.cover(tv)                      # 极简画质换成不读屏幕的便宜滤镜（Shared/cheap_tv.gd），花屏也转给它

	_alarm = ColorRect.new()                        # 封存时监控屏整块闪红（只是这块屏，不是整个画面）；放在滤镜上面，免得被褪色洗掉
	_alarm.color = Color(0.9, 0.04, 0.04, 0.0)
	_alarm.size = _screen.size
	_alarm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alarm.visible = false
	_alarm.use_parent_material = true
	_feed.add_child(_alarm)


# 开机黑板屏（校园版）：整块黑板绿底、粉笔白字，上面一条型号，中间「正在开机」和一格一格的进度条，下面一行自检的字。
# 盖在走廊和来访者上面、老电视滤镜下面（扫描线、色散照样有）。
func _build_boot() -> void:
	var w := _screen.size.x
	var h := _screen.size.y
	var bg := ColorRect.new()
	bg.color = Color8(40, 76, 58)          # 黑板绿
	bg.size = _screen.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	_feed.add_child(bg)
	_boot = bg
	var light := Color8(232, 236, 222)     # 粉笔白
	var dim := Color8(156, 184, 160)
	var add := func(c: CanvasItem) -> void:
		c.use_parent_material = true
		_boot.add_child(c)
	var model := _label(light)
	model.text = "MUCHENG-1  DVR"
	model.position = Vector2(8, 4)
	add.call(model)
	var ver := _label(dim)
	ver.text = "CAM-01"                   # 别写「V2.6」这种假版本号：网页加载界面就是这一屏的截图，玩家会当成版本号（Toy 手册第一节）
	ver.position = Vector2(8, 4)
	ver.size.x = w - 16
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add.call(ver)
	var rule := ColorRect.new()
	rule.color = dim
	rule.position = Vector2(6, 22)
	rule.size = Vector2(w - 12, 1)
	add.call(rule)
	for spec: Array in [["木城一中  校门监控", 58, dim], ["正在开机", 84, Color.WHITE]]:
		var l := _label(spec[2])
		l.text = spec[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, spec[1])
		l.size = Vector2(w, 16)
		add.call(l)
		_boot_head = l
	_boot_bar = Control.new()
	_boot_bar.position = Vector2(24, 110)
	_boot_bar.size = Vector2(w - 48, 14)
	_boot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_bar.draw.connect(func() -> void:
		var s := _boot_bar.size
		_boot_bar.draw_rect(Rect2(Vector2.ZERO, s), light, false, 1.0)
		var n := int((s.x - 4.0) / 6.0)                     # 一格 4 像素宽，空 2 像素
		for i in int(n * _boot_p):
			_boot_bar.draw_rect(Rect2(3 + i * 6, 3, 4, s.y - 6), Color.WHITE))
	add.call(_boot_bar)
	_boot_pct = _label(light)
	_boot_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boot_pct.position = Vector2(0, 128)
	_boot_pct.size = Vector2(w, 16)
	add.call(_boot_pct)
	_boot_status = _label(dim)
	_boot_status.position = Vector2(8, h - 40)
	add.call(_boot_status)
	var foot := _label(Color(dim, 0.7))
	foot.text = "请勿关闭电源"
	foot.position = Vector2(8, h - 22)
	add.call(foot)


# 点画面 / 按住说话键弹问题列表。都放在第一页里（第二页时跟着藏起来），压暗对它们无效。
func _build_input(g: Dictionary) -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var screen_hit := Control.new()
	screen_hit.position = _screen.position
	screen_hit.size = _screen.size
	screen_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	screen_hit.gui_input.connect(_click_toggle)
	_page.add_child(screen_hit)
	var ptt: Array = g.cctv.ptt
	var ptt_hit := Control.new()
	ptt_hit.position = Vector2(ptt[0], ptt[1])
	ptt_hit.size = Vector2(ptt[2] - ptt[0] + 1, ptt[3] - ptt[1] + 1)
	ptt_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ptt_hit.gui_input.connect(_click_toggle)
	_page.add_child(ptt_hit)

	_menu = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(CampusBg.PANEL, 0.9)
	style.border_color = Color(0.9, 0.88, 0.85, 0.4)
	style.set_border_width_all(1)
	style.set_content_margin_all(6)
	style.anti_aliasing = false
	_menu.add_theme_stylebox_override("panel", style)
	_menu.position = _screen.position + Vector2(MENU_INSET, 92)
	_menu.material = unshaded
	_menu.visibility_changed.connect(func() -> void:
		if _menu.visible:
			_menu_shown_at = Time.get_ticks_msec()
		_place_caption())
	_page.add_child(_menu)
	_menu_list = VBoxContainer.new()
	_menu_list.add_theme_constant_override("separation", 3)
	_menu_list.use_parent_material = true
	_menu.add_child(_menu_list)


func _click_toggle(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not _mate.is_empty() and not _menu.visible and not choosing and (e.position.x < _screen.size.x * 0.5) == (_pair_side > 0):
			mate_clicked.emit()                    # 点在旁边那位身上：换问它
			return
		toggle_menu()


## 这位来访者的问题分组：{问身份: [...], 问外貌: [...]}。没有外貌问题的（测试来访者）只有一组。
func _ask_groups() -> Dictionary:
	var look: Array = visitor.get("look_qs", [])
	var school: Array = visitor.get("school_qs", [])
	var ident: Array = visitor.get("answers", {}).keys().filter(func(q: String) -> bool: return not q in look and not q in school)
	var g := {GROUP_ID: ident}
	if not school.is_empty():
		g[GROUP_SCHOOL] = school
	if not look.is_empty():
		g[GROUP_LOOK] = look
	return g


## 填问题列表；给了 choices 就填这几个回答（prompt 用），点了发 chosen 而不是去问话。
## 问话时分两层：第一层「问身份 →」「问外貌 →」，点了进第二层；第二层是问题，最后一行「← 返回」。
func _fill_menu(choices: Array = []) -> void:
	for c in _menu_list.get_children():
		_menu_list.remove_child(c)
		c.queue_free()
	var groups := _ask_groups()
	var items: Array = choices
	if choices.is_empty():
		if groups.size() == 1:
			items = groups[GROUP_ID]
		elif _menu_group == "":
			items = groups.keys().map(func(k: String) -> String: return k + " →")
			if not _mate.is_empty():
				items.append(MATE_ITEM)
		else:
			items = groups.get(_menu_group, []) + [MENU_BACK]
	for q: String in items:
		var b := Button.new()
		b.text = q
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 15)
		b.use_parent_material = true
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.75, 0.73, 0.7))
		for st in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
			b.add_theme_color_override(st, Color.WHITE)
		for st in [&"focus", &"normal", &"hover", &"pressed", &"hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		if choices.is_empty() and q == MATE_ITEM:
			b.add_theme_color_override("font_color", Color8(150, 236, 170))
			b.pressed.connect(func() -> void:
				if _menu_just_shown():
					return
				_sfx(&"click")
				_menu.visible = false
				mate_clicked.emit())
		elif choices.is_empty() and q.ends_with(" →"):
			b.pressed.connect(func() -> void:
				if _menu_just_shown():
					return
				_sfx(&"click")
				_menu_group = q.trim_suffix(" →")
				_fill_menu())
		elif choices.is_empty() and q == MENU_BACK:
			b.add_theme_color_override("font_color", Color(0.55, 0.53, 0.5))
			b.pressed.connect(func() -> void:
				_sfx(&"click")
				_menu_group = ""
				_fill_menu())
		elif choices.is_empty():
			b.pressed.connect(func() -> void:
				if not _menu_just_shown():
					ask(q))
		else:
			b.pressed.connect(func() -> void:
				if _menu_just_shown():
					return
				_sfx(&"click")
				chosen.emit(q))
		_menu_list.add_child(b)
	_place_menu.call_deferred()


## 问话列表贴在监控画面左下角，宽度跟着最长的一行走；列表长了就往上长（外貌问题 5 个 + 返回 = 6 行）。
func _place_menu() -> void:
	_menu.reset_size()
	_menu.position = _screen.position + Vector2(MENU_INSET, _screen.size.y - MENU_INSET - _menu.size.y)
	if _pair_side < 0:                           # 两人同框、问的是左边那位：列表开在右下，别把正在问的人挡住（手机屏小，1.0 测试玩家说看不见）
		_menu.position.x = _screen.position.x + _screen.size.x - MENU_INSET - _menu.size.x
	_place_caption()


## 字幕平时贴着画面下沿；列表开着的时候（它问你话、等你选）挪到列表上面，不被列表挡住。
func _place_caption() -> void:
	var bottom := _screen.size.y - 2.0
	if _menu.visible:
		bottom = _menu.position.y - _screen.position.y - 2.0
	_caption.position.y = bottom - CAPTION_H


## 问话列表现在在画面上的位置（教学关的聚光遮罩用）；没打开 → 空。
func menu_rect() -> Rect2:
	return Rect2(_menu.position, _menu.size) if _menu.visible else Rect2()


func _menu_just_shown() -> bool:
	return Time.get_ticks_msec() - _menu_shown_at < 250


## 监控画面上的字（左上角时间、REC）加一圈深色描边，像真的监控叠字。
## 左上角「已激活」那行：外貌检测仪、测谎服务写上结果在哪看；假证件、赦免令写剩几张。
## 从没有变成有（开班时）闪几下，提醒今晚有东西开着。
var _buffs: Label


func _refresh_buffs() -> void:
	var parts := []
	if Game.has_buff("lookscan"):
		parts.append("读卡器升级→读数")
	if Game.has_buff("liedetector"):
		parts.append("心理热线→字幕")
	if Game.has_buff("leave"):
		parts.append("请假条→今晚不记过")
	if Game.box_hint != "":
		parts.append("老员工：" + Game.box_hint)
	for id: String in ["fake_id", "pardon"]:
		if Game.has_buff(id):
			parts.append("%s×%d" % [{"fake_id": "检讨书", "pardon": "道歉信"}[id], int(Game.buffs[id])])
	print("DBG buffs ", parts)
	var was_empty := _buffs.text == ""
	# 一样一行，后面几行和第一行的道具名对齐（「已激活：」正好四个全角字宽）
	_buffs.text = ("已激活：" + "\n　　　　".join(parts)) if not parts.is_empty() else ""
	if was_empty and _buffs.text != "":
		var tw := _buffs.create_tween()
		for i in 4:
			tw.tween_property(_buffs, "modulate:a", 0.15, 0.18)
			tw.tween_property(_buffs, "modulate:a", 1.0, 0.18)


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color8(20, 18, 28))
	l.add_theme_constant_override("outline_size", 4)


func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 今夜快讯：现在画面上这个单元的灯坏了。
func _lights_broken() -> bool:
	return not NightRules.find("lights", "unit", unit).is_empty()


var _flick_next := 0.0
var _flick_mul := 1.0


## 灯乱闪的亮度：每 0.05～0.12 秒换一次，三成的机会暗下去（按时间，不按帧：30 帧、60 帧闪得一样）。
func _flicker() -> float:
	if _t >= _flick_next:
		_flick_next = _t + randf_range(0.05, 0.12)
		_flick_mul = randf_range(0.25, 0.6) if randf() < 0.3 else 1.0
	return _flick_mul
