shader_type canvas_item;

// 原图透镜（Scenes/lens_view.gd）：只在圆里画，圆外丢掉。
// 真身：原图（不带任何怪异）。假货：它的轮廓里是一团噪点（AI 仿冒），一闪一闪。
// center / radius 用贴图像素算（lens_view 把鼠标换算到这张图上）。

uniform vec2 center = vec2(-999.0);
uniform float radius = 30.0;
uniform bool fake = false;
uniform float time_s = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	if (distance(px, center) > radius) {
		discard;
	}
	vec4 c = texture(TEXTURE, UV);
	if (fake) {
		vec2 cell = floor(px / 2.0);
		float n = hash(cell + floor(time_s * 14.0));
		vec3 col = mix(vec3(0.16, 0.13, 0.22), vec3(0.78, 0.76, 0.86), n);
		col = mix(col, vec3(0.62, 0.2, 0.32), step(0.93, hash(cell * 1.7 + floor(time_s * 6.0))));
		c = vec4(col, c.a);
	}
	COLOR = c;
}
