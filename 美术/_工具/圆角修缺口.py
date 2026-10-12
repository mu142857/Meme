# 圆头耄耋_哈气：胸口被柜子木板、木柱切出的直角缺口修成弧线。
# 用法：python3 圆角修缺口.py 输入.png 输出.png "56,232 62,300 192,290 200,350" left
# 把抠图上被柜子木板、木柱切出来的直角缺口修成一条顺滑的弧线：弧线外侧（缺口那一角）去掉。
# 用法：python3 round_notch.py 输入.png 输出.png "x0,y0 x1,y1 x2,y2 x3,y3" 去掉的一侧(left/right)
import sys
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
inp, out, pts, side = sys.argv[1:5]
P = [tuple(map(float, p.split(','))) for p in pts.split()]
im = Image.open(inp).convert('RGBA')
W, H = im.size
curve = []
for i in range(101):                       # 三次贝塞尔
    t = i / 100
    x = (1-t)**3*P[0][0] + 3*(1-t)**2*t*P[1][0] + 3*(1-t)*t**2*P[2][0] + t**3*P[3][0]
    y = (1-t)**3*P[0][1] + 3*(1-t)**2*t*P[1][1] + 3*(1-t)*t**2*P[2][1] + t**3*P[3][1]
    curve.append((x, y))
edge_x = 0 if side == 'left' else W
cut = [(edge_x, curve[0][1])] + curve + [(curve[-1][0], H), (edge_x, H)]
m = Image.new('L', (W * 4, H * 4), 0)       # 4 倍画，再缩回来，边缘是软的
ImageDraw.Draw(m).polygon([(x * 4, y * 4) for x, y in cut], fill=255)
m = np.asarray(m.resize((W, H), Image.LANCZOS)) / 255
a = np.asarray(im).astype(float)
a[..., 3] *= 1 - m
o = Image.fromarray(a.astype(np.uint8), 'RGBA')
# 不裁边：画布尺寸不变，roster.json 里按比例记的眼睛、嘴的位置才不会偏
o.save(out)
print(o.size)
