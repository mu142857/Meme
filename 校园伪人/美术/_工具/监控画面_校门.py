"""校园版监控画面：校门口。代替热梗伪人的单元走廊（美术/_工具/监控画面.py）。

摄像头装在校门里面、对着门外：同学从门外走进来，站在两台刷卡闸机中间、离镜头很近。
远处是马路和对面的楼，中间是校门（两根门柱、横梁上的校名牌「木城一中」、半关着的伸缩门），
右边是门卫室亮着灯的窗。晚上，门梁下两盏灯照着地面。
和走廊一样是「摄像头拍到的真实画面」：按 2 倍分辨率画（484×424），再模糊、加噪点，
Godot 里缩到 242×212，上面再盖老电视滤镜。来访者的脚还是踩在 FLOOR_Y（2 倍图上 372）附近。

游戏里还按单元换背景，先把六个单元都写成同一张校门（文件名沿用 feed_corridor_A～F.png）。
用法：python3 监控画面_校门.py
"""
import os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../campus/Art/feed"))
FONT = '/System/Library/Fonts/STHeiti Medium.ttc'
W, H = 484, 424
HZ = 196                     # 地平线（镜头的眼睛高度）
VX = 242                     # 消失点 x


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def render():
    random.seed(7); np.random.seed(7)
    im = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(im)

    # 夜空：上暗下亮一点（城市的光）
    for y in range(0, HZ + 10):
        d.line([(0, y), (W, y)], fill=lerp((22, 26, 34), (58, 60, 66), y / (HZ + 10)))

    # 马路对面的楼：几块剪影，零星亮着的窗
    rnd = random.Random(5)
    x = -10
    while x < W:
        bw = rnd.randint(46, 90); top = rnd.randint(104, 150)
        col = (34 + rnd.randint(0, 8), 36 + rnd.randint(0, 8), 42 + rnd.randint(0, 8))
        d.rectangle([x, top, x + bw, HZ + 8], fill=col)
        for wy in range(top + 8, HZ, 12):
            for wx in range(x + 6, x + bw - 6, 11):
                if rnd.random() < 0.28:
                    d.rectangle([wx, wy, wx + 5, wy + 6], fill=(196, 176, 120) if rnd.random() < 0.8 else (150, 180, 200))
        x += bw + rnd.randint(2, 10)

    # 路灯：马路边两根
    for lx in (120, 372):
        d.line([(lx, 118), (lx, HZ + 14)], fill=(70, 72, 76), width=2)
        d.line([(lx, 118), (lx + 12, 114)], fill=(70, 72, 76), width=2)
        d.ellipse([lx + 8, 110, lx + 20, 118], fill=(240, 220, 170))

    # 马路、路沿
    d.rectangle([0, HZ + 8, W, 230], fill=(62, 64, 66))
    for k in range(0, W, 34):
        d.line([(k, 219), (k + 16, 219)], fill=(170, 168, 150), width=2)
    d.rectangle([0, 230, W, 238], fill=(116, 116, 110))

    # 门外和门里的地面：方砖，竖缝从消失点放出去，横缝越近越疏
    d.rectangle([0, 238, W, H], fill=(98, 100, 96))
    for k in range(-14, 15):
        x0 = VX + k * 30
        d.line([(VX + (x0 - VX) * 0.15, 238), (VX + (x0 - VX) * 2.6, H)], fill=(84, 86, 82), width=2)
    y = 238.0; step = 7.0
    while y < H:
        d.line([(0, y), (W, y)], fill=(84, 86, 82), width=2)
        y += step; step *= 1.28

    # 门柱和横梁
    pillar, side, beam = (176, 172, 162), (140, 136, 128), (160, 156, 146)
    for (x0, x1, sx) in ((30, 78, 78), (406, 454, 406)):
        d.rectangle([x0, 36, x1, 304], fill=pillar)
        d.rectangle([sx - 6 if sx == 78 else sx, 36, sx if sx == 78 else sx + 6, 304], fill=side)
        for ty in range(52, 300, 22):          # 贴面砖的缝
            d.line([(x0, ty), (x1, ty)], fill=(158, 154, 146), width=1)
    d.rectangle([22, 28, 462, 88], fill=beam)
    d.rectangle([22, 82, 462, 90], fill=(120, 116, 108))
    # 校名牌：深红底、金字
    d.rectangle([150, 38, 334, 80], fill=(118, 34, 30))
    d.rectangle([150, 38, 334, 80], outline=(196, 160, 84), width=2)
    f = ImageFont.truetype(FONT, 30)
    d.text((242, 59), "木城一中", font=f, fill=(226, 190, 104), anchor='mm')
    # 门梁下两盏灯
    for lx in (120, 364):
        d.rectangle([lx - 10, 90, lx + 10, 96], fill=(236, 232, 210))

    # 伸缩门：从左门柱伸出来，关了一半，留出中间走人
    gy0, gy1 = 258, 302
    d.line([(78, gy0), (196, gy0)], fill=(160, 164, 168), width=2)
    d.line([(78, gy1), (196, gy1)], fill=(120, 124, 128), width=3)
    for k in range(78, 196, 10):
        d.line([(k, gy0), (k + 10, gy1)], fill=(150, 154, 158), width=2)
        d.line([(k + 10, gy0), (k, gy1)], fill=(150, 154, 158), width=2)
    d.rectangle([192, 248, 212, 304], fill=(112, 116, 122))       # 门头
    d.rectangle([197, 254, 207, 262], fill=(60, 64, 70))
    d.rectangle([200, 256, 204, 259], fill=(230, 80, 70))         # 红灯：门关着

    # 门卫室：右边，离镜头近一点，窗里亮着灯
    d.rectangle([352, 176, 484, 342], fill=(150, 148, 138))
    d.rectangle([352, 168, 484, 180], fill=(110, 108, 100))
    d.rectangle([370, 206, 470, 268], fill=(206, 194, 140))
    for by in range(210, 266, 6):                                 # 百叶窗
        d.line([(370, by), (470, by)], fill=(176, 164, 116), width=1)
    d.rectangle([370, 206, 470, 268], outline=(96, 94, 88), width=3)
    d.rectangle([382, 186, 452, 200], fill=(54, 84, 132))
    fs = ImageFont.truetype(FONT, 12)
    d.text((417, 193), "门卫室", font=fs, fill=(230, 236, 240), anchor='mm')

    # 刷卡闸机：两台，同学站在中间
    for (x0, x1) in ((136, 192), (292, 348)):
        d.rectangle([x0, 286, x1, 346], fill=(124, 130, 134))      # 正面
        d.polygon([(x0, 286), (x1, 286), (x1 - 6, 276), (x0 + 6, 276)], fill=(168, 174, 178))   # 顶面
        d.rectangle([x0 + 8, 292, x1 - 8, 302], fill=(40, 46, 48))  # 指示屏
        d.polygon([(x0 + 20, 297), (x0 + 30, 293), (x0 + 30, 301)] if x0 > 200 else
                  [(x1 - 20, 297), (x1 - 30, 293), (x1 - 30, 301)], fill=(110, 220, 140))   # 绿箭头指向通道
        d.rectangle([(x0 + x1) // 2 - 7, 278, (x0 + x1) // 2 + 7, 284], fill=(70, 90, 110))   # 刷卡区
        d.rectangle([x0, 340, x1, 346], fill=(90, 94, 98))

    # 左边一棵树，压在门柱前面
    for (cx, cy, r) in ((10, 150, 44), (40, 112, 36), (-6, 210, 40), (50, 180, 30)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(36, 50, 40))
    d.rectangle([14, 200, 22, 330], fill=(48, 40, 34))

    # 光：中间亮、四边暗；门梁下的灯在地上照出一摊
    arr = np.asarray(im).astype(float)
    yy, xx = np.mgrid[0:H, 0:W]
    fall = 1.0 - 0.5 * (((xx - W / 2) / (W / 2)) ** 2 * 0.7 + ((yy - H * 0.45) / (H * 0.7)) ** 2)
    arr *= np.clip(fall, 0.35, 1.05)[..., None]
    pool = np.exp(-(((xx - W / 2) / 170) ** 2 + ((yy - 366) / 56) ** 2))
    arr += pool[..., None] * np.array([26, 26, 20])
    for lx in (120, 364):                                         # 灯本身的光晕
        glow = np.exp(-(((xx - lx) / 26) ** 2 + ((yy - 96) / 14) ** 2))
        arr += glow[..., None] * np.array([60, 58, 46])
    im = Image.fromarray(np.clip(arr, 0, 255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.6))
    arr = np.asarray(im).astype(float) + np.random.normal(0, 5, (H, W, 1))
    return Image.fromarray(np.clip(arr, 0, 255).astype('uint8'))


if __name__ == "__main__":
    img = render()
    for u in "ABCDEF":
        p = os.path.join(OUT, "feed_corridor_%s.png" % u)
        img.save(p)
        print("写好", p)
