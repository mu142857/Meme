# 用法：python3 补全耄耋哈气2.py 输入.png 输出.png
# 圆头耄耋_哈气2：猫背超出了视频画面右边，右侧被切成一条竖直边。
# 画布往右扩，按背的走势（上面往外、下面往里的斜率）接一条 Hermite 曲线当新背线，中间用紧挨着的毛填：近接缝镜像、远处平移，越靠外越暗一点。
import sys
from PIL import Image
import numpy as np
inp, out = sys.argv[1:3]
a0 = np.asarray(Image.open(inp).convert('RGBA')).astype(float)
H, W = a0.shape[:2]
PAD = 40
a = np.zeros((H, W + PAD, 4)); a[:, :W] = a0
NW = W + PAD
right = np.full(H, np.nan)
for y in range(H):
    xs = np.where(a0[y, :, 3] > 128)[0]
    if len(xs): right[y] = xs.max()
y0, y1 = 450, 800
x0, x1 = right[y0], right[y1]
m0 = (right[y0] - right[y0 - 50]) / 50
m1 = (right[y1 + 50] - right[y1]) / 50
L = y1 - y0
def hermite(y):
    t = (y - y0) / L
    h00, h10, h01, h11 = 2*t**3 - 3*t**2 + 1, t**3 - 2*t**2 + t, -2*t**3 + 3*t**2, t**3 - t**2
    return h00 * x0 + h10 * L * m0 + h01 * x1 + h11 * L * m1
peak = 0
for y in range(y0, y1 + 1):
    R = hermite(y)
    peak = max(peak, R)
    seam = int(right[y]) - 6                   # 原来的边往里几格，避开软边
    if R <= seam: continue
    width = int(np.ceil(R)) - seam
    for x in range(seam, min(NW, int(np.ceil(R)) + 1)):
        mir = a[y, max(0, 2 * seam - x), :3]
        tra = a[y, max(0, x - width), :3]
        k = np.clip((x - seam) / 14, 0, 1)
        c = mir * (1 - k) + tra * k
        dark = 1 - 0.15 * (x - seam) / max(1.0, R - seam)
        a[y, x, :3] = c * dark
        a[y, x, 3] = 255 * np.clip(R - x + 1, 0, 1)
o = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
o = o.crop((0, 0, int(np.ceil(peak)) + 3, H))
o.save(out)
print(o.size, 'peak', round(peak, 1))
