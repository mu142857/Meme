extends Node

## 自动加载「Game」：现在是第几晚，哪些装备解锁了。以后的来访者、计分、存档也放这里。
## 解锁表照 设计/游戏设计草案.md 第 9 节：周一对讲机加全部免费工具，周二安检托盘，周三测温枪，
## 周四情绪扫描仪，周五电话，周六胶片机位和原图透镜（放大镜）。
## 没解锁的装备在第二页的暗处躺着（不受灯光照，见 page_instruments.gd）。

signal night_changed

const UNLOCK_NIGHT := {
	&"intercom": 1, &"archive": 1, &"drawer": 1, &"camera": 1, &"coin_jar": 1, &"boards": 1,
	&"tray": 2, &"thermometer": 3, &"scanner": 4, &"phone": 5, &"film": 6, &"lens": 6,
}

var night := 1
var judged := 0       # 一共判了几位
var correct := 0      # 判对几位


func unlocked(tool: StringName) -> bool:
	return night >= int(UNLOCK_NIGHT.get(tool, 1))


func set_night(n: int) -> void:
	night = clampi(n, 1, 7)
	night_changed.emit()
