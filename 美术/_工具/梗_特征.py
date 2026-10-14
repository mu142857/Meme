"""每个梗的「招牌特征」被换掉的伪人图（作者 2026-10-12：按角色独特的特征做文章，比如 14 酱的项链、牛来的角）。
一个特征一套图：这个梗用到的每张图（平时 / 说话 / 循环帧）都改，说话时也一直是改过的样子。
输出到 meme/Art/memes/swap/<原图名>_<特征>.png（循环帧放 swap/<文件夹>_<特征>/），
roster.json 里各梗的 swaps 引用（14 酱的项链另见 14酱_项链.py）。
坐标都写成占图宽高的比例（0～1）。
跑法：python3 梗_特征.py [梗id ...]   （跑完要让 Godot 导入一次新图，再把 swaps 写进 roster：python3 梗_特征.py --roster）"""
import os, sys, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(os.path.dirname(os.path.dirname(HERE)), 'meme')
MEMES = os.path.join(GAME, 'Art', 'memes')
OUT = os.path.join(MEMES, 'swap')
ROSTER = os.path.join(GAME, 'Data', 'roster.json')


# ---------------------------------------------------------------------------
# 工具
# ---------------------------------------------------------------------------

def load(name):
    return np.asarray(Image.open(os.path.join(MEMES, name + '.png')).convert('RGBA')).astype(np.float32) / 255.0


def save(a, name, feat):
    if '/' in name:                                     # 循环帧：shanshen_loop/02 → swap/shanshen_loop_<feat>/02.png
        folder, f = name.split('/')
        path = os.path.join(OUT, f'{folder}_{feat}', f + '.png')
    else:
        path = os.path.join(OUT, f'{name}_{feat}.png')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA').save(path)
    return path


def grid(a):
    h, w = a.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    return xs / w, ys / h


def hsv(a):
    """h 0～360、s、v 都是 0～1。"""
    img = Image.fromarray((a[..., :3] * 255).astype(np.uint8), 'RGB').convert('HSV')
    x = np.asarray(img).astype(np.float32) / 255.0
    return x[..., 0] * 360.0, x[..., 1], x[..., 2]


def feather(mask, px):
    m = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8), 'L').filter(ImageFilter.GaussianBlur(px))
    return np.asarray(m).astype(np.float32) / 255.0


def box(a, x0, y0, x1, y1):
    x, y = grid(a)
    return ((x >= x0) & (x <= x1) & (y >= y0) & (y <= y1)).astype(np.float32)


def recolor(a, mask, rgb, keep=1.0):
    """把 mask 里的颜色换成 rgb，保留原来的明暗（亮处亮、暗处暗）。keep = 明暗保留多少。"""
    lum = a[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
    ref = (lum * mask).sum() / max(mask.sum(), 1e-6)
    shade = (lum / max(ref, 1e-4)) ** keep
    new = np.clip(np.array(rgb, np.float32)[None, None, :] / 255.0 * shade[..., None], 0, 1)
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - mask[..., None]) + new * mask[..., None]
    return out


def erase(a, mask):
    """mask 里变透明（伸出身体外的部位：鸡冠、耳朵、尾巴、角）。"""
    out = a.copy()
    out[..., 3] = a[..., 3] * (1 - mask)
    return out


def fill(a, mask, rgb):
    """mask 里涂成 rgb（不透明），用来补被抹掉的部位后面的身体。"""
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - mask[..., None]) + np.array(rgb, np.float32)[None, None, :] / 255.0 * mask[..., None]
    out[..., 3] = np.maximum(a[..., 3], mask * a[..., 3].max())
    return out


def above(a, p0, p1):
    """在 p0→p1 这条线上方（y 更小）的点。"""
    x, y = grid(a)
    (x0, y0), (x1, y1) = p0, p1
    return y < y0 + (x - x0) * (y1 - y0) / (x1 - x0)


def stretch(a, x0, y0, x1, y1, sx, sy, ax, ay):
    """把 (x0,y0)-(x1,y1) 这块按 (ax, ay) 为锚点放大 sx、sy 倍，盖回原图（角变长用）。"""
    h, w = a.shape[:2]
    im = Image.fromarray((a * 255).astype(np.uint8), 'RGBA')
    crop = im.crop((int(x0 * w), int(y0 * h), int(x1 * w), int(y1 * h)))
    cw, ch = crop.size
    big = crop.resize((max(1, int(cw * sx)), max(1, int(ch * sy))), Image.LANCZOS)
    px = int(ax * w - (ax - x0) / (x1 - x0) * cw * sx)
    py = int(ay * h - (ay - y0) / (y1 - y0) * ch * sy)
    canvas = Image.new('RGBA', im.size, (0, 0, 0, 0))
    canvas.paste(big, (px, py))
    im.alpha_composite(canvas)
    return np.asarray(im).astype(np.float32) / 255.0


def inpaint_rows(a, x0, y0, x1, y1):
    """矩形里每一行用左右两边的颜色横着插值盖住（抹字幕用）。"""
    h, w = a.shape[:2]
    X0, X1, Y0, Y1 = int(x0 * w), int(x1 * w), int(y0 * h), int(y1 * h)
    out = a.copy()
    for yy in range(Y0, Y1):
        l = a[yy, max(0, X0 - 3):X0].mean(0)
        r = a[yy, X1:X1 + 3].mean(0)
        t = np.linspace(0, 1, X1 - X0)[:, None]
        out[yy, X0:X1] = l * (1 - t) + r * t
    blur = np.asarray(Image.fromarray((out * 255).astype(np.uint8), 'RGBA').filter(ImageFilter.GaussianBlur(2))).astype(np.float32) / 255
    m = np.zeros(a.shape[:2], np.float32)
    m[Y0:Y1, X0:X1] = 1
    return out * (1 - m[..., None]) + blur * m[..., None]


def text(a, s, cx, cy, size, fill=(240, 236, 228), shadow=(70, 50, 40)):
    im = Image.fromarray((a * 255).astype(np.uint8), 'RGBA')
    h, w = a.shape[:2]
    font = ImageFont.truetype('/System/Library/Fonts/STHeiti Medium.ttc', int(size * h))
    d = ImageDraw.Draw(im)
    bb = d.textbbox((0, 0), s, font=font)
    x, y = cx * w - (bb[2] - bb[0]) / 2 - bb[0], cy * h - (bb[3] - bb[1]) / 2 - bb[1]
    d.text((x + 1, y + 1), s, font=font, fill=shadow + (200,))
    d.text((x, y), s, font=font, fill=fill + (255,))
    return np.asarray(im).astype(np.float32) / 255.0


def to_im(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA')


def to_a(im):
    return np.asarray(im).astype(np.float32) / 255.0


def soft_ellipse(w, h, edge=0.25):
    """w×h 的椭圆遮罩，边缘渐隐（贴补丁用，不留方框）。"""
    ys, xs = np.mgrid[0:h, 0:w]
    r = np.sqrt(((xs + 0.5) / w * 2 - 1) ** 2 + ((ys + 0.5) / h * 2 - 1) ** 2)
    return np.clip((1 - r) / edge, 0, 1).astype(np.float32)


def paste(a, src, dst, scale=1.0, under=False, edge=0.25, flip=False, alpha=None):
    """把 src=(x0,y0,x1,y1) 这块剪下来（椭圆渐隐边），缩放后中心放到 dst=(cx,cy)。
    under=True：垫在原图下面（多出来的腿这种，被身体挡住的部分看不见）。"""
    h, w = a.shape[:2]
    x0, y0, x1, y1 = max(0, int(src[0] * w)), max(0, int(src[1] * h)), int(src[2] * w), int(src[3] * h)
    patch = a[y0:y1, x0:x1].copy()
    if alpha is None:
        patch[..., 3] *= soft_ellipse(patch.shape[1], patch.shape[0], edge)
    else:                                                  # 自己给遮罩（只剪出某个部位）
        patch[..., 3] *= alpha[y0:y1, x0:x1][:patch.shape[0], :patch.shape[1]]
    im = to_im(patch)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    im = im.resize((max(1, int(im.width * scale)), max(1, int(im.height * scale))), Image.LANCZOS)
    layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    layer.paste(im, (int(dst[0] * w - im.width / 2), int(dst[1] * h - im.height / 2)))
    base = to_im(a)
    if under:
        layer.alpha_composite(base)
        return to_a(layer)
    base.alpha_composite(layer)
    return to_a(base)


def inpaint(a, mask, iters=400, grain=0.012):
    """mask 里的像素用周围的颜色一圈圈往里扩散补上（抹掉五官用），再撒一点颗粒，免得一块死平。"""
    m = mask > 0.5
    out = a.copy()
    out[m, :3] = 0
    known = ((~m) & (a[..., 3] > 0.6)).astype(np.float32)   # 透明的背景不算：不然贴着轮廓的地方会糊进背景色
    col = out[..., :3] * known[..., None]
    wt = known.copy()
    for _ in range(iters):
        c2 = sum(np.roll(np.roll(col, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1))
        w2 = sum(np.roll(np.roll(wt, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1))
        fill_ = m & (w2 > 0)
        col[fill_] = c2[fill_] / w2[fill_][:, None]
        wt[fill_] = 1.0
    rng = np.random.default_rng(7)
    col[m] += rng.normal(0, grain, (m.sum(), 1))
    soft = feather(m.astype(np.float32), 1.5)
    out[..., :3] = a[..., :3] * (1 - soft[..., None]) + col * soft[..., None]
    return out


def ink(a, pts, width, color=(14, 14, 16)):
    """在图上画一条墨线（超采样再缩小，边缘软）。pts 是比例坐标。"""
    h, w = a.shape[:2]
    S = 4
    m = Image.new('L', (w * S, h * S), 0)
    ImageDraw.Draw(m).line([(x * w * S, y * h * S) for x, y in pts], fill=255, width=int(width * w * S), joint='curve')
    for x, y in (pts[0], pts[-1]):
        r = width * w * S / 2
        ImageDraw.Draw(m).ellipse((x * w * S - r, y * h * S - r, x * w * S + r, y * h * S + r), fill=255)
    m = np.asarray(m.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255.0
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - m[..., None]) + np.array(color, np.float32) / 255.0 * m[..., None]
    return out


def curve(x0, x1, y, rise, n=24):
    """一条两头往上翘的弧（咧嘴笑）：中间在 y，两端比中间高 rise。"""
    return [(x0 + (x1 - x0) * t, y - rise * (2 * t - 1) ** 2) for t in np.linspace(0, 1, n)]


# ---------------------------------------------------------------------------
# 每个梗的特征。FEATS[梗id] = [(特征id, 名字, 是否一眼能看出来, {图名: 改法}), ...]
# ---------------------------------------------------------------------------

def niulai_dad(a):                                      # 字幕「妈妈」→「爸爸」
    a = inpaint_rows(a, 0.395, 0.86, 0.515, 0.935)
    return text(a, '爸爸', 0.455, 0.897, 0.05)


def niulai_noears(a):                                   # 两边伸出来的角没了
    x, y = grid(a)
    m = ((x < 0.205) & (y < 0.34)) | ((x > 0.79) & (y < 0.34))
    return erase(a, feather(m.astype(np.float32), 1.5))


def niulai_longears(a):                                 # 耳朵变得又长又尖
    a = stretch(a, 0.06, 0.1, 0.215, 0.32, 1.6, 1.7, 0.215, 0.32)
    return stretch(a, 0.785, 0.09, 0.94, 0.32, 1.6, 1.7, 0.785, 0.32)


def red_mask(a):
    h, s, v = hsv(a)
    return ((h < 20) | (h > 340)) & (s > 0.4) & (v > 0.04)


def dingdong_blue(a):                                   # 红鸡冠变蓝
    m = red_mask(a) & (grid(a)[1] < 0.22)
    return recolor(a, feather(m.astype(np.float32), 1), (40, 90, 230))


def dingdong_nocomb(a):                                 # 鸡冠没了：头顶以上透明，压在头上的那截涂成头的白色
    m = red_mask(a) & (grid(a)[1] < 0.22)
    m = Image.fromarray(m.astype(np.uint8) * 255, 'L').filter(ImageFilter.MaxFilter(5))   # 往外扩一圈，连暗红的描边一起去掉
    m = feather(np.asarray(m).astype(np.float32) / 255.0, 1.2)
    head = ~above(a, (0.5, 0.2), (0.86, 0.145))
    a = fill(a, m * head, (236, 232, 230))
    return erase(a, m * (~head))


def dingdong_blackbeak(a):                              # 橙色的嘴变黑
    h, s, v = hsv(a)
    m = (h > 18) & (h < 50) & (s > 0.45) & (grid(a)[1] > 0.25) & (grid(a)[1] < 0.45)
    return recolor(a, feather(m.astype(np.float32), 1), (30, 26, 30), keep=0.6)


def kangaroo_nose(a):                                   # 棕红的大鼻子变成蓝的
    h, s, v = hsv(a)
    m = box(a, 0.2, 0.3, 0.42, 0.45).astype(bool) & (h < 32) & (a[..., 3] > 0.3)
    return recolor(a, feather(m.astype(np.float32), 1.5), (40, 80, 200))


def kangaroo_oneear(a):                                 # 右边的耳朵没了
    x, y = grid(a)
    m = (x > 0.52) & (y < 0.26) & above(a, (0.53, 0.12), (0.67, 0.23))
    return erase(a, feather(m.astype(np.float32), 2))


def kangaroo_notail(a):                                 # 尾巴没了
    x, y = grid(a)
    m = (x > 0.875) & (y > 0.6) & (y < 0.93)
    return erase(a, feather(m.astype(np.float32), 2))


def dog_pinknose(box_):                                 # 黑鼻子变粉
    def f(a):
        h, s, v = hsv(a)
        m = box(a, *box_).astype(bool) & (v < 0.38)
        return recolor(a, feather(m.astype(np.float32), 2), (225, 120, 150), keep=0.5)
    return f


def cat_blacknose(box_):                                # 粉鼻子变黑
    def f(a):
        h, s, v = hsv(a)
        rg = a[..., 0] / np.maximum(a[..., 1], 1e-3)       # 粉鼻子比橘色的毛更红：红/绿比例高
        m = box(a, *box_).astype(bool) & (h < 26) & (rg > 1.42)
        return recolor(a, feather(m.astype(np.float32), 2), (28, 24, 26), keep=0.4)
    return f


def cat_orangepaw(a):                                   # 白爪子变成橘的
    h, s, v = hsv(a)
    m = box(a, 0.45, 0.84, 0.8, 1.0).astype(bool) & (s < 0.22) & (v > 0.7)
    return recolor(a, feather(m.astype(np.float32), 3), (226, 160, 92), keep=0.7)


def nailong_hands(a):                                   # 棕色的手脚变成红的
    h, s, v = hsv(a)
    m = (h > 10) & (h < 50) & (v < 0.5) & (s > 0.2) & (a[..., 3] > 0.5)
    return recolor(a, feather(m.astype(np.float32), 1.5), (220, 40, 40), keep=0.8)


def nailong_belly(a):                                   # 肚皮上的白块没了，和身子一个颜色
    h, s, v = hsv(a)
    x, y = grid(a)
    m = (s < 0.64) & (v > 0.45) & (h > 25) & (h < 40) & (y > 0.18) & (y < 0.75) & (a[..., 3] > 0.5)
    return recolor(a, feather(m.astype(np.float32), 4), (232, 160, 28), keep=0.6)


def pipa_hair(a):                                       # 黑头发变成金黄的
    h, s, v = hsv(a)
    x, y = grid(a)
    m = (x < 0.34) & (y < 0.36) & (v < 0.3) & (a[..., 3] > 0.5)
    return recolor(a, feather(m.astype(np.float32), 2), (235, 190, 60), keep=0.5)


def pipa_teeth(a):                                      # 白牙变黑
    h, s, v = hsv(a)
    m = box(a, 0.09, 0.185, 0.178, 0.224).astype(bool) & (s < 0.48) & (v > 0.68)
    return recolor(a, feather(m.astype(np.float32), 1), (25, 22, 24), keep=0.3)


def shanshen_shirt(a):                                  # 白 T 恤变成红的
    h, s, v = hsv(a)
    x, y = grid(a)
    m = (y > 0.12) & (y < 0.4) & (x > 0.31) & (x < 0.84) & (s < 0.33) & (v > 0.72) & (a[..., 3] > 0.5)
    return recolor(a, feather(m.astype(np.float32), 1.5), (200, 30, 35), keep=0.8)


def shanshen_shirt_step(y1):                            # 迈步那几帧（05～10）：人歪到一边，不按固定框，整行找白的，衣摆到 y1
    def f(a):
        h, s, v = hsv(a)
        x, y = grid(a)
        m = (y > 0.04) & (y < y1) & (s < 0.33) & (v > 0.72) & (a[..., 3] > 0.5)
        return recolor(a, feather(m.astype(np.float32), 1.5), (200, 30, 35), keep=0.8)
    return f


# ---- 诡异的（2026-10-12 第二批：作者要更多、更好的诡异外貌）----

def shisan_grin(mouth, eyes_x):                         # 小小的一字嘴，咧成了从左脸到右脸的大笑
    def f(a):
        mx, my = mouth
        a = inpaint(a, feather(box(a, mx - 0.05, my - 0.02, mx + 0.05, my + 0.02), 0) > 0.5, iters=60)
        x0, x1 = eyes_x
        return ink(a, curve(x0, x1, my + 0.012, 0.075), 0.007)
    return f


def shisan_hairpeek(eyes):                               # 两边的头发里，各露出一只一样的眼睛
    def f(a):
        (l, r) = eyes
        a = paste(a, l, (0.12, 0.55), 0.55, edge=0.35)
        return paste(a, r, (0.88, 0.57), 0.55, edge=0.35)
    return f


def slit_pupils(boxes):                                  # 圆圆的大黑瞳孔，竖成了一条缝（像蛇）
    def f(a):
        h, w = a.shape[:2]
        hh, s, v = hsv(a)
        out = a
        for b in boxes:
            m = box(a, *b).astype(bool) & (v < 0.3)
            if m.sum() < 10:
                continue
            ys, xs = np.where(m)
            out = recolor(out, feather(m.astype(np.float32), 1.2), (196, 168, 70), keep=0.35)
            cx, cy = xs.mean() / w, ys.mean() / h
            pw, ph = (xs.max() - xs.min()) / w, (ys.max() - ys.min()) / h
            im = to_im(out)
            S = 4
            mk = Image.new('L', (w * S, h * S), 0)
            ImageDraw.Draw(mk).ellipse(((cx - pw * 0.09) * w * S, (cy - ph * 0.5) * h * S, (cx + pw * 0.09) * w * S, (cy + ph * 0.5) * h * S), fill=255)
            mk = np.asarray(mk.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255.0
            out = to_a(im)
            out[..., :3] = out[..., :3] * (1 - mk[..., None]) + np.array([0.04, 0.03, 0.03]) * mk[..., None]
        return out
    return f


def nailong_nomouth(mouth, scale=1.35):                 # 笑得浑身发抖，脸上却没有嘴
    def f(a):
        mx, my, mw, mh = mouth
        x, y = grid(a)
        h_, s, v = hsv(a)
        ell = (((x - mx) / (mw * scale / 2)) ** 2 + ((y - my) / (mh * scale / 2)) ** 2) < 1
        near = (((x - mx) / (mw * 0.9)) ** 2 + ((y - my) / (mh * 0.75)) ** 2) < 1
        mouthish = near & ((v < 0.6) | (s < 0.4))                # 嘴唇、嘴里、牙：比皮肤暗或者白
        m = Image.fromarray(((ell | mouthish) & (a[..., 3] > 0.5)).astype(np.uint8) * 255, 'L').filter(ImageFilter.MaxFilter(7))
        return inpaint(a, np.asarray(m) > 127, grain=0.006)
    return f


def niulai_noseeyes(a):                                 # 鼻孔的位置，长着一对和上面一样的眼睛
    a = paste(a, (0.285, 0.255, 0.405, 0.325), (0.365, 0.475), 1.1, edge=0.3)
    return paste(a, (0.585, 0.25, 0.705, 0.32), (0.63, 0.475), 1.1, edge=0.3)


def dingdong_bellybeak(a):                               # 肚子上又长了一张鸡嘴
    h_, s, v = hsv(a)
    m = (h_ > 18) & (h_ < 50) & (s > 0.45) & (grid(a)[1] > 0.25) & (grid(a)[1] < 0.45)
    ys, xs = np.where(m)
    H, W = a.shape[:2]
    pad = 4
    b = ((xs.min() - pad) / W, (ys.min() - pad) / H, (xs.max() + pad) / W, (ys.max() + pad) / H)
    beak = feather(np.asarray(Image.fromarray(m.astype(np.uint8) * 255, 'L').filter(ImageFilter.MaxFilter(3))).astype(np.float32) / 255.0, 1)
    return paste(a, b, (0.44, 0.62), 0.95, alpha=beak)


def kangaroo_pouch(a):                                   # 肚子上的育儿袋张着口，里面黑洞洞的，有两个亮点在看你
    h, w = a.shape[:2]
    x, y = grid(a)
    cx, cy, rw, rh = 0.355, 0.685, 0.115, 0.06
    lower = (((x - cx) / rw) ** 2 + ((y - cy) / rh) ** 2) < 1             # 袋口：下半个椭圆减掉上面压下来的一片 = 一道弯弯的口子
    upper = (((x - cx) / (rw * 1.05)) ** 2 + ((y - cy + rh * 0.55) / (rh * 1.1)) ** 2) < 1
    hole = feather((lower & ~upper).astype(np.float32), 1.5)
    depth = np.clip((y - (cy - rh * 0.4)) / (rh * 1.3), 0, 1)              # 口子上沿最黑，往下透出一点肚皮
    out = a.copy()
    dark = np.array([0.06, 0.035, 0.02], np.float32)
    inside = dark + 0.35 * depth[..., None] * a[..., :3] * np.array([0.6, 0.45, 0.2])
    out[..., :3] = a[..., :3] * (1 - hole[..., None]) + inside * hole[..., None]
    lip = feather((upper & ~((((x - cx) / (rw * 0.98)) ** 2 + ((y - cy + rh * 0.62) / (rh * 1.05)) ** 2) < 1) & (y > cy - rh * 0.2) & lower).astype(np.float32), 1.2)
    out[..., :3] = np.clip(out[..., :3] * (1 - lip[..., None] * 0.35), 0, 1)   # 袋口翻边下面的一圈阴影
    for ex in (cx - 0.028, cx + 0.028):
        d = np.sqrt(((x - ex) * w) ** 2 + ((y - cy - rh * 0.25) * h) ** 2)
        glow = np.clip(1 - d / (0.0055 * w), 0, 1) ** 1.5
        out[..., :3] = np.clip(out[..., :3] + glow[..., None] * np.array([1.0, 0.92, 0.6]), 0, 1)
    return out


def dog_extraleg(leg, dx):                               # 两条前腿中间，多了一条一模一样的腿
    def f(a):
        x0, y0, x1, y1 = leg
        x, y = grid(a)
        fade = np.clip((y - y0) / 0.06, 0, 1)                    # 上沿渐隐：腿根藏进胸口
        return paste(a, leg, ((x0 + x1) / 2 + dx, (y0 + y1) / 2), 1.0, under=True, alpha=fade.astype(np.float32))
    return f


def pipa_widegrin(a):                                    # 嘴咧得太开，快到耳朵了
    h, w = a.shape[:2]
    x0, y0, x1, y1 = 0.075, 0.165, 0.2, 0.245
    patch = a[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)].copy()
    im = to_im(patch).resize((int(patch.shape[1] * 1.75), int(patch.shape[0] * 1.1)), Image.LANCZOS)
    p = to_a(im)
    p[..., 3] *= soft_ellipse(im.width, im.height, 0.3)
    layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    layer.paste(to_im(p), (int((x0 + x1) / 2 * w - im.width / 2 + 0.02 * w), int((y0 + y1) / 2 * h - im.height / 2)))
    base = to_im(a)
    base.alpha_composite(layer)
    return to_a(base)


def shanshen_noface(a):                                  # 脸上什么都没有：眼睛、鼻子、嘴都抹平了
    h_, s, v = hsv(a)
    x, y = grid(a)
    skin = (y < 0.13) & (h_ > 10) & (h_ < 40) & (s > 0.2) & (a[..., 3] > 0.8)
    ys, xs = np.where(skin)
    H, W = a.shape[:2]
    top = ys.min()
    x0, x1 = np.percentile(xs, 5), np.percentile(xs, 95)
    fx0, fx1 = x0 + (x1 - x0) * 0.05, x1 - (x1 - x0) * 0.05
    fy0, fy1 = top + (x1 - x0) * 0.26, top + (x1 - x0) * 1.3
    m = (x * W > fx0) & (x * W < fx1) & (y * H > fy0) & (y * H < fy1) & (a[..., 3] > 0.8)
    return inpaint(a, m, iters=300, grain=0.003)


NAILONG = ['nailong_calm', 'nailong', 'nailong_lean', 'nailong_front', 'nailong_head']
SHANSHEN = [f'shanshen_loop/{i:02d}' for i in range(11)]   # 循环 11 帧都要改（只改前 5 帧的话，一迈步就露出原样：玩家反馈 2026-10-13）
SHANSHEN_HEM = {5: 0.41, 6: 0.48, 7: 0.45, 8: 0.45, 9: 0.42, 10: 0.42}   # 迈步各帧衣摆的高度
FEATS = {
    'niulai': [
        ('noseeyes', '鼻孔的位置长着一对眼睛', True, {'niulai': niulai_noseeyes}),
        ('dad', '字幕「妈妈」变成了「爸爸」', True, {'niulai': niulai_dad}),
        ('noears', '两边的耳朵不见了', True, {'niulai': niulai_noears}),
        ('longears', '耳朵变得又长又尖', True, {'niulai': niulai_longears}),
    ],
    'dingdong': [
        ('bellybeak', '肚子上又长了一张嘴', True, {'dingdong': dingdong_bellybeak}),
        ('bluecomb', '红鸡冠变成了蓝的', True, {'dingdong': dingdong_blue}),
        ('nocomb', '头上的鸡冠没了', True, {'dingdong': dingdong_nocomb}),
        ('blackbeak', '橙色的嘴变成了黑的', True, {'dingdong': dingdong_blackbeak}),
    ],
    'kangaroo': [
        ('pouch', '肚子上的袋子张着口，里面有东西在看', True, {'kangaroo': kangaroo_pouch}),
        ('bluenose', '大鼻子变成了蓝的', True, {'kangaroo': kangaroo_nose}),
        ('oneear', '少了一只耳朵', True, {'kangaroo': kangaroo_oneear}),
        ('notail', '尾巴没了', False, {'kangaroo': kangaroo_notail}),
    ],
    'bigdog': [
        ('extraleg', '多了一条前腿', True, {'bigdog_calm': dog_extraleg((0.0, 0.6, 0.2, 0.95), 0.33), 'bigdog': dog_extraleg((0.0, 0.55, 0.26, 0.88), 0.3)}),
        ('pinknose', '黑鼻子变成了粉的', True, {'bigdog_calm': dog_pinknose((0.32, 0.2, 0.62, 0.43)),
                                               'bigdog': dog_pinknose((0.4, 0.23, 0.64, 0.38))}),
    ],
    'maodie': [
        ('slit', '瞳孔竖成了一条缝', True, {'maodie_calm': slit_pupils([(0.13, 0.105, 0.23, 0.165), (0.375, 0.11, 0.485, 0.17)]), 'maodie_close': slit_pupils([(0.22, 0.07, 0.335, 0.13), (0.515, 0.092, 0.64, 0.15)]), 'maodie_hiss2': slit_pupils([(0.16, 0.038, 0.255, 0.078), (0.39, 0.055, 0.488, 0.09)])}),
        ('blacknose', '粉鼻子变成了黑的', True, {'maodie_calm': cat_blacknose((0.2, 0.19, 0.36, 0.26)),
                                                 'maodie_hiss2': cat_blacknose((0.24, 0.09, 0.38, 0.16)),
                                                 'maodie_close': cat_blacknose((0.33, 0.13, 0.48, 0.2))}),
        ('orangepaw', '白爪子变成了橘的', False, {'maodie_calm': cat_orangepaw}),
    ],
    'nailong': [
        ('nomouth', '笑得浑身发抖，脸上却没有嘴', True, {'nailong_calm': nailong_nomouth((0.27, 0.115, 0.1, 0.03), 1.6), 'nailong': nailong_nomouth((0.62, 0.07, 0.17, 0.08)), 'nailong_lean': nailong_nomouth((0.24, 0.24, 0.21, 0.12)), 'nailong_front': nailong_nomouth((0.39, 0.185, 0.2, 0.08)), 'nailong_head': nailong_nomouth((0.43, 0.227, 0.23, 0.1))}),
        ('redhands', '棕色的手脚变成了红的', True, {n: nailong_hands for n in NAILONG}),
        ('nobelly', '肚皮上的白块没了', True, {n: nailong_belly for n in NAILONG}),
    ],
    'pipa': [
        ('widegrin', '嘴咧得快到耳朵了', True, {'pipa': pipa_widegrin}),
        ('blondhair', '黑头发变成了金黄的', True, {'pipa': pipa_hair}),
        ('blackteeth', '白牙变成了黑的', False, {'pipa': pipa_teeth}),
    ],
    'shisan': [
        ('grin', '小嘴咧成了从左脸到右脸的大笑', True, {'shisan': shisan_grin((0.51, 0.6), (0.25, 0.77)), 'shisan_cry': shisan_grin((0.5, 0.61), (0.25, 0.75)), 'shisan_blush': shisan_grin((0.57, 0.595), (0.32, 0.8))}),
        ('hairpeek', '两边的头发里各露出一只眼睛', True, {'shisan': shisan_hairpeek(((0.19, 0.27, 0.42, 0.53), (0.59, 0.29, 0.81, 0.55))), 'shisan_cry': shisan_hairpeek(((0.21, 0.34, 0.43, 0.58), (0.57, 0.34, 0.8, 0.59))), 'shisan_blush': shisan_hairpeek(((0.27, 0.3, 0.48, 0.5), (0.65, 0.31, 0.83, 0.52)))}),
    ],
    'shanshen': [
        ('noface', '脸上什么都没有', True, {n: shanshen_noface for n in SHANSHEN}),
        ('redshirt', '白 T 恤变成了红的', True, {n: shanshen_shirt if i < 5 else shanshen_shirt_step(SHANSHEN_HEM[i]) for i, n in enumerate(SHANSHEN)}),
    ],
}


# 换的是哪一「格」外貌：问话里「外貌」那几个问题按格子问（作者 2026-10-12），假货被问到换过的那一格会承认、装傻或者照原样说
SLOTS = {
    'noseeyes': '鼻子', 'noears': '头上', 'longears': '头上',
    'bellybeak': '身子', 'bluecomb': '头上', 'nocomb': '头上', 'blackbeak': '嘴',
    'pouch': '身子', 'bluenose': '鼻子', 'oneear': '头上', 'notail': '身子',
    'extraleg': '手脚', 'pinknose': '鼻子',
    'slit': '眼睛', 'blacknose': '鼻子', 'orangepaw': '手脚',
    'nomouth': '嘴', 'redhands': '手脚', 'nobelly': '身子',
    'widegrin': '嘴', 'blondhair': '头上', 'blackteeth': '嘴',
    'grin': '嘴', 'hairpeek': '头上',
    'noface': '眼睛', 'redshirt': '颜色',
}


def build(memes):
    for meme in memes:
        for feat, name, _, jobs in FEATS[meme]:
            for img, fn in jobs.items():
                print(save(fn(load(img)), img, feat))


def write_roster():
    """把 FEATS 写进 roster.json 各梗的 swaps；别的脚本写的（14 酱的项链）保留。"""
    roster = json.load(open(ROSTER))
    res = lambda p: 'res://Art/memes/' + p
    for r in roster:
        if r['meme'] not in FEATS:
            continue
        mine = {f[0] for f in FEATS[r['meme']]}
        swaps = [x for x in r.get('swaps', []) if x['id'] not in mine]
        for feat, name, obvious, jobs in FEATS[r['meme']]:
            m = {}
            for img in jobs:
                if '/' in img:
                    folder, f = img.split('/')
                    m[res(img + '.png')] = res(f'swap/{folder}_{feat}/{f}.png')
                else:
                    m[res(img + '.png')] = res(f'swap/{img}_{feat}.png')
            sw = {'id': feat, 'name': name, 'obvious': obvious, 'map': m}
            if feat in SLOTS:
                sw['slot'] = SLOTS[feat]
            swaps.append(sw)
        r['swaps'] = swaps
    json.dump(roster, open(ROSTER, 'w'), ensure_ascii=False, indent=1)
    print('roster.json 已写入 swaps')


if __name__ == '__main__':
    args = sys.argv[1:]
    if args == ['--roster']:
        write_roster()
    else:
        build(args or list(FEATS))
