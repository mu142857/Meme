// 聚光遮罩：洞外压暗，洞里透明。坐标是画面像素（480×270）。
shader_type canvas_item;

uniform vec4 hole0 = vec4(0.0);   // x, y, 宽, 高；宽 = 0 表示没有
uniform vec4 hole1 = vec4(0.0);
uniform vec4 hole2 = vec4(0.0);
uniform float dim = 0.38;

bool inside(vec2 p, vec4 h) { return h.z > 0.0 && p.x >= h.x - 2.0 && p.y >= h.y - 2.0 && p.x <= h.x + h.z + 2.0 && p.y <= h.y + h.w + 2.0; }

void fragment() {
	vec2 p = UV * vec2(480.0, 270.0);
	bool hole = inside(p, hole0) || inside(p, hole1) || inside(p, hole2);
	COLOR = vec4(0.03, 0.02, 0.05, hole ? 0.0 : dim);
}
