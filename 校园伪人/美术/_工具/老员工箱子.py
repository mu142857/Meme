"""老员工留下的箱子（2.0，玩家「爱玩各种游戏的肉包」的建议）：挂在第二页洞洞板右边、放大镜旁边的小木箱。

输出到 campus/Art/room/（新文件）：
  old_box.png       合着的（今天还没打开）
  old_box_open.png  打开过的（盖子掀起一道缝、搭扣耷拉下来、露出一角纸）
两张都是 40×44，放在 (184, 127)：提手挂在洞洞板 (203, 129) 那个孔的挂钩上，箱子占 x 186～220、y 141～167，
不碰放大镜（x ≤ 178）、洞洞板右沿（224）和下面的传送抽屉（y ≥ 186）。
正面平视、挂在墙上（像素美术规则：东西要么立在搁板上、要么挂在墙上）。颜色和 门卫室换皮.py 的钥匙板、广播喇叭一套：
旧木头 + 梅子色边、细纹理、光从上面来；不画字（「老员工」三个字在 Godot 里写，Scenes/page_instruments.gd）。
可以重跑。
"""
import random
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "campus" / "Art" / "room"
OUT.mkdir(parents=True, exist_ok=True)

PLUM_D = (74, 58, 74, 255)
SHADOW = (46, 34, 56, 48)
WOOD = (150, 112, 86, 255)
WOOD_L = (170, 130, 100, 255)        # 盖子（朝上，亮一档）
WOOD_H = (188, 148, 114, 255)        # 盖子上沿受光
WOOD_D = (132, 96, 76, 255)          # 右边背光
SEAM = (112, 80, 68, 255)
INSIDE = (66, 50, 66, 255)           # 掀开的缝里
METAL = (150, 146, 140, 255)
METAL_L = (182, 178, 170, 255)
HOOK = (90, 86, 96, 255)
BRASS = (196, 184, 120, 255)
BRASS_D = (160, 146, 92, 255)
TAPE = (226, 222, 210, 255)
TAPE_S = (196, 194, 184, 255)
PAPER = (236, 232, 214, 255)
W, H = 40, 44
X0, X1 = 2, 36                        # 箱子左右（不含）
LID0, SEAM_Y, BOT = 14, 20, 40        # 盖子上沿、盖子和箱身的缝、箱底（不含）


def rect(im, x, y, w, h, c):
    for i in range(x, x + w):
        for j in range(y, y + h):
            if 0 <= i < im.width and 0 <= j < im.height:
                im.putpixel((i, j), c)


def frame(im, x, y, w, h, c):
    rect(im, x, y, w, 1, c)
    rect(im, x, y + h - 1, w, 1, c)
    rect(im, x, y, 1, h, c)
    rect(im, x + w - 1, y, 1, h, c)


def line(im, a, b, c):
    (x0, y0), (x1, y1) = a, b
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        im.putpixel((x0, y0), c)
        if (x0, y0) == (x1, y1):
            return
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def grain(im, rnd, x, y, w, h, amt=4, p=0.3):
    for i in range(x, x + w):
        for j in range(y, y + h):
            if rnd.random() < p:
                c = im.getpixel((i, j))
                if c[3] == 255:
                    d = rnd.randint(-amt, amt)
                    im.putpixel((i, j), tuple(max(0, min(255, v + d)) for v in c[:3]) + (255,))


def box(opened):
    rnd = random.Random(2026)               # 两张图纹理一样，只有开没开不一样
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lid0 = LID0 - (2 if opened else 0)       # 掀开：盖子抬起来，露出一道缝
    rect(im, X0 + 2, LID0 + 2, X1 - X0, BOT - LID0, SHADOW)            # 墙上的淡影（右下）
    # 箱身：三块横木板，缝在 26、33；右边三列背光
    rect(im, X0, SEAM_Y, X1 - X0, BOT - SEAM_Y, WOOD)
    rect(im, X1 - 3, SEAM_Y, 3, BOT - SEAM_Y, WOOD_D)
    for y in (27, 34):
        rect(im, X0 + 1, y, X1 - X0 - 2, 1, SEAM)
    rect(im, X0, BOT - 1, X1 - X0, 1, WOOD_D)                           # 底边背光
    # 盖子
    rect(im, X0, lid0, X1 - X0, SEAM_Y - LID0, WOOD_L)
    rect(im, X0, lid0, X1 - X0, 1, WOOD_H)
    rect(im, X1 - 3, lid0 + 1, 3, SEAM_Y - LID0 - 1, WOOD)
    if opened:
        rect(im, X0 + 1, lid0 + SEAM_Y - LID0, X1 - X0 - 2, 2, INSIDE)    # 缝里是暗的
        rect(im, 25, SEAM_Y - 2, 5, 2, PAPER)                           # 露出一角纸（便利贴、请假条）
        rect(im, 25, SEAM_Y - 1, 1, 1, TAPE_S)
    else:
        rect(im, X0, SEAM_Y - 1, X1 - X0, 1, SEAM)
    frame(im, X0, lid0, X1 - X0, BOT - lid0, PLUM_D)
    # 四个角的铁包角
    for (x, y, dx, dy) in ((X0, lid0, 1, 1), (X1 - 1, lid0, -1, 1), (X0, BOT - 1, 1, -1), (X1 - 1, BOT - 1, -1, -1)):
        for k in range(3):
            im.putpixel((x + dx * k, y), METAL)
            im.putpixel((x, y + dy * k), METAL)
        im.putpixel((x + dx, y + dy), METAL_L if dy > 0 else METAL)
    # 胶带标签（字在 Godot 里写，Label 放在箱子图里的 (9, 25)）
    rect(im, 8, 25, 22, 8, TAPE)
    rect(im, 8, 32, 22, 1, TAPE_S)
    rect(im, 8, 25, 1, 8, TAPE_S)
    # 铜搭扣：合着时搭在缝上；打开过的耷拉下来
    if opened:
        rect(im, 17, SEAM_Y + 1, 4, 4, BRASS)
        rect(im, 17, SEAM_Y + 4, 4, 1, BRASS_D)
        rect(im, 18, SEAM_Y + 2, 2, 1, BRASS_D)
    else:
        rect(im, 17, SEAM_Y - 3, 4, 6, BRASS)
        rect(im, 17, SEAM_Y + 2, 4, 1, BRASS_D)
        rect(im, 18, SEAM_Y, 2, 1, BRASS_D)
    # 提手：两头钉在盖子两侧，铁丝拉到挂钩上
    hx = 19
    for side, ex in ((-1, X0 + 3), (1, X1 - 4)):
        line(im, (ex, lid0), (hx + (0 if side < 0 else 1), 3), METAL)
        im.putpixel((ex, lid0 + 1), METAL_L)
    rect(im, hx, 3, 2, 1, METAL_L)
    # 挂钩：钩身从孔里伸出来，钩尖翘在提手前面
    rect(im, 18, 0, 2, 3, HOOK)
    im.putpixel((21, 2), HOOK)
    im.putpixel((21, 1), (120, 116, 124, 255))
    grain(im, rnd, X0 + 1, lid0 + 1, X1 - X0 - 2, BOT - lid0 - 2, 4, 0.3)
    return im


if __name__ == "__main__":
    box(False).save(OUT / "old_box.png")
    box(True).save(OUT / "old_box_open.png")
    print("写好了", OUT / "old_box.png", OUT / "old_box_open.png")
