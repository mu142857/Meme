"""硬币罐 v6（38x56，只重画这一件，别的小仪器还是 tools_v5.py）。
v5 的问题：硬币左右伸出了玻璃（最左画到第 1 列、最右到第 36 列，玻璃只有 2～35 列），而且硬币是直接压在玻璃上画的，不像装在里面。
v6：硬币只排在玻璃里面（4～31 列），堆成中间高两边低的小丘；画完硬币再罩一层玻璃色，右边背光的玻璃面、
正面高光、纸标签都盖在硬币上面。旧图备份在 08_小仪器/_旧版_v5/。
跑完检查没有近黑像素、复制到 meme/Art/tools/（尺寸没变，场景里的位置不用动）。"""
import os, sys, random, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from PIL import Image, ImageDraw
from oscar_shade import facet
ART = os.path.dirname(HERE); D = ART + '/08_小仪器'
GAME = os.path.join(os.path.dirname(ART), 'meme', 'Art', 'tools')
METAL = [(222, 222, 230), (196, 196, 206), (168, 168, 182), (140, 140, 156), (116, 114, 132)]
GLASS = (194, 206, 214)
GOLD = [(238, 206, 134), (214, 178, 100), (190, 152, 80), (164, 128, 70)]   # 亮边、币面、暗面、底沿


def mix(c, t, k):
	return tuple(round(a + (b - a) * k) for a, b in zip(c, t))


im = Image.new('RGBA', (38, 56), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
R = lambda b, c: d.rectangle(b, fill=c + (255,))
# 盖子
R((4, 0, 33, 7), METAL[2]); R((4, 0, 33, 1), METAL[0]); R((30, 0, 33, 7), METAL[3])
for x in range(6, 32, 3): R((x, 2, x, 6), METAL[1])            # 盖子边上的竖纹
# 玻璃（先画整块，硬币画在里面，最后再盖背光面和高光）
R((2, 8, 35, 55), GLASS); R((2, 8, 35, 10), (176, 188, 198))
R((3, 11, 31, 51), (184, 196, 206))                            # 透过玻璃看到的罐子里面，暗一点

# 硬币：一枚 7x3（侧着看的一摞），堆成小丘
random.seed(5)
coins = []
for row in range(8):
	half = [14, 14, 13, 12, 10, 8, 6, 3][row]                # 这一层左右能铺多宽（以 17.5 列为中心）
	lo, hi = max(4, round(17.5 - half)), min(31, round(17.5 + half))
	y = 49 - row * 3
	x = lo + (row % 2) * 2
	while x + 6 <= hi:
		coins.append((x + random.randint(0, 1), y))
		x += 5
	if x < hi - 2:                                           # 这一层右边剩下的空，靠右再塞一枚
		coins.append((hi - 6, y))
for (x, y) in sorted(coins, key=lambda c: (-c[1], c[0])):   # 下面的先画，上面一层压住下面一层
	x = max(4, min(25, x))
	R((x + 1, y, x + 5, y), GOLD[0])                           # 上沿亮边
	R((x, y + 1, x + 6, y + 1), GOLD[1])
	R((x + 1, y + 2, x + 5, y + 2), GOLD[3])                   # 下沿
	im.putpixel((x + 6, y + 1), GOLD[2] + (255,))              # 右边背光

# 硬币在玻璃里面：罩一层玻璃色
px = im.load()
for yy in range(11, 52):
	for xx in range(3, 32):
		r, g, b, a = px[xx, yy]
		if (r, g, b) != (184, 196, 206):
			px[xx, yy] = mix((r, g, b), GLASS, 0.22) + (255,)

R((32, 8, 35, 55), (170, 182, 192)); R((2, 52, 35, 55), (178, 190, 200))   # 右边背光的玻璃面 + 厚底
R((5, 12, 6, 48), (238, 244, 246)); R((8, 12, 8, 30), (222, 232, 236))     # 正面高光
R((9, 16, 28, 24), (232, 224, 200)); R((9, 16, 28, 16), (244, 238, 220))   # 纸标签
for x in range(12, 26, 2): im.putpixel((x, 20), (196, 92, 104, 255))
im = facet(im, cell=8, min_area=40, seed=13)

os.makedirs(D + '/_旧版_v5', exist_ok=True)
old = D + '/_旧版_v5/tool_coin_jar.png'
if not os.path.exists(old):
	shutil.copy(D + '/tool_coin_jar.png', old)
out = D + '/tool_coin_jar.png'
im.save(out)
# 去黑边.py 一 import 就会把所有素材扫一遍，这里只查这一张：不能有近黑的像素
dark = [p for p in Image.open(out).get_flattened_data() if p[3] > 0 and 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] < 52]
assert not dark, f'{len(dark)} 个近黑像素'
shutil.copy(out, GAME + '/tool_coin_jar.png')
Image.open(out).resize((38 * 8, 56 * 8), Image.NEAREST).save(D + '/预览_硬币罐_8x.png')
print('ok', im.size, len(coins), 'coins')
