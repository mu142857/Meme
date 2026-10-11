// 监控屏的老电视滤镜：盖在监控画面（走廊 + 来访者 + 画面上的字）上面，读它下面已经画好的东西再处理。
// 色散（红蓝错开）、偏冷绿的褪色、扫描线、偶尔一下横向抖动、往下滚的亮带、噪点、四角压暗。
// 梗图本身保持高清，只靠这层滤镜显得像监控录像（作者定的：不像素化，只加老电视条纹）。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float lines = 106.0;        // 扫描线条数（屏幕 212 像素高，两像素一条）
uniform float line_strength = 0.16;
uniform float chroma = 0.0018;      // 红蓝错开多少（按整个窗口的比例）
uniform float fade = 0.32;          // 褪色、偏冷绿
uniform float noise_amount = 0.05;
uniform float roll_speed = 0.09;    // 亮带往下滚的速度
uniform float glitch = 1.0;         // 0 = 不抖；临时调大可以做「信号不好」
uniform float burst = 0.0;          // 0～1：换姿势时的花屏（横向撕裂 + 模糊 + 雪花），test.gd 里一闪而过

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 local = UV;
	float t = TIME;
	float tick = floor(t * 14.0);
	float jolt = step(0.965, hash(vec2(tick, 3.1))) * glitch;          // 偶尔抖一下
	float wob = sin(local.y * 90.0 + t * 7.0) * 0.0004 + jolt * sin(local.y * 40.0 + tick) * 0.006;
	// 花屏：按横条错开，越花错得越多
	float band = floor(local.y * 24.0 + floor(t * 30.0) * 7.0);
	wob += (hash(vec2(band, floor(t * 30.0))) - 0.5) * 0.03 * burst;
	vec2 uv = SCREEN_UV + vec2(wob, 0.0);
	float ch = chroma * (1.0 + burst * 5.0);
	vec3 c = vec3(texture(screen_tex, uv + vec2(ch, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(ch, 0.0)).b);
	if (burst > 0.0) {                 // 横向模糊：左右各取几次平均
		vec3 acc = c;
		for (int i = 1; i <= 4; i++) {
			float o = float(i) * 0.004 * burst;
			acc += texture(screen_tex, uv + vec2(o, 0.0)).rgb + texture(screen_tex, uv - vec2(o, 0.0)).rgb;
		}
		c = mix(c, acc / 9.0, burst);
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l) * vec3(0.86, 1.0, 0.94), fade);
	c *= 1.0 - line_strength * (0.5 + 0.5 * sin(local.y * lines * 6.2832));
	float bar = abs(fract(local.y - t * roll_speed) - 0.5);
	c *= 0.94 + 0.06 * smoothstep(0.0, 0.1, bar);
	float n = hash(local * vec2(613.0, 977.0) + fract(t * 7.3));
	c += (n - 0.5) * noise_amount;
	c = mix(c, vec3(n) * 0.8, burst * 0.45);   // 雪花
	vec2 dd = local - 0.5;
	c *= 1.0 - dot(dd, dd) * 0.85;
	COLOR = vec4(c, 1.0);
}
