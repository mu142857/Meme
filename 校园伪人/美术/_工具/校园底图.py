"""校园版的整页底图（作者 2026-10-23：「那个紫色的背景是不是用过太多次了？」——前作每个弹窗、字卡都是同一块深紫）。
三张成套，都是 480×270、像素画（游戏里 NEAREST 放大），同一块木框、同一套颗粒，一看是一个系列：
  bg_blackboard.png  黑板：字卡（快讯、来电、看看错在哪、考评、辞退）、排行榜
  bg_desk.png        教室木桌：成绩单、小卖部、仪器页、请假条特写
  bg_cork.png        公告栏软木板：老员工的便利贴、校长通知、成就页（光荣榜）；四角钉着图钉，中间不放东西（成就页满屏是字）
规则（meme/美术 的像素规则）：直角、不描黑边（边缘同色系深一档）、大面切成低多边形切面、稀疏单像素颗粒。
中间要放字和纸：花样都往四周推，中间只留很淡的切面和颗粒。重跑会覆盖这三张（只有它们），前作的图不动。
跑法：python3 校园伪人/美术/_工具/校园底图.py
"""
import os
import random

from PIL import Image, ImageDraw

W, H = 480, 270
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'campus', 'Art', 'bg')

# 木框（三张共用）：浅木、面、背光
WOOD_HI = (150, 112, 78)
WOOD = (128, 92, 62)
WOOD_LO = (104, 72, 50)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def facets(img, base, rng, cell=18, spread=0.05, center_calm=0.5):
    """低多边形切面：一格一格斜切成两个三角，各自亮暗一点。离中心越近起伏越小（中间放字）。"""
    d = ImageDraw.Draw(img)
    for y in range(0, H + cell, cell):
        for x in range(0, W + cell, cell):
            dx = abs(x - W / 2) / (W / 2)
            dy = abs(y - H / 2) / (H / 2)
            k = center_calm + (1 - center_calm) * min(1.0, max(dx, dy))
            for tri in ([(x, y), (x + cell, y), (x, y + cell)], [(x + cell, y), (x + cell, y + cell), (x, y + cell)]):
                d.polygon(tri, fill=shade(base, 1 + rng.uniform(-spread, spread) * k))


def grain(img, colors, n, rng, margin=0):
    px = img.load()
    for _ in range(n):
        x = rng.randrange(margin, W - margin)
        y = rng.randrange(margin, H - margin)
        px[x, y] = rng.choice(colors)


def frame(img, t=6, bottom=None):
    """木框：上左受光一档、下右背光一档（倒角），框面上几道木纹。"""
    d = ImageDraw.Draw(img)
    bottom = bottom or t
    d.rectangle([0, 0, W - 1, t - 1], fill=WOOD)
    d.rectangle([0, H - bottom, W - 1, H - 1], fill=WOOD)
    d.rectangle([0, 0, t - 1, H - 1], fill=WOOD)
    d.rectangle([W - t, 0, W - 1, H - 1], fill=WOOD)
    d.rectangle([0, 0, W - 1, 1], fill=WOOD_HI)
    d.rectangle([0, 0, 1, H - 1], fill=WOOD_HI)
    d.rectangle([0, H - 2, W - 1, H - 1], fill=WOOD_LO)
    d.rectangle([W - 2, 0, W - 1, H - 1], fill=WOOD_LO)
    d.rectangle([t, t, W - t - 1, t], fill=WOOD_LO)              # 框里沿：背光一像素（框比板子高）
    d.rectangle([t, t, t, H - bottom - 1], fill=WOOD_LO)
    rng = random.Random(7)
    for _ in range(40):                                          # 框上的木纹
        x = rng.randrange(8, W - 30)
        y = rng.choice([rng.randrange(2, t - 1), rng.randrange(H - bottom + 1, H - 2)])
        d.line([x, y, x + rng.randrange(8, 26), y], fill=shade(WOOD, 0.92))


def blackboard():
    rng = random.Random(1)
    base = (38, 66, 52)
    img = Image.new('RGB', (W, H), base)
    facets(img, base, rng, spread=0.06)
    d = ImageDraw.Draw(img, 'RGBA')
    for _ in range(9):                                           # 擦过的粉笔灰：一道道横着的浅痕，避开中间
        y = rng.choice([rng.randrange(14, 70), rng.randrange(196, 244)])
        x = rng.randrange(10, W - 140)
        w = rng.randrange(60, 140)
        for k in range(rng.randrange(3, 7)):
            d.rectangle([x + k * 3, y + k * 2, x + w - k * 5, y + k * 2 + 1], fill=(200, 222, 208, 14))
    grain(img, [(70, 100, 84), (62, 92, 76), (88, 118, 100)], 520, rng, margin=6)
    frame(img, t=6, bottom=14)
    d = ImageDraw.Draw(img)
    d.rectangle([6, H - 14, W - 7, H - 12], fill=WOOD_HI)        # 粉笔槽：沿口受光
    d.rectangle([40, H - 11, 58, H - 9], fill=(236, 236, 226))   # 一截白粉笔
    d.rectangle([40, H - 9, 58, H - 9], fill=(206, 206, 196))
    d.rectangle([66, H - 11, 76, H - 9], fill=(232, 150, 150))   # 一截红粉笔
    d.rectangle([W - 70, H - 13, W - 40, H - 8], fill=(70, 74, 92))   # 板擦：毡面冷灰、上面一条木背
    d.rectangle([W - 70, H - 13, W - 40, H - 12], fill=(150, 112, 78))
    return img


def desk():
    rng = random.Random(2)
    img = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(img)
    y = 0
    planks = [(66, 46, 34), (72, 50, 37), (62, 43, 32), (70, 49, 36), (64, 45, 33), (74, 52, 38)]
    i = 0
    while y < H:                                                 # 横着的木板，一块一块颜色差一点
        h = rng.randrange(40, 56)
        c = planks[i % len(planks)]
        d.rectangle([0, y, W, y + h], fill=c)
        for _ in range(int(h * 0.9)):                            # 木纹：长短不一的横线，深一档
            gy = y + rng.randrange(2, h - 1)
            gx = rng.randrange(-40, W)
            d.line([gx, gy, gx + rng.randrange(30, 140), gy], fill=shade(c, rng.choice([0.9, 0.93, 1.06])))
        if rng.random() < 0.7:                                   # 木节
            kx, ky = rng.randrange(30, W - 30), y + rng.randrange(8, max(9, h - 8))
            for r, k in ((7, 0.86), (4, 0.78), (2, 0.7)):
                d.rectangle([kx - r * 2, ky - r // 2, kx + r * 2, ky + r // 2], fill=shade(c, k))
        d.line([0, y, W, y], fill=shade(c, 0.78))                # 板缝：深一档
        d.line([0, y + 1, W, y + 1], fill=shade(c, 1.1))         # 缝下沿受光
        y += h
        i += 1
    d2 = ImageDraw.Draw(img, 'RGBA')
    cx, cy = 412, 58                                             # 一圈杯印（方的，像素风不画圆）
    d2.rectangle([cx - 16, cy - 12, cx + 16, cy + 12], outline=(40, 26, 20, 50), width=2)
    for x in range(20, 120, 4):                                  # 左下角一道铅笔划痕
        d2.point((x, 236 + (x // 12) % 3), fill=(150, 150, 160, 60))
    grain(img, [(84, 60, 44), (56, 38, 28), (90, 66, 48)], 360, rng)
    return img


def cork():
    rng = random.Random(3)
    base = (82, 58, 42)                                          # 压暗一档：成就页灰字（没拿到的）在手机上也看得清
    img = Image.new('RGB', (W, H), base)
    facets(img, base, rng, spread=0.05)
    grain(img, [(98, 70, 50), (70, 50, 36), (104, 76, 54), (64, 46, 32)], 4200, rng, margin=8)
    frame(img, t=8)
    d = ImageDraw.Draw(img)
    for x, y, c in ((14, 14, (206, 64, 70)), (465, 14, (80, 120, 196)), (14, 255, (236, 196, 80)), (465, 255, (86, 160, 104))):   # 图钉只钉在四个角（满屏是字的页面不能压字）
        d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=c)        # 图钉：钉帽面 + 左上一点高光 + 右下深一档
        d.point((x - 1, y - 1), fill=shade(c, 1.3))
        d.line([x - 2, y + 2, x + 2, y + 2], fill=shade(c, 0.7))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in (('bg_blackboard.png', blackboard), ('bg_desk.png', desk), ('bg_cork.png', cork)):
        fn().save(os.path.join(OUT, name))
        print('写好', name)


if __name__ == '__main__':
    main()
