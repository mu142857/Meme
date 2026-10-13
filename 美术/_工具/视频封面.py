"""视频封面（不是 Toy 的游戏封面）：16:9（1920×1080）和 4:3（1440×1080），输出到 meme/宣传素材/。
就是游戏界面本身：左边监控屏里大笑奶龙（抱头、张嘴，正常的，放大到脸很清楚），右边档案电脑屏幕铺成纯底色，
大号像素字「寻找 / 伪梗」（和视频标题「寻找伪人，但未识别到人脸！」接上：读数窗正好写着「未识别到人脸」）（描一圈深色边，压在机器上也看得清）。机位、单元、时间、REC 都去掉了。
字越少越好，别的梗、说明都不要。
底图从游戏里截（录制脚本的 cover 段）：
  Godot --path meme --minimized res://录制/录制.tscn -- --clip=cover --plain --clean --scale=1.85 --down=130 --no-tutorial --force-draw --out=<png>
  （要 1920×1080：截之前在 meme/ 放一个 override.cfg 把 window_width/height_override 改成 1920×1080，截完删掉）
跑法：python3 视频封面.py <底图1 png（--down=130）> <底图2 png（--down=175）>
像素字按游戏像素（480×270 的 1 格 = 4 个真像素）画：小画布上用 PixelFont 不抗锯齿写，再最近邻放大 4 倍。
4:3 不硬裁：监控屏整台留着（游戏像素 0～360），右边只露一条档案电脑，字放在右下，跨过两台机器，不挡脸。"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
PRJ = ROOT + '/meme'; OUT = ROOT + '/宣传素材'; os.makedirs(OUT, exist_ok=True)
PIXEL = PRJ + '/Shared/PixelFont.ttf'
K = 4                                           # 一个游戏像素 = 4 个真像素（1920 / 480）
SCREEN = (280, 10, 190, 194)                    # 档案电脑屏幕（游戏像素，Art/page1.json 的 archive.screen）
BG = (64, 72, 146)                              # 档案详情页上半那块蓝
BG_DOT = (74, 84, 160)
WHITE = (246, 244, 236); EDGE = (22, 20, 56); RED = (232, 62, 72)


def blank_screen(base):
	"""档案屏幕铺成纯底色 + 细点纹（原来的档案内容都盖掉）。"""
	w, h = SCREEN[2], SCREEN[3]
	im = Image.new('RGB', (w, h), BG)
	d = ImageDraw.Draw(im)
	for y in range(0, h, 3):
		for x in range((y // 3) % 2 * 2, w, 4):
			d.point((x, y), fill=BG_DOT)
	base.paste(im.resize((w * K, h * K), Image.NEAREST), (SCREEN[0] * K, SCREEN[1] * K))


def words(lines, width=480):
	"""游戏像素大小的透明图层（width×270）：每行 ([(字, 颜色), ...], 字号倍数, 中心 x, 顶 y)，一行里可以几段不同颜色。
	每个字描一圈 1 格深色边，再往右下压几格影子。"""
	layer = Image.new('RGBA', (width, 270), (0, 0, 0, 0))
	d = ImageDraw.Draw(layer)
	d.fontmode = '1'                            # 不抗锯齿
	for segs, mul, cx, top in lines:
		f = ImageFont.truetype(PIXEL, 14 * mul)
		full = ''.join(t for t, _ in segs)
		l, t, r, b = f.getbbox(full)
		x = cx - (r - l) // 2 - l
		yy = top - t
		for passes in ('shadow', 'edge', 'fill'):
			xx = x
			for text, col in segs:
				if passes == 'shadow':
					for dx, dy in [(2, 2), (3, 3), (2, 3), (3, 2), (4, 4)]:
						d.text((xx + dx, yy + dy), text, font=f, fill=EDGE)
				elif passes == 'edge':
					for dx in (-1, 0, 1):
						for dy in (-1, 0, 1):
							if dx or dy:
								d.text((xx + dx, yy + dy), text, font=f, fill=EDGE)
				else:
					d.text((xx, yy), text, font=f, fill=col)
				xx += f.getlength(text)
	return layer.resize((width * K, 270 * K), Image.NEAREST)


def save(im, name):
	im.save(OUT + '/' + name)
	print(OUT + '/' + name, im.size)


WALL = (16, 14, 29)                             # 游戏里两台机器后面的墙


# 16:9：底图 1（奶龙脸在中上，--down=130）。字在右边档案屏上：「寻找」6 倍白字，「伪梗」8 倍红字（比屏幕宽，压出框一点）
base = Image.open(sys.argv[1]).convert('RGB')
assert base.size == (1920, 1080), base.size
blank_screen(base)
c = base.convert('RGBA')
c.alpha_composite(words([([('寻找', WHITE)], 6, 368, 22), ([('伪梗', RED)], 8, 370, 108)]))
save(c.convert('RGB'), '视频封面_16比9_1920x1080.png')

# 4:3（主页上显示的是这张）：底图 2（奶龙更靠下，--down=175，头顶空出走廊天花板）。只要监控屏这一台（游戏像素 0～272），
# 放在 360×270 中间，两边补墙；「寻找伪梗」一行压在顶上（白「寻找」+红「伪梗」），底下读数窗「未识别到人脸」完整露出来。
low = Image.open(sys.argv[2]).convert('RGB')
c = Image.new('RGBA', (360 * K, 270 * K), WALL + (255,))
c.paste(low.crop((0, 0, 272 * K, 270 * K)), (44 * K, 0))
c.alpha_composite(words([([('寻找', WHITE), ('伪梗', RED)], 6, 180, 14)], 360))
save(c.convert('RGB'), '视频封面_4比3_1440x1080.png')
