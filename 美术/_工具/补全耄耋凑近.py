# 用法：python3 补全耄耋凑近.py 输入.png 输出.png
# 圆头耄耋_凑近：底边被前面的木头挡出一个缺口，左下半身被木柱挡住，留下一条竖直边。
# 缺口：把上面的毛往下镜像填满；左边：沿肩膀往下接一条顺的轮廓，中间用紧挨着的毛左右镜像填上，越靠外越暗一点，显得是圆的。
import sys
from PIL import Image
import numpy as np
inp, out = sys.argv[1:3]
a = np.asarray(Image.open(inp).convert('RGBA')).astype(float)
H, W = a.shape[:2]
A = a[..., 3]

# 1. 底边缺口
for x in range(W):
    ys = np.where(A[:, x] > 128)[0]
    if not len(ys) or x < 100:
        continue
    b = ys.max()
    if H - 1 - b > 2 and b > H - 120:
        b -= 9                                 # 缺口边上那几行是软边、发暗，一起盖掉
        for y in range(b + 1, H):
            a[y, x] = a[max(0, 2 * b - y), x]
            a[y, x, 3] = 255

# 2. 左边：y=700 以下原来的左边缘被木柱压成竖线，改成从肩膀顺下来的一条线
left = np.full(H, np.nan)
for y in range(H):
    xs = np.where(a[y, :, 3] > 128)[0]
    if len(xs): left[y] = xs.min()
Y0 = 700
target = left.copy()
x_end = 28.0                                  # 底下的左边缘
for y in range(Y0, H):
    t = (y - Y0) / (H - 1 - Y0)
    target[y] = left[Y0] + (x_end - left[Y0]) * (1 - (1 - t) ** 2)
for y in range(Y0, H):
    if np.isnan(left[y]): continue
    seam = int(left[y]) + 9                    # 原来的边往里几格，避开软边
    L = target[y]
    if L >= seam: continue
    for x in range(max(0, int(np.floor(L))), seam):
        # 靠近接缝用镜像（接得上），远一点改成平移拷贝（花纹方向不反），中间 16 格渐变
        width = seam - int(np.floor(L))
        m = a[y, min(W - 1, 2 * seam - x), :3]
        t = a[y, min(W - 1, x + width), :3]
        k = np.clip((seam - x) / 16, 0, 1)
        c = m * (1 - k) + t * k
        dark = 1 - 0.18 * (seam - x) / max(1.0, seam - L)
        a[y, x, :3] = c * dark
        a[y, x, 3] = 255 * np.clip(x - L + 1, 0, 1)
# 3. 底下 80 行里左右都是实的、自己却透明的细缝，用左右两边补上
for it in range(4):
    for y in range(H - 80, H):
        for x in range(1, W - 3):
            if a[y, x, 3] < 250:
                for gap in (1, 2, 3):
                    if a[y, x - 1, 3] > 250 and a[y, x + gap, 3] > 250:
                        a[y, x, :3] = (a[y, x - 1, :3] + a[y, x + gap, :3]) / 2
                        a[y, x, 3] = 255
                        break
# 再从上往下：底下 80 行里夹在左右实心之间的透明像素，拿正上方那格补
for y in range(H - 80, H):
    xs = np.where(a[y, :, 3] > 250)[0]
    if not len(xs): xs = np.where(a[y - 1, :, 3] > 250)[0]
    for x in range(xs.min(), xs.max() + 1):
        if a[y, x, 3] < 250 and a[y - 1, x, 3] > 250:
            a[y, x] = a[y - 1, x]
# 最后兜底：底下 80 行里左右实心之间还没满的，按左右最近的实心像素插值，补满
for y in range(H - 80, H):
    solid = np.where(a[y, :, 3] > 250)[0]
    if len(solid) < 2: continue
    for x in range(solid.min(), solid.max() + 1):
        if a[y, x, 3] <= 250:
            l = solid[solid < x].max(); r = solid[solid > x].min()
            t = (x - l) / (r - l)
            a[y, x, :3] = a[y, l, :3] * (1 - t) + a[y, r, :3] * t
            a[y, x, 3] = 255
o = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
o.save(out)
print(o.size)
