class_name TitleMenu
extends Control

## 开始页面：开机以后，右边档案电脑的屏幕上出一个菜单（这时还进不了第二页）。
##   继续游戏  一局里从设置「返回主菜单」叫回来时有（can_continue）：从停下的地方接着玩；
##             有存档时（每过完一天存一次，Shared/cloud.gd）写「继续：第 N 天」（saved_night），从那一天开头接着玩
##   开始游戏  点开分成左右两半：右半「开始教学」，左半「直接开始」（暗的，要先关注作者）
##   排行榜    天数榜、成就榜（Scenes/leaderboard_page.gd，整页盖上来）
##   成就      Scenes/achievement_page.gd
##   开发人员  监控屏变绿、一页页打出制作和感谢（Scenes/credits_view.gd，内容 Data/credits.json）
## 「直接开始」没关注时弹关注卡：去关注 / 我已关注（网页上会去查；不在网页上直接放行，方便测试）。
## 版本号连点 DEV_TAPS 下（两下之间不超过 DEV_TAP_GAP 毫秒）开关开发者模式（Shared/dev_panel.gd）：手机上没有 F8。
## 开了就算关注了，正停在「直接开始」或关注卡这一页的话，回到刷新过的开始游戏页。
## 盖在档案界面上面（190×194，画面上从 (280, 10) 开始），配色跟档案电脑一样：深蓝底、浅灰条、14 号像素字。

signal start_tutorial
signal start_game
signal continue_game
signal show_credits      # 「开发人员」：Main 在监控屏上放制作人员（Scenes/credits_view.gd）

const FONT: FontFile = preload("res://Shared/PixelFont.ttf")
const BG := Color8(34, 64, 50)
const BAR := Color8(52, 92, 70)
const ROW := Color8(204, 209, 212)
const ROW_HI := Color8(62, 120, 88)
const NAVY := Color8(36, 72, 52)
const WHITE := Color8(238, 240, 242)
const DIM := Color8(146, 170, 152)
const W := 190.0
const H := 194.0

const DEV_TAPS := 40          # 作者 2026-10-13：7 下太容易碰出来
const DEV_TAP_GAP := 600
const GRACE_MS := 300       # 换页以后这么久里不认点击：连点两下时，第二下不会落到新一页同一位置的键上

var _page: Control
var can_continue := false
var saved_night := 0        # 存档里的一局下一天是第几天（> 1 时「继续」写成「继续：第 N 天」）
var _at_main := false       # 正停在首页（云存档读回来以后要刷新「继续」）
var locked := false         # 已经选了开局 / 继续，淡出途中再点都不算（Main 设）
var _ready_at := 0
var _follow_hint: Label     # 「我已关注」下面的查询结果
var _on_split := false      # 正停在开始游戏（分两半）或关注卡这一页
var _taps := 0
var _last_tap := 0


func _ready() -> void:
	size = Vector2(W, H)
	clip_contents = true
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	_show_main()
	Game.dev_changed.connect(_on_dev)
	Cloud.changed.connect(_on_save_changed)


## 云存档读回来了（可能多了一局存档）：停在首页、又不是一局里叫回来的，就刷新一下。
func _on_save_changed() -> void:
	if not _at_main or locked or (can_continue and saved_night == 0):
		return
	can_continue = Cloud.has_run()
	saved_night = Cloud.run_night() if can_continue else 0
	_show_main()


func _show_main() -> void:
	_clear()
	_text("木城一中", Vector2(0, 30), WHITE, true)
	_text("校门监控系统", Vector2(0, 48), DIM, true)
	_at_main = true
	var half := (W - 46) * 0.5
	if can_continue:
		var label := ("继续：第 %d 天" % saved_night) if saved_night > 1 else "继续游戏"
		# 四行键都是 22 高（再矮 14 号字就放不下，会被切掉下半截），行距 26，最后一行到 168，下面留给版本号
		_button(label, Rect2(20, 68, W - 40, 22), func() -> void: continue_game.emit(), "play")
		_button("开始游戏", Rect2(20, 94, W - 40, 22), _show_split)
		_button("排行榜", Rect2(20, 120, half, 22), _show_rank, "rank")
		_button("成就", Rect2(26 + half, 120, half, 22), _show_achievements, "flower")
		_button("开发人员", Rect2(20, 146, half, 22), func() -> void: show_credits.emit())
		_button("更多游戏", Rect2(26 + half, 146, half, 22), Game.open_hub)   # 合集「像素游戏社」（Game.HUB_TOY）
	else:
		_button("开始游戏", Rect2(20, 80, W - 40, 26), _show_split, "play")
		_button("排行榜", Rect2(20, 114, half, 24), _show_rank, "rank")
		_button("成就", Rect2(26 + half, 114, half, 24), _show_achievements, "flower")
		_button("开发人员", Rect2(20, 146, half, 22), func() -> void: show_credits.emit())
		_button("更多游戏", Rect2(26 + half, 146, half, 22), Game.open_hub)
	var v := Settings.version()
	var ver := _text(v if v != "" else "v0.1", Vector2(0, H - 16), Color(DIM, 0.6), true)
	ver.mouse_filter = Control.MOUSE_FILTER_STOP
	ver.gui_input.connect(_tap_version)


func _on_dev() -> void:
	if _on_split and Game.following:
		_show_split()


func _tap_version(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var now := Time.get_ticks_msec()
	_taps = _taps + 1 if now - _last_tap <= DEV_TAP_GAP else 1
	_last_tap = now
	if _taps >= DEV_TAPS:
		_taps = 0
		Game.set_dev(not Game.dev)


func _show_split() -> void:
	_clear()
	_on_split = true
	_text("开始游戏", Vector2(0, 40), WHITE, true)
	if can_continue:
		_text("会从头开始，这一局不保留", Vector2(0, 62), DIM, true)
	var half := (W - 30) * 0.5
	var direct := _button("直接开始", Rect2(12, 92, half, 34), _direct, "play")
	if not Game.following:
		direct.modulate = Color(1, 1, 1, 0.45)
	_button("开始教学", Rect2(18 + half, 92, half, 34), func() -> void: start_tutorial.emit(), "play")
	_text("推荐先教学", Vector2(18 + half, 130), DIM, true, half)
	_button("返回", Rect2(20, 158, 64, 22), _show_main, "back")


func _direct() -> void:
	if Game.following:
		start_game.emit()
		return
	_clear()
	_on_split = true
	_text("关注一下作者，", Vector2(0, 46), WHITE, true)
	_text("就能直接开始！", Vector2(0, 64), WHITE, true)
	_button("去关注", Rect2(20, 102, (W - 46) * 0.5, 24), _open_author)
	_button("我已关注", Rect2(26 + (W - 46) * 0.5, 102, (W - 46) * 0.5, 24), _check_follow)
	_follow_hint = _text("", Vector2(0, 134), DIM, true)
	_button("返回", Rect2(20, 158, 64, 22), _show_split, "back")


## 关注了却一直查不到：和第二晚的关注卡（Scenes/follow_card.gd）一样，点过「去关注」、过了 FollowCard.ESCAPE_AFTER 秒、
## 「我已关注」又查不到 FollowCard.ESCAPE_MISSES 次，查询结果那一行换成「关注了还是打不开？点这里」，点了就信他。
var _went_at := -1.0
var _misses := 0


func _open_author() -> void:
	Game.open_author_page()          # 要在这次点击里直接调（toy.navigate 必须由点击触发）
	if _went_at < 0.0:
		_went_at = Time.get_ticks_msec() / 1000.0


func _check_follow() -> void:
	var hint := _follow_hint
	hint.text = "查询中……"
	Game.check_follow(func(ok: bool) -> void:
		if ok:
			_show_split()
			return
		if not is_instance_valid(hint):
			return
		_misses += 1
		if _went_at < 0.0:
			hint.text = "还没查到关注，稍后再试"
		elif _misses >= FollowCard.ESCAPE_MISSES and Time.get_ticks_msec() / 1000.0 - _went_at >= FollowCard.ESCAPE_AFTER:
			_escape(hint)
		else:
			hint.text = "刚关注要等一会儿才查得到")


func _escape(l: Label) -> void:
	l.text = "关注了还是打不开？点这里"
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	l.mouse_entered.connect(func() -> void: l.add_theme_color_override("font_color", WHITE))
	l.mouse_exited.connect(func() -> void: l.add_theme_color_override("font_color", DIM))
	l.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			l.accept_event()
			Sfx.play(self, &"click")
			Game.following = true
			_show_split())


## 「开发人员」演示时这块屏的样子：只写在放什么、第几页，只有「下一页」「返回」两个键（别的键都收起来，不能半路走掉）。
## 左边监控屏上直接点也能翻页；放完或者点了返回，回到首页。
func show_credits_side(cv: CreditsView) -> void:
	_clear()
	_text("开发人员", Vector2(0, 30), WHITE, true)
	_text("左边监控屏正在放", Vector2(0, 54), DIM, true)
	_text("点它也能翻页", Vector2(0, 72), DIM, true)
	var page := _text("", Vector2(0, 100), WHITE, true)
	var update := func(i: int, n: int) -> void:
		if is_instance_valid(page):
			page.text = "第 %d / %d 页" % [i + 1, n]
	update.call(0, cv.page_count())
	cv.page_changed.connect(update)
	cv.closed.connect(func() -> void:
		if not locked:
			_show_main())
	_button("下一页", Rect2(20, 126, W - 40, 24), cv.next_page, "play")
	_button("返回", Rect2(20, 158, 64, 22), cv.finish, "back")


## 成就：整页盖上来（Scenes/achievement_page.gd），关掉回到开始菜单。
func _show_achievements() -> void:
	var page := AchievementPage.new()
	get_tree().root.add_child(page)
	page.open()


## 排行榜：整页盖上来（Scenes/leaderboard_page.gd）。
func _show_rank() -> void:
	var page := LeaderboardPage.new()
	get_tree().root.add_child(page)
	page.open()


# ---------------------------------------------------------------------------

func _clear() -> void:
	_ready_at = Time.get_ticks_msec() + GRACE_MS
	_on_split = false
	_at_main = false
	if _page != null:
		_page.queue_free()
	_page = Control.new()
	_page.size = size
	_page.use_parent_material = true
	add_child(_page)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.use_parent_material = true
	_page.add_child(bg)
	var bar := ColorRect.new()
	bar.color = BAR
	bar.size = Vector2(W, 15)
	bar.use_parent_material = true
	_page.add_child(bar)


func _text(s: String, at: Vector2, color: Color, center := false, width := W) -> Label:
	var l := Label.new()
	l.text = s
	l.position = at - Vector2(0, 2)
	l.size = Vector2(width, 16)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.use_parent_material = true
	_page.add_child(l)
	return l


# 按钮做成凸起的键：上面是键面（左上一道受光的亮边，右下切一块暗一点的面），下面露出 3 像素厚的键身。
# 悬停变深蓝白字（和档案列表选中一样）；按下去键面往下沉、键身只剩 1 像素，松手才算点了。
# icon：键面上字左边的小图标，"play" 三角、"rank" 三根柱子、"flower" 小红花、"back" 往左的三角，"" 不画。
const KEY_DEPTH := 3
const ICON_W := 6.0
const ICON_GAP := 5.0
const KEY_COLORS := {   # 键面、暗切面、受光边、键身、字
	false: [Color8(204, 209, 212), Color8(188, 194, 204), Color8(232, 235, 238), Color8(112, 140, 120), NAVY],
	true: [Color8(72, 132, 96), Color8(62, 120, 88), Color8(110, 172, 130), Color8(26, 56, 40), WHITE],
}


func _button(s: String, r: Rect2, action: Callable, icon := "") -> Control:
	var b := Control.new()
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.use_parent_material = true
	var st := {"hover": false, "down": false}
	var l := Label.new()
	l.text = s
	l.size = Vector2(r.size.x, r.size.y - KEY_DEPTH)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.use_parent_material = true
	b.add_child(l)
	# 有图标时，图标（宽 ICON_W）+ 空 ICON_GAP + 字 当成一组在键面上居中；键太窄就贴着左边留 3 像素，图标不出界。
	var text_w := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var icon_x := maxf(3.0, floorf((r.size.x - ICON_W - ICON_GAP - text_w) * 0.5))
	if icon != "":
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position.x = icon_x + ICON_W + ICON_GAP
		l.size.x = r.size.x - l.position.x

	var refresh := func() -> void:
		var c: Array = KEY_COLORS[st.hover]
		l.add_theme_color_override("font_color", c[4])
		l.position.y = KEY_DEPTH - 1 if st.down else 0
		b.queue_redraw()
	b.draw.connect(func() -> void:
		var c: Array = KEY_COLORS[st.hover]
		var w := b.size.x
		var sink := KEY_DEPTH - 1 if st.down else 0
		var top := float(sink)
		var bottom := b.size.y - KEY_DEPTH + sink
		b.draw_rect(Rect2(0, top, w, b.size.y - top), c[3])               # 键身
		b.draw_rect(Rect2(0, top, w, bottom - top), c[0])                 # 键面
		b.draw_colored_polygon(PackedVector2Array([                       # 右下暗切面
			Vector2(w * 0.3, bottom), Vector2(w, top + (bottom - top) * 0.35), Vector2(w, bottom)]), c[1])
		b.draw_rect(Rect2(0, top, w, 1), c[2])                            # 受光边
		b.draw_rect(Rect2(0, top, 1, bottom - top), c[2])
		if icon == "":
			return
		var x := icon_x
		var y := (top + bottom) * 0.5
		match icon:
			"play":
				b.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 4), Vector2(x + 5, y), Vector2(x, y + 4)]), c[4])
			"back":
				b.draw_colored_polygon(PackedVector2Array([Vector2(x + 5, y - 4), Vector2(x, y), Vector2(x + 5, y + 4)]), c[4])
			"rank":
				for i in 3:
					var bh: int = [4, 8, 6][i]
					b.draw_rect(Rect2(x + i * 3, y + 4 - bh, 2, bh), c[4])
			"flower":                                 # 一朵小红花（热梗伪人这里是奖章）：一圈花瓣、空心的花心、一截茎
				for p: Rect2 in [Rect2(1, -5, 1, 1), Rect2(4, -5, 1, 1), Rect2(0, -4, 6, 1), Rect2(0, -3, 2, 2),
						Rect2(4, -3, 2, 2), Rect2(0, -1, 6, 1), Rect2(1, 0, 1, 1), Rect2(4, 0, 1, 1), Rect2(2, 1, 2, 3)]:
					b.draw_rect(Rect2(p.position + Vector2(x, y), p.size), c[4])
	)   # lambda 以 match 结尾时，右括号要单独一行，不然 Godot 会把它当成下一个 match 分支
	b.mouse_entered.connect(func() -> void:
		st.hover = true
		refresh.call())
	b.mouse_exited.connect(func() -> void:
		st.hover = false
		st.down = false
		refresh.call())
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			b.accept_event()
			if locked or Time.get_ticks_msec() < _ready_at:
				st.down = false
				return
			if e.pressed:
				st.down = true
				refresh.call()
			elif st.down:
				st.down = false
				refresh.call()
				Sfx.play(self, &"click")
				action.call())
	refresh.call()
	_page.add_child(b)
	return b
