class_name FocusMask
extends CanvasLayer

## 教学关的聚光遮罩：除了「洞」里的地方，整个画面压暗一点、点不动。洞可以有好几个（比如搜索框 + 搜出来的那一行）。
## set_holes([Rect2, ...])：只有这些地方能点；[] = 哪里都不能点；off() = 撤掉遮罩。
## 在切页箭头（110 层）之上、便利贴（130）和特写（140）、设置菜单（160）之下：特写和齿轮始终能点。

const MAX_HOLES := 3
const DIM := 0.38

var _cover: Cover


class Cover extends Control:
	var holes: Array = []

	func _has_point(p: Vector2) -> bool:
		for r: Rect2 in holes:
			if r.grow(1.0).has_point(p):
				return false             # 洞里的点击穿下去，交给下面的东西
		return true


func _ready() -> void:
	layer = 120
	_cover = Cover.new()
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://Shared/focus_mask.gdshader")
	_cover.material = mat
	var rect := ColorRect.new()                 # 真正画压暗的是它（用父节点的材质），点击归 _cover 管
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.use_parent_material = true
	_cover.add_child(rect)
	add_child(_cover)
	off()


func set_holes(rects: Array) -> void:
	visible = true
	_cover.holes = rects
	var m: ShaderMaterial = _cover.material
	for i in MAX_HOLES:
		var r: Rect2 = rects[i] if i < rects.size() else Rect2()
		m.set_shader_parameter("hole%d" % i, Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	m.set_shader_parameter("dim", DIM)


func off() -> void:
	visible = false
	_cover.holes = []
