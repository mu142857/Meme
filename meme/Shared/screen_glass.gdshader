// 商店那台显示器的屏幕玻璃：盖在网页上面（Scenes/shop_page.gd），读它下面已经画好的东西再处理。
// 比监控屏的老电视滤镜（cctv.gdshader）轻得多：网页上的字要看得清，所以不褪色、不抖。
// 一点点色散、细扫描线、慢慢往下滚的亮带、一点点闪、轻噪点、四角压暗，左上一片斜着的玻璃反光。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float lines = 127.0;          // 扫描线条数（屏幕 254 像素高，两像素一条）
uniform float line_strength = 0.07;
uniform float chroma = 0.0007;        // 红蓝错开多少（按整个窗口的比例）
uniform float noise_amount = 0.025;
uniform float roll_speed = 0.06;      // 亮带往下滚的速度
uniform float glare = 0.05;           // 玻璃反光有多亮

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 local = UV;
	float t = TIME;
	vec3 c = vec3(texture(screen_tex, SCREEN_UV + vec2(chroma, 0.0)).r,
		texture(screen_tex, SCREEN_UV).g,
		texture(screen_tex, SCREEN_UV - vec2(chroma, 0.0)).b);
	c *= 1.0 - line_strength * (0.5 + 0.5 * sin(local.y * lines * 6.2832));
	float bar = abs(fract(local.y - t * roll_speed) - 0.5);           // 往下滚的一条略亮的带
	c *= 0.97 + 0.03 * smoothstep(0.0, 0.12, bar) + 0.03 * (1.0 - smoothstep(0.0, 0.04, bar));
	c *= 1.0 + 0.008 * sin(t * 53.0);                                 // 电源一点点闪
	c += (hash(local * vec2(613.0, 977.0) + fract(t * 7.3)) - 0.5) * noise_amount;
	vec2 dd = local - 0.5;
	c *= 1.0 - dot(dd * vec2(0.9, 1.2), dd * vec2(0.9, 1.2)) * 0.55;   // 四角压暗
	float g = local.x * 0.8 + local.y;                                 // 左上一片斜着的反光，边缘柔
	c += glare * smoothstep(0.55, 0.25, g) * smoothstep(0.0, 0.18, g);
	COLOR = vec4(c, 1.0);
}
