# 叮咚鸡抠图修补：头右边被「抠出主体」切掉一块方的，身体左边被视频画面截断。
# 用法：python3 补全叮咚鸡.py 素材/梗图_截图/叮咚鸡_3D白鸡.png <原抠图.png> <输出.png>
import sys
from PIL import Image
import numpy as np
src_path, cut_path, out_path = sys.argv[1:4]
src = np.asarray(Image.open(src_path).convert('RGB')).astype(float)
cut = np.asarray(Image.open(cut_path).convert('RGBA')).astype(float)
OX, OY = 14, 806                 # 抠好的图在截图里的位置（逐像素比对找到的）
H, W = cut.shape[:2]
A = cut[..., 3].copy()
RGB = cut[..., :3].copy()

# 0. 左边两列是视频黑边，丢掉；第 0 行右上那一小撮杂点也丢掉
A[:, :3] = 0
A[:20] = 0

# 1. 头右边被切掉的方块：头左右对称，轴在 x=108。用左半边的轮廓镜像出右半边的形状，颜色取截图原像素
AXIS = 108
for y in range(0, 230):
    for x in range(AXIS, W):
        xm = 2 * AXIS - x
        px = src[OY + y, OX + x]
        whitish = px.min() > 150 and px.max() - px.min() < 40
        if 0 <= xm < W and A[y, x] < 128 and A[y, xm] > 0 and (y < 180 or whitish):
            A[y, x] = A[y, xm]
            RGB[y, x] = src[OY + y, OX + x]

# 2. 身体左边被画面截断：往左补一块。
#    目标左边缘：画面没截到的行用原轮廓，截到的行用「右边缘 − 身体宽度 154」，再整体抹平，接上不出折角。
P = 64
NW = W + P
A[:, :5] = 0                      # 再多丢两列：贴着黑边那两列发灰，会成一条竖线
A2 = np.zeros((H, NW)); R2 = np.zeros((H, NW, 3))
A2[:, P:] = A; R2[:, P:] = RGB
left = np.full(H, np.nan); right = np.full(H, np.nan)
for y in range(H):
    xs = np.where(A[y] > 128)[0]
    if len(xs): left[y] = xs.min() + P; right[y] = xs.max() + P
def smooth(v, k):
    out = v.copy()
    for y in range(H):
        seg = v[max(0, y - k):y + k + 1]
        seg = seg[~np.isnan(seg)]
        if len(seg): out[y] = seg.mean()
    return out
rs = smooth(right, 9)
BODY_W = 154
Y0 = 180
target = left.copy()
for y in range(Y0, H):
    if np.isnan(left[y]): continue
    if left[y] <= 5 + P:
        target[y] = rs[y] - BODY_W
target[Y0:] = smooth(target, 12)[Y0:]
for y in range(Y0, H):
    if np.isnan(left[y]): continue
    L = target[y]; R = rs[y]
    seam = int(left[y])               # 这一行原图可信的最左一列
    if L < seam:
        def mirror(x):
            xm = int(round(L + R - x))
            return R2[y, min(max(xm, seam), NW - 1)]
        off = np.mean([R2[y, seam + 1 + i] - mirror(seam + 1 + i) for i in range(4)], axis=0)
        for x in range(max(0, int(np.floor(L))), seam + 1):
            d = seam - x
            R2[y, x] = np.clip(mirror(x) + off * max(0.0, 1 - d / 40), 0, 255)
            A2[y, x] = 255 * np.clip(x - L + 1, 0, 1)
    else:
        A2[y, :int(np.floor(L))] = 0
        if 0 <= int(np.floor(L)) < NW:
            A2[y, int(np.floor(L))] *= 1 - (L - np.floor(L))

out = np.dstack([R2, A2]).astype(np.uint8)
im = Image.fromarray(out, 'RGBA')
im = im.crop(im.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox())
im.save(out_path)
print(im.size)
