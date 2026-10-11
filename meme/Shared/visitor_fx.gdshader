// 来访者身上的破绽：给假货用的，一个一个开关。贴在来访者那张图上（Sprite2D），坐标是图自己的 0～1。
// 眼睛、嘴的位置每张图不一样，写在 Data/roster.json 的 points 里，换姿势时由 cctv_feed.gd 改。
// 所有效果都是在原图上改，不另外画东西；最后外面还有老电视滤镜。
shader_type canvas_item;
render_mode unshaded;

uniform float aspect = 1.0;            // 图的高 / 宽，让眼睛的圈是圆的
uniform float hue_shift = 0.0;         // 颜色整体偏（0～1 一圈）：颜色不对
uniform float symmetric = 0.0;         // 1 = 左半边镜像到右半边：「太完美」
uniform float stain = 0.0;             // 0～1：身上一块块暗色污渍
uniform vec4 stain_color : source_color = vec4(0.32, 0.05, 0.07, 1.0);
uniform vec3 eye1 = vec3(-1.0);        // x, y, 半径（按宽度算）；x < 0 = 没有
uniform vec3 eye2 = vec3(-1.0);
uniform float eye_glow = 0.0;          // 眼睛发红光
uniform float eye_hollow = 0.0;        // 眼睛变成黑洞
uniform float eye_big = 0.0;           // 眼睛放大（0～1）
uniform vec4 mouth = vec4(-1.0);       // x, y, 宽, 高；x < 0 = 没有
uniform float mouth_gone = 0.0;        // 嘴被抹平：用嘴上方一点的颜色盖住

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

void fragment() {
	vec2 uv = UV;
	if (symmetric > 0.5 && uv.x > 0.5) uv.x = 1.0 - uv.x;
	// 眼睛放大：圈里面往圆心收着取色
	if (eye_big > 0.0) {
		for (int i = 0; i < 2; i++) {
			vec3 e = i == 0 ? eye1 : eye2;
			float d = eye_d(uv, e);
			if (d < 1.6) uv = e.xy + (uv - e.xy) * mix(1.0, 0.55, eye_big * smoothstep(1.6, 0.0, d));
		}
	}
	// 嘴抹平：嘴的框里取框上沿再往上一点的颜色
	if (mouth.x >= 0.0 && mouth_gone > 0.0) {
		vec2 m0 = mouth.xy - mouth.zw * 0.5;
		vec2 q = (uv - m0) / mouth.zw;
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
			float edge = smoothstep(0.0, 0.25, min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y)));
			vec4 skin = texture(TEXTURE, vec2(uv.x, m0.y - mouth.w * 0.25));
			vec4 orig = texture(TEXTURE, uv);
			COLOR = mix(orig, vec4(skin.rgb, orig.a), edge * mouth_gone);
		} else {
			COLOR = texture(TEXTURE, uv);
		}
	} else {
		COLOR = texture(TEXTURE, uv);
	}
	float a = COLOR.a;
	vec3 c = COLOR.rgb;
	if (hue_shift != 0.0) c = clamp(hue(c, hue_shift), 0.0, 1.0);
	float d = min(eye_d(uv, eye1), eye_d(uv, eye2));
	if (d < 1.0) {
		c = mix(c, vec3(0.02, 0.01, 0.02), eye_hollow * smoothstep(1.0, 0.7, d));
		c = mix(c, vec3(1.0, 0.12, 0.08), eye_glow * smoothstep(1.0, 0.3, d));
	}
	if (eye_glow > 0.0 && d < 2.2) c += vec3(0.6, 0.05, 0.02) * eye_glow * smoothstep(2.2, 1.0, d) * 0.5;
	if (stain > 0.0) {
		float n = noise(UV * vec2(9.0, 9.0 * aspect)) * 0.7 + noise(UV * vec2(23.0, 23.0 * aspect)) * 0.3;
		float s = smoothstep(0.62 - stain * 0.12, 0.7 - stain * 0.12, n);
		c = mix(c, stain_color.rgb * (0.7 + 0.3 * noise(UV * 60.0)), s * 0.85);
	}
	COLOR = vec4(c, a);
}
