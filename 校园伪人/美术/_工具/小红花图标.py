"""校园版成就图标：一朵小红花 16×16（成就解锁的提示条、开始菜单「成就」页、结算卡）。
热梗伪人用的是金奖章（meme 美术/_工具/成就图标.py），校园版换成小学发的小红花：五瓣红花、黄花心、一根短茎两片叶子。
拿到的是红的（campus/Art/achieve/flower.png），没拿到的是灰的（flower_locked.png）。
照 成就图标.py 的画法：按最终尺寸逐像素画，无边缘、无黑色，光从左上来。
用法：python3 小红花图标.py [预览图路径]   （给了路径就另存一张放大 8 倍的预览）
"""
import math
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../campus/Art/achieve"))

RED = [(255, 160, 146), (240, 104, 100), (214, 68, 78), (172, 46, 66), (132, 38, 64)]   # 高光 → 最暗（带梅子色）
YEL = [(255, 232, 140), (238, 190, 80), (204, 146, 64)]
GRN = [(150, 204, 124), (98, 160, 100), (64, 116, 84)]
GRAY = [(214, 210, 220), (178, 174, 188), (150, 146, 160), (124, 120, 138), (100, 96, 116)]   # 没拿到：按明暗换成灰紫

CX, CY = 7.5, 6.0       # 花头中心
PETAL_R, PETAL_D = 3.1, 3.9     # 花瓣半径、花瓣中心离花心多远
LIGHT = (-0.6, -0.8)    # 光从左上来

# 叶子和茎逐像素点（g 亮、m 中、d 暗）
LEAVES = [
	"................",
	"..g..........m..",   # 第 11 行开始；第一行留空，和花头接上
	".gmm..d....mmd..",
	"..mmd.d...mdd...",
	"...dd.dmmd......",
	"......d.........",
]
LEAF_TOP = 10


def flower() -> Image.Image:
	im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
	petals = [(CX + PETAL_D * math.cos(math.radians(-90 + k * 72)), CY + PETAL_D * math.sin(math.radians(-90 + k * 72)))
		for k in range(5)]
	for y in range(16):
		for x in range(16):
			px, py = x + 0.5, y + 0.5
			dc = math.hypot(px - CX - 0.5, py - CY - 0.5)
			if dc < 2.3:                                          # 花心
				t = (px - CX - 0.5) * LIGHT[0] + (py - CY - 0.5) * LIGHT[1]
				im.putpixel((x, y), YEL[0 if t > 0.4 else 1 if t > -0.6 else 2] + (255,))
				continue
			ds = sorted((math.hypot(px - 0.5 - ax, py - 0.5 - ay), i) for i, (ax, ay) in enumerate(petals))
			if ds[0][0] > PETAL_R and dc > PETAL_D:
				continue
			ax, ay = petals[ds[0][1]]
			# 每片花瓣自己受光：朝左上的半边亮；两片花瓣挤在一起的缝暗一档；越往右下整体越暗
			t = ((px - 0.5 - ax) * LIGHT[0] + (py - 0.5 - ay) * LIGHT[1]) / PETAL_R
			g = ((px - CX) * LIGHT[0] + (py - CY) * LIGHT[1]) / 7.0
			v = t * 0.6 + g * 0.9
			lvl = 1 if v > 0.35 else 2 if v > -0.25 else 3 if v > -0.75 else 4
			# 花瓣缝：两片花瓣之间、从花心放射出去的一条暗线，外端剪一个小缺口
			a = math.degrees(math.atan2(py - CY - 0.5, px - CX - 0.5)) + 90 - 36
			perp = abs((a + 36) % 72 - 36) / 57.3 * dc
			if dc > 4.9 and perp < 1.0:
				continue
			if dc > 2.6 and perp < 0.55:
				lvl = min(4, max(lvl + 1, 3))
			im.putpixel((x, y), RED[lvl] + (255,))
	for (x, y) in [(5, 2), (4, 3), (5, 3), (2, 5)]:              # 左上几片花瓣边上的高光
		if im.getpixel((x, y))[3]:
			im.putpixel((x, y), RED[0] + (255,))
	for r, row in enumerate(LEAVES):
		for x, ch in enumerate(row):
			if ch in "gmd" and im.getpixel((x, LEAF_TOP + r))[3] == 0:
				im.putpixel((x, LEAF_TOP + r), GRN["gmd".index(ch)] + (255,))
	return im


def grayed(im: Image.Image) -> Image.Image:
	"""按亮度排序，把每种颜色换成 GRAY 里同一档。"""
	cols = sorted({im.getpixel((x, y))[:3] for y in range(16) for x in range(16) if im.getpixel((x, y))[3]}, key=lambda c: -(0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]))
	lum = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
	lo, hi = lum(cols[-1]), lum(cols[0])
	out = im.copy()
	for y in range(16):
		for x in range(16):
			c = im.getpixel((x, y))
			if c[3]:
				k = round((hi - lum(c)) / (hi - lo) * (len(GRAY) - 1))
				out.putpixel((x, y), GRAY[k] + (255,))
	return out


red = flower()
gray = grayed(red)
red.save(f"{OUT}/flower.png")
gray.save(f"{OUT}/flower_locked.png")
if len(sys.argv) > 1:
	pv = Image.new("RGBA", (16 * 8 * 2 + 36, 16 * 8 + 24), (40, 34, 48, 255))
	pv.alpha_composite(red.resize((128, 128), Image.NEAREST), (12, 12))
	pv.alpha_composite(gray.resize((128, 128), Image.NEAREST), (152, 12))
	pv.save(sys.argv[1])
print("ok")
