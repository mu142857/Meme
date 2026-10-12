// 来访者身上的怪异：给假货用的，一个一个开关。贴在来访者那张图上（Sprite2D），坐标是图自己的 0～1。
// 眼睛、嘴的位置每张图不一样，写在 Data/roster.json 的 points 里，换姿势时由 cctv_feed.gd 改。
// 所有效果都是在原图上实时改，不另外画东西、不生成新图；最后外面还有老电视滤镜。
// 哪种怪异开哪几个参数，见 Data/anomalies.json（由 美术/_工具/怪异目录.py 生成）。
shader_type canvas_item;
render_mode unshaded;

uniform float aspect = 1.0;            // 图的高 / 宽，让眼睛的圈是圆的
uniform float seed = 0.0;              // 每个来访者不一样：污渍、斑纹的位置跟着变

// ---- 整体颜色 ----
uniform float hue_shift = 0.0;         // 颜色整体偏（0～1 一圈）
uniform float gray = 0.0;              // 褪成黑白
uniform float saturate = 0.0;          // 颜色过分鲜艳
uniform float invert = 0.0;            // 反色
uniform float posterize = 0.0;         // 色阶变少，像劣质压缩
uniform float channel_swap = 0.0;      // 红绿蓝互换
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // 罩一层颜色（a = 多浓）
uniform float pale = 0.0;              // 发白、没血色
uniform float dark = 0.0;              // 整个人发黑

// ---- 形状 ----
uniform float symmetric = 0.0;         // 1 = 左半边镜像到右边；2 = 右半边镜像到左边：「太完美」
uniform float flip_v = 0.0;            // 倒过来
uniform float warp_head = 0.0;         // 上半截（头）变大
uniform float warp_long = 0.0;         // 中间一段被拉长（脖子、身子变长）
uniform float squash = 0.0;            // 中间一段被压扁
uniform float wave = 0.0;              // 身子像水波一样左右晃
uniform float melt = 0.0;              // 下半截往下流、化掉
uniform float slices = 0.0;            // 身上一条条横着错开（只错身体，不错画面）
uniform float twist = 0.0;             // 上下拧成麻花
uniform float pixelate = 0.0;          // 身体变成马赛克
uniform float blur = 0.0;              // 身体糊掉
uniform float lean = 0.0;              // 整个人歪着（上面往一边偏）

// ---- 表面 ----
uniform float stain = 0.0;             // 一块块污渍
uniform vec4 stain_color : source_color = vec4(0.32, 0.05, 0.07, 1.0);
uniform float stain_scale = 9.0;       // 污渍块的大小（数越大块越碎）
uniform float stripes = 0.0;           // 身上一道道条纹
uniform vec4 stripe_color : source_color = vec4(0.1, 0.1, 0.12, 1.0);
uniform float spots = 0.0;             // 身上一个个圆点
uniform vec4 spot_color : source_color = vec4(0.1, 0.1, 0.12, 1.0);
uniform float cracks = 0.0;            // 身上裂纹
uniform float holes = 0.0;             // 身上透出一个个洞（看得见后面的走廊）
uniform float fade = 0.0;              // 半透明（像鬼影）
uniform float ghost = 0.0;             // 旁边多一个重影
uniform vec2 ghost_offset = vec2(0.06, 0.0);
uniform float outline = 0.0;           // 身体边缘发光
uniform vec4 outline_color : source_color = vec4(0.9, 0.2, 0.2, 1.0);
uniform float static_skin = 0.0;       // 身上是雪花点
uniform float scan_skin = 0.0;         // 身上有自己的扫描线（像屏幕里的屏幕）
uniform float pulse = 0.0;             // 一明一暗地闪（呼吸灯）

// ---- 眼睛 ----
uniform vec3 eye1 = vec3(-1.0);        // x, y, 半径（按宽度算）；x < 0 = 没有
uniform vec3 eye2 = vec3(-1.0);
uniform float eye_glow = 0.0;          // 眼睛发光
uniform vec4 eye_color : source_color = vec4(1.0, 0.12, 0.08, 1.0);   // 发什么颜色的光
uniform float eye_hollow = 0.0;        // 眼睛变成黑洞
uniform float eye_white = 0.0;         // 眼睛全白，没有瞳孔
uniform float eye_big = 0.0;           // 眼睛放大
uniform float eye_small = 0.0;         // 眼睛缩小
uniform vec2 eye_shift = vec2(0.0);    // 眼睛整体挪了位置（按宽度算）
uniform float eye_one = 0.0;           // 只剩一只眼（另一只抹平）
uniform vec3 eye_extra = vec3(-1.0);   // 多出来的一只眼：x, y（贴图坐标）, 大小倍数
uniform float eye_tears = 0.0;         // 眼睛下面往下淌
uniform vec4 tears_color : source_color = vec4(0.05, 0.03, 0.06, 1.0);
uniform float eye_spin = 0.0;          // 眼睛里的东西在转

// ---- 嘴 ----
uniform vec4 mouth = vec4(-1.0);       // x, y, 宽, 高；x < 0 = 没有
uniform float mouth_gone = 0.0;        // 嘴被抹平：用嘴上方一点的颜色盖住
uniform float mouth_wide = 0.0;        // 嘴被拉宽
uniform float mouth_dark = 0.0;        // 嘴里黑洞洞的
uniform vec2 mouth_extra = vec2(-1.0); // 多出来一张嘴的位置（贴图坐标）
uniform float mouth_up = 0.0;          // 嘴挪到了上面（额头上）

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 hue(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float a = h * 6.2832;
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}
float eye_d(vec2 uv, vec3 e) { return e.x < 0.0 ? 99.0 : length((uv - e.xy) * vec2(1.0, aspect)) / max(e.z, 0.001); }
bool in_mouth(vec2 uv, vec4 m) {
	vec2 q = (uv - (m.xy - m.zw * 0.5)) / m.zw;
	return m.x >= 0.0 && q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0;
}

// 采样坐标：所有「形状」类的怪异都在这里改 uv
vec2 shape_uv(vec2 uv, float t) {
	if (flip_v > 0.5) uv.y = 1.0 - uv.y;
	if (symmetric > 0.5 && symmetric < 1.5 && uv.x > 0.5) uv.x = 1.0 - uv.x;
	if (symmetric > 1.5 && uv.x < 0.5) uv.x = 1.0 - uv.x;
	if (lean != 0.0) uv.x += (1.0 - uv.y) * lean;
	if (twist != 0.0) uv.x = 0.5 + (uv.x - 0.5) * cos((uv.y - 0.5) * twist * 6.0) ;
	if (wave > 0.0) uv.x += sin(uv.y * 18.0 + t * 3.0) * 0.025 * wave;
	if (slices > 0.0) {
		float band = floor(uv.y * 14.0);
		uv.x += (hash(vec2(band, seed)) - 0.5) * 0.12 * slices;
	}
	if (warp_head > 0.0 && uv.y < 0.45) {            // 头大：上半截往中心收着取色
		float k = mix(1.0, 0.7, warp_head * smoothstep(0.45, 0.1, uv.y));
		uv = vec2(0.5 + (uv.x - 0.5) * k, 0.45 + (uv.y - 0.45) * k);
	}
	if (warp_long > 0.0 && uv.y > 0.3 && uv.y < 0.7) {   // 中段拉长：中段取色范围变小
		uv.y = 0.5 + (uv.y - 0.5) * mix(1.0, 0.55, warp_long);
	}
	if (squash > 0.0 && uv.y > 0.25 && uv.y < 0.75) {
		uv.y = 0.5 + (uv.y - 0.5) * mix(1.0, 1.6, squash);
	}
	if (melt > 0.0 && uv.y > 0.55) {                   // 下半截往下流：一列一列往上取色
		float drip = noise(vec2(uv.x * 22.0, seed)) * melt * 0.25 * smoothstep(0.55, 1.0, uv.y);
		uv.y -= drip;
	}
	if (pixelate > 0.0) {
		float n = mix(200.0, 18.0, pixelate);
		uv = (floor(uv * vec2(n, n * aspect)) + 0.5) / vec2(n, n * aspect);
	}
	return uv;
}

// 眼睛、嘴：在形状改完之后，再按五官的位置改一次 uv
vec2 face_uv(vec2 uv, float t) {
	// 眼睛整体挪了位置：眼睛附近取色往反方向偏
	if (eye_shift != vec2(0.0)) {
		for (int i = 0; i < 2; i++) {
			vec3 e = i == 0 ? eye1 : eye2;
			if (e.x < 0.0) continue;
			vec3 moved = vec3(e.xy + eye_shift, e.z);
			if (eye_d(uv, moved) < 1.3) uv = uv - eye_shift;
		}
	}
	if (eye_big > 0.0 || eye_small > 0.0) {
		for (int i = 0; i < 2; i++) {
			vec3 e = i == 0 ? eye1 : eye2;
			float d = eye_d(uv, e);
			if (d < 1.8) uv = e.xy + (uv - e.xy) * mix(1.0, eye_big > 0.0 ? 0.55 : 1.8, max(eye_big, eye_small) * smoothstep(1.8, 0.0, d));
		}
	}
	if (eye_spin > 0.0) {
		for (int i = 0; i < 2; i++) {
			vec3 e = i == 0 ? eye1 : eye2;
			float d = eye_d(uv, e);
			if (d < 1.0) {
				float a = t * 3.0 * eye_spin * (1.0 - d);
				vec2 r = (uv - e.xy) * vec2(1.0, aspect);
				r = vec2(r.x * cos(a) - r.y * sin(a), r.x * sin(a) + r.y * cos(a));
				uv = e.xy + r / vec2(1.0, aspect);
			}
		}
	}
	if (eye_extra.x >= 0.0 && eye1.x >= 0.0) {          // 多一只眼：从第一只眼那里取色
		vec3 x = vec3(eye_extra.xy, eye1.z * eye_extra.z);
		float d = eye_d(uv, x);
		if (d < 1.0) uv = eye1.xy + (uv - eye_extra.xy) / eye_extra.z;
	}
	if (mouth.x >= 0.0 && mouth_wide > 0.0 && in_mouth(uv, vec4(mouth.xy, mouth.z * (1.0 + mouth_wide), mouth.w))) {
		uv.x = mouth.x + (uv.x - mouth.x) / (1.0 + mouth_wide);
	}
	if (mouth.x >= 0.0 && mouth_extra.x >= 0.0 && in_mouth(uv, vec4(mouth_extra, mouth.zw))) {
		uv = mouth.xy + (uv - mouth_extra);
	}
	if (mouth.x >= 0.0 && mouth_up > 0.0) {
		vec2 up = vec2(mouth.x, max(mouth.y - 0.18, mouth.w));
		if (in_mouth(uv, vec4(up, mouth.zw))) uv = mouth.xy + (uv - up);
	}
	return uv;
}

void fragment() {
	float t = TIME;
	vec2 uv = face_uv(shape_uv(UV, t), t);
	bool outside = uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0;   // 采到图外面的地方是透明的（不然会重复出半截身子）
	vec4 col;
	if (blur > 0.0) {
		vec2 px = vec2(0.004, 0.004 / aspect) * (1.0 + blur * 3.0);
		col = vec4(0.0);
		for (int x = -2; x <= 2; x++) for (int y = -2; y <= 2; y++) col += texture(TEXTURE, uv + vec2(float(x), float(y)) * px);
		col /= 25.0;
	} else {
		col = texture(TEXTURE, uv);
	}
	if (ghost > 0.0) {
		vec4 g = texture(TEXTURE, UV - ghost_offset);
		col.rgb = mix(col.rgb, g.rgb, g.a * ghost * 0.6 * (1.0 - col.a * 0.4));
		col.a = max(col.a, g.a * ghost * 0.7);
	}
	// 原来的五官位置（被挪走、被抹掉的地方用旁边的皮肤盖住）
	if (mouth.x >= 0.0 && (mouth_gone > 0.0 || mouth_up > 0.0)) {
		vec2 m0 = mouth.xy - mouth.zw * 0.5;
		vec2 q = (UV - m0) / mouth.zw;
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
			float edge = smoothstep(0.0, 0.25, min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y)));
			vec4 skin = texture(TEXTURE, vec2(UV.x, m0.y - mouth.w * 0.25));
			col.rgb = mix(col.rgb, skin.rgb, edge * max(mouth_gone, mouth_up));
		}
	}
	if (eye_one > 0.0 && eye2.x >= 0.0) {             // 抹的范围比标注大一圈，连眼眶的描线一起抹掉
		float d = eye_d(UV, eye2);
		if (d < 1.6) {
			vec4 skin = texture(TEXTURE, vec2(eye2.x, eye2.y + eye2.z * 2.4 / aspect));
			col.rgb = mix(col.rgb, skin.rgb, eye_one * smoothstep(1.6, 1.3, d));
		}
	}
	if (eye_shift != vec2(0.0)) {                          // 眼睛原来的位置抹平
		for (int i = 0; i < 2; i++) {
			vec3 e = i == 0 ? eye1 : eye2;
			if (e.x < 0.0) continue;
			float d0 = eye_d(UV, e);
			float d1 = eye_d(UV, vec3(e.xy + eye_shift, e.z));
			if (d0 < 1.2 && d1 > 1.3) {
				vec4 skin = texture(TEXTURE, vec2(e.x, e.y + e.z * 2.2 / aspect));
				col.rgb = mix(col.rgb, skin.rgb, smoothstep(1.2, 0.8, d0));
			}
		}
	}
	float a = outside ? 0.0 : col.a;
	vec3 c = col.rgb;

	// 颜色
	if (hue_shift != 0.0) c = clamp(hue(c, hue_shift), 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l), gray);
	c = mix(c, clamp(vec3(l) + (c - vec3(l)) * 2.4, 0.0, 1.0), saturate);
	c = mix(c, vec3(1.0) - c, invert);
	if (posterize > 0.0) c = floor(c * mix(16.0, 3.0, posterize)) / mix(16.0, 3.0, posterize);
	c = mix(c, c.brg, channel_swap);
	c = mix(c, c * tint.rgb * 1.2, tint.a);
	c = mix(c, vec3(0.92, 0.92, 0.95) * (0.6 + 0.4 * l), pale * 0.75);
	c *= 1.0 - dark * 0.75;

	// 表面
	vec2 sp = UV + vec2(seed * 0.37, seed * 0.71);
	if (stain > 0.0) {
		float n = noise(sp * vec2(stain_scale, stain_scale * aspect)) * 0.7 + noise(sp * vec2(stain_scale * 2.6, stain_scale * 2.6 * aspect)) * 0.3;
		float s = smoothstep(0.62 - stain * 0.12, 0.7 - stain * 0.12, n);
		c = mix(c, stain_color.rgb * (0.7 + 0.3 * noise(sp * 60.0)), s * 0.85);
	}
	if (stripes > 0.0) {
		float s = step(0.6, fract((UV.y * aspect + UV.x * 0.3) * 12.0 + seed));
		c = mix(c, stripe_color.rgb, s * stripes * 0.8);
	}
	if (spots > 0.0) {
		vec2 g = sp * vec2(10.0, 10.0 * aspect);
		vec2 f = fract(g) - 0.5;
		float r = 0.15 + 0.2 * hash(floor(g));
		c = mix(c, spot_color.rgb, step(length(f), r) * step(0.5, hash(floor(g) + 3.0)) * spots);
	}
	if (cracks > 0.0) {
		float n = abs(noise(sp * vec2(14.0, 14.0 * aspect)) - 0.5);
		c = mix(c, vec3(0.06, 0.04, 0.06), smoothstep(0.03, 0.0, n) * cracks);
	}
	if (static_skin > 0.0) c = mix(c, vec3(hash(UV * 300.0 + fract(t * 9.0))), static_skin * 0.7);
	if (scan_skin > 0.0) c *= 1.0 - scan_skin * 0.5 * step(0.5, fract(UV.y * aspect * 60.0));

	// 眼睛的颜色
	float d = min(eye_d(UV, eye1), eye_d(UV, eye2));
	if (eye_shift != vec2(0.0)) d = min(eye_d(UV, vec3(eye1.xy + eye_shift, eye1.z)), eye_d(UV, vec3(eye2.xy + eye_shift, eye2.z)));
	if (eye_one > 0.0) d = eye_d(UV, eye1);
	if (eye_extra.x >= 0.0) d = min(d, eye_d(UV, vec3(eye_extra.xy, eye1.z * eye_extra.z)));
	if (d < 1.0) {
		c = mix(c, vec3(0.02, 0.01, 0.02), eye_hollow * smoothstep(1.0, 0.7, d));
		c = mix(c, vec3(0.97, 0.97, 0.96), eye_white * smoothstep(1.0, 0.6, d));
		c = mix(c, eye_color.rgb, eye_glow * smoothstep(1.0, 0.3, d));
	}
	if (eye_glow > 0.0 && d < 2.2) c += eye_color.rgb * 0.5 * eye_glow * smoothstep(2.2, 1.0, d) * 0.5;
	if (eye_tears > 0.0) {
		for (int i = 0; i < 2; i++) {
			vec3 e = i == 0 ? eye1 : eye2;
			if (e.x < 0.0) continue;
			float dx = abs(UV.x - e.x) / max(e.z, 0.001);
			float below = (UV.y - e.y) * aspect / max(e.z, 0.001);
			float len = 1.0 + eye_tears * 4.0;
			float w = 0.32 * (1.0 - 0.5 * clamp((below - 0.6) / len, 0.0, 1.0));
			if (dx < w && below > 0.6 && below < len) c = mix(c, tears_color.rgb, 0.85 * (1.0 - smoothstep(len * 0.6, len, below)));
		}
	}
	if (mouth.x >= 0.0 && mouth_dark > 0.0) {           // 嘴的框里一个椭圆
		vec2 q = (UV - mouth.xy) / (mouth.zw * 0.5);
		float r = dot(q, q);
		if (r < 1.0) c = mix(c, vec3(0.02, 0.01, 0.02), mouth_dark * 0.9 * smoothstep(1.0, 0.7, r));
	}

	// 透明
	if (holes > 0.0) {
		float n = noise(sp * vec2(7.0, 7.0 * aspect));
		a *= 1.0 - smoothstep(0.68 - holes * 0.1, 0.72 - holes * 0.1, n);
	}
	a *= 1.0 - fade * 0.6;
	if (pulse > 0.0) c *= 1.0 - pulse * 0.45 * (0.5 + 0.5 * sin(t * 4.0));
	// 边缘发光：自己是透明的、旁边是不透明的
	if (outline > 0.0 && a < 0.5) {
		float o = 0.0;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785;
			o = max(o, texture(TEXTURE, uv + vec2(cos(ang) * 0.012, sin(ang) * 0.012 / aspect)).a);
		}
		if (o > 0.5) { c = outline_color.rgb; a = outline * (0.6 + 0.4 * sin(t * 5.0)); }
	}
	COLOR = vec4(c, a);
}
