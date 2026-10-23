"""小卖部「木木新作·角色特批」的商品图：campus/Art/shop/shop_mumu_pass.png，40×40（详情页放大 2 倍）。
一张红头公文：顶上两道红字（「木城一中」抬头），一道红线中间一颗星，几行灰字，右下角盖一枚红色圆章。
照 meme 美术/_工具/商店图标.py 的画法：按最终尺寸逐像素画，不描黑边，地上一道淡紫影子。
用法：python3 特批函图标.py
"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../campus/Art/shop/shop_mumu_pass.png"))

PAPER = [(250, 244, 230), (238, 230, 212), (220, 210, 192), (196, 186, 172)]   # 受光、面、暗、厚度
RED = [(226, 92, 84), (204, 64, 64), (172, 48, 56)]
INKL = (150, 140, 150)
SHADOW = (60, 48, 72, 90)

im = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
R = lambda b, c: d.rectangle(b, fill=c if len(c) == 4 else c + (255,))
P = lambda xy, c: im.putpixel(xy, c if len(c) == 4 else c + (255,))

R((6, 36, 35, 37), SHADOW)                   # 地上的影子
R((6, 3, 33, 35), PAPER[1])                   # 纸面
R((6, 3, 33, 3), PAPER[0]); R((6, 3, 6, 34), PAPER[0])        # 上、左受光
R((33, 4, 33, 35), PAPER[2]); R((7, 35, 33, 35), PAPER[3])    # 右、下背光
R((28, 3, 33, 8), PAPER[2])                   # 右上角折过来一角
d.polygon([(28, 3), (33, 8), (28, 8)], fill=PAPER[0] + (255,))
R((28, 8, 33, 8), PAPER[3])

R((10, 6, 23, 8), RED[1]); R((10, 6, 23, 6), RED[0])            # 红头大字（一道粗红块代替）
R((9, 11, 30, 11), RED[1])                                      # 红线
R((18, 10, 20, 12), RED[0]); P((19, 9), RED[0]); P((19, 13), RED[0])   # 线中间一颗星
for y, x1 in [(15, 29), (18, 30), (21, 26), (24, 22)]:         # 正文几行灰字
	R((10, y, x1, y), INKL)
R((10, 15, 12, 15), RED[1])                                     # 抬头「XX 同学：」的空格是红笔填的

cx, cy, r = 25, 27, 6                                            # 右下角红章：一圈 + 中间一颗星
for x in range(cx - r, cx + r + 1):
	for y in range(cy - r, cy + r + 1):
		dd = (x - cx) ** 2 + (y - cy) ** 2
		if (r - 1.2) ** 2 <= dd <= r * r + 1:
			P((x, y), RED[1] if (x + y) % 5 else RED[0])
R((24, 26, 26, 28), RED[1]); P((25, 25), RED[1]); P((25, 29), RED[1]); P((23, 27), RED[1]); P((27, 27), RED[1])
P((24, 26), RED[0])

im.save(OUT)
print("ok", OUT)
