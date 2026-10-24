"""门卫室换皮（2026-10-23）：两页的墙和装饰换成学校门卫室，只画图，不动布局。

输出到 campus/Art/room/（新文件，不覆盖热梗伪人的图）：
  wall_page2.png   第二页的墙：上半截刷白、下半截绿墙裙（替换 Art/wall/wall_page2.png 的引用）
  slip_timetable.png / slip_duty.png   夹子条第 2、3 张纸：课程表、值班表（和原来的纸一样 40×50）
  sign_no_entry.png   「禁止外来人员入内」搪瓷牌（字由 Scenes/room_decor.gd 用 Label 写）
  key_board.png    挂钥匙的木板
  visitor_log.png  挂在钉子上的「来访登记」本
  horn.png         广播喇叭（方木箱音箱）
  slogan.png       第一页监控屏上沿的红纸标语「安全第一」
  mug.png          搪瓷杯（第一页，压在主机右下角）
  duty_sheet.png   第一页贴在主机左边的值班表
  tape_label.png   第一页监控屏上沿的美纹纸标签
  badge.png        校徽贴纸
颜色守像素美术规则：直角、旧卡其 + 梅子描边、细纹理；不画字（字在 Godot 里写，清楚）。
可以重跑。
"""
import random
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "campus" / "Art" / "room"
OUT.mkdir(parents=True, exist_ok=True)
rnd = random.Random(67)

PLUM = (106, 86, 104, 255)       # 梅子描边
PLUM_D = (74, 58, 74, 255)
PAPER = (230, 228, 216, 255)
PAPER_S = (196, 194, 184, 255)
INK = (120, 118, 128, 255)
SHADOW = (46, 34, 56, 48)


def img(w, h, c=(0, 0, 0, 0)):
    return Image.new("RGBA", (w, h), c)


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


def jitter(c, amt):
    d = rnd.randint(-amt, amt)
    return tuple(max(0, min(255, v + d)) for v in c[:3]) + (c[3],)


def grain(im, x, y, w, h, amt=4, p=0.35):
    """细纹理：在已有颜色上点一些明暗相差几级的像素。"""
    for i in range(x, x + w):
        for j in range(y, y + h):
            if rnd.random() < p:
                c = im.getpixel((i, j))
                if c[3]:
                    im.putpixel((i, j), jitter(c, amt))


# ---- 第二页的墙：上白下绿 ----
def wall():
    w, h = 480, 270
    im = img(w, h)
    top = (150, 156, 150, 255)         # 白灰墙（夜里压暗以后是冷灰）
    green = (62, 98, 78, 255)          # 墙裙绿漆
    line = (40, 70, 54, 255)
    split = 150
    rect(im, 0, 0, w, split, top)
    rect(im, 0, split, w, h - split, green)
    rect(im, 0, split - 1, w, 1, (128, 134, 128, 255))   # 刷白的下沿发灰
    rect(im, 0, split, w, 2, line)                         # 墙裙上沿的深绿线
    grain(im, 0, 0, w, split - 1, 3, 0.45)
    grain(im, 0, split + 2, w, h - split - 2, 4, 0.45)
    # 绿漆竖向刷痕
    for _ in range(140):
        x = rnd.randrange(w)
        y = rnd.randrange(split + 3, h - 6)
        for j in range(rnd.randint(3, 9)):
            if y + j < h:
                im.putpixel((x, y + j), jitter((70, 106, 86, 255), 2))
    # 白墙上的几块旧水渍、蹭黑
    for _ in range(9):
        cx, cy = rnd.randrange(w), rnd.randrange(4, split - 8)
        for _ in range(28):
            x, y = cx + rnd.randint(-6, 6), cy + rnd.randint(-3, 3)
            if 0 <= x < w and 0 <= y < split - 1:
                im.putpixel((x, y), jitter((138, 142, 136, 255), 2))
    # 墙裙上被凳子磕掉漆的几处
    for _ in range(6):
        x, y = rnd.randrange(w - 4), rnd.randrange(split + 6, h - 4)
        rect(im, x, y, rnd.randint(2, 4), rnd.randint(1, 2), (120, 126, 118, 255))
    im.save(OUT / "wall_page2.png")


# ---- 夹子条上的两张纸（40×50，和 prop_paper_slip 同一个外形） ----
def slip_base():
    src = Image.open(OUT.parents[0] / "boards" / "prop_paper_slip.png").convert("RGBA")
    im = src.copy()
    # 抹掉原来的横线，留纸、阴影和描边
    for i in range(im.width):
        for j in range(im.height):
            c = im.getpixel((i, j))
            if c[3] == 255 and c[:3] in ((186, 184, 174), (196, 194, 184), (212, 210, 198)) and 3 < i < 36 and 10 < j < 46:
                im.putpixel((i, j), PAPER)
    return im


def timetable():
    im = slip_base()
    # 表头一条绿、下面 5 列 × 6 行的格子，几格填了色块当课
    rect(im, 4, 9, 32, 5, (90, 130, 104, 255))
    x0, y0, cw, ch = 5, 16, 5, 5
    for c in range(6):
        rect(im, x0 + c * cw, y0, 1, ch * 6 + 1, PAPER_S)
    for r in range(7):
        rect(im, x0, y0 + r * ch, 26, 1, PAPER_S)
    colors = [(206, 160, 150, 255), (150, 176, 204, 255), (196, 196, 150, 255), (164, 196, 170, 255)]
    for r in range(6):
        for c in range(1, 6):
            if rnd.random() < 0.6:
                rect(im, x0 + c * cw + 1, y0 + r * ch + 2, 3, 2, rnd.choice(colors))
    im.save(OUT / "slip_timetable.png")


def duty():
    im = slip_base()
    rect(im, 4, 9, 32, 5, (196, 92, 84, 255))       # 红表头
    for r in range(7):
        y = 17 + r * 4
        rect(im, 4, y, 6, 2, INK)                   # 星期
        rect(im, 13, y, rnd.randint(10, 18), 2, (150, 148, 156, 255))   # 名字
        if r == 3:
            rect(im, 31, y - 1, 4, 4, (196, 92, 84, 255))   # 今天打了个红勾
    rect(im, 24, 44, 11, 1, (196, 92, 84, 200))
    im.save(OUT / "slip_duty.png")


# ---- 墙上的东西 ----
def sign():
    w, h = 104, 20
    im = img(w, h + 2)
    rect(im, 2, 2, w - 2, h, SHADOW)
    rect(im, 0, 0, w - 2, h, (226, 222, 210, 255))
    frame(im, 0, 0, w - 2, h, PLUM)
    frame(im, 2, 2, w - 6, h - 4, (190, 70, 64, 255))     # 红边
    grain(im, 1, 1, w - 4, h - 2, 3, 0.3)
    for x in (4, w - 7):                                   # 两颗铆钉
        rect(im, x, 4, 1, 1, (150, 146, 140, 255))
        rect(im, x, h - 5, 1, 1, (150, 146, 140, 255))
    im.save(OUT / "sign_no_entry.png")


def key_board():
    w, h = 46, 34
    im = img(w + 2, h + 2)
    rect(im, 2, 2, w, h, SHADOW)
    rect(im, 0, 0, w, h, (150, 112, 86, 255))
    frame(im, 0, 0, w, h, PLUM_D)
    for j in range(2, h - 2, 3):                           # 木纹
        for i in range(1, w - 1):
            if rnd.random() < 0.5:
                im.putpixel((i, j), (138, 102, 78, 255))
    rect(im, 3, 3, w - 6, 6, (226, 222, 210, 255))         # 顶上贴的白条（字在 Godot 里写）
    frame(im, 3, 3, w - 6, 6, (186, 184, 174, 255))
    tags = [(196, 92, 84), (90, 130, 104), (200, 176, 90), (110, 140, 190), (196, 92, 84), (226, 222, 210)]
    for k in range(6):
        x = 5 + (k % 3) * 14
        y = 12 + (k // 3) * 11
        rect(im, x + 2, y, 2, 2, (90, 86, 96, 255))        # 钩子
        if k == 4:
            continue                                       # 空一个钩子：钥匙被借走了
        rect(im, x + 2, y + 2, 1, 4, (196, 184, 120, 255))  # 钥匙
        rect(im, x + 1, y + 2, 3, 2, (210, 196, 130, 255))
        rect(im, x + 4, y + 4, 4, 3, tags[k] + (255,))     # 号码牌
        frame(im, x + 4, y + 4, 4, 3, PLUM_D)
    im.save(OUT / "key_board.png")


def visitor_log():
    w, h = 30, 40
    im = img(w + 2, h + 6)
    rect(im, 14, 0, 2, 2, (90, 86, 96, 255))               # 钉子
    rect(im, 11, 2, 1, 4, (90, 86, 96, 255))                # 挂绳
    rect(im, 18, 2, 1, 4, (90, 86, 96, 255))
    rect(im, 2, 8, w, h - 2, SHADOW)
    rect(im, 0, 6, w, h - 2, (70, 92, 130, 255))           # 蓝色硬皮
    frame(im, 0, 6, w, h - 2, PLUM_D)
    rect(im, 3, 9, w - 6, h - 8, (226, 222, 210, 255))     # 翻开的那页
    frame(im, 3, 9, w - 6, h - 8, (186, 184, 174, 255))
    rect(im, 4, 10, w - 8, 6, (196, 92, 84, 255))           # 红抬头（字在 Godot 里写）
    for r in range(6):
        y = 19 + r * 4
        rect(im, 4, y + 2, w - 8, 1, (196, 194, 184, 255))
        if r < 4:
            rect(im, 5, y, rnd.randint(6, 10), 2, INK)
            rect(im, 17, y, rnd.randint(4, 7), 2, (150, 148, 156, 255))
    rect(im, w - 6, 8, 2, h - 6, (40, 40, 52, 255))        # 夹在本子里的圆珠笔
    rect(im, w - 6, 8, 2, 2, (190, 70, 64, 255))
    im.save(OUT / "visitor_log.png")


def horn():
    """广播喇叭：学校教室、门卫室墙角那种方木箱音箱，前面一块布网。"""
    w, h = 24, 22
    im = img(w + 2, h + 4)
    rect(im, 10, 0, 4, 3, (90, 86, 96, 255))                # 挂架
    rect(im, 2, 5, w, h - 2, SHADOW)
    rect(im, 0, 3, w, h - 2, (150, 112, 86, 255))           # 木箱
    frame(im, 0, 3, w, h - 2, PLUM_D)
    rect(im, 2, 5, w - 4, h - 8, (110, 104, 92, 255))       # 布网
    for j in range(6, 3 + h - 5, 2):
        rect(im, 2, j, w - 4, 1, (96, 90, 80, 255))
    rect(im, 3, h - 2, 3, 1, (196, 92, 84, 255))            # 小红灯
    rect(im, w - 7, h - 2, 4, 1, (226, 222, 210, 255))      # 铭牌
    rect(im, w - 2, h, 1, 4, (60, 58, 66, 255))             # 电线
    grain(im, 0, 3, w, h - 2, 3, 0.3)
    im.save(OUT / "horn.png")


def slogan():
    """第一页监控屏上沿贴的红纸标语（字由 Godot 写）。"""
    w, h = 64, 9
    im = img(w, h)
    rect(im, 0, 0, w, h, (178, 60, 56, 255))
    frame(im, 0, 0, w, h, (138, 44, 44, 255))
    grain(im, 1, 1, w - 2, h - 2, 4, 0.35)
    for x in (1, w - 2):
        rect(im, x, 1, 1, 1, (236, 200, 120, 255))
    im.save(OUT / "slogan.png")


def mug():
    w, h = 24, 30
    im = img(w, h)
    white, white_d = (222, 224, 218, 255), (186, 190, 186, 255)
    blue = (66, 96, 150, 255)
    rect(im, 2, 2, 17, h - 2, white)
    rect(im, 14, 2, 5, h - 2, white_d)                      # 右边背光
    rect(im, 2, 2, 17, 2, blue)                             # 蓝口沿
    frame(im, 1, 1, 19, h - 1, PLUM)
    rect(im, 19, 7, 4, 1, PLUM)                             # 把手
    rect(im, 22, 7, 1, 9, PLUM)
    rect(im, 19, 15, 4, 1, PLUM)
    rect(im, 20, 8, 2, 7, white_d)
    rect(im, 5, 10, 9, 7, (190, 70, 64, 255))               # 红字的位置（「先进工作者」那种）
    rect(im, 6, 11, 7, 5, (210, 96, 88, 255))
    rect(im, 7, 12, 5, 1, (236, 200, 120, 255))             # 黄字两行
    rect(im, 7, 14, 4, 1, (236, 200, 120, 255))
    for (x, y) in ((4, 21), (5, 21), (15, 6)):              # 掉瓷的黑点
        im.putpixel((x, y), (60, 58, 66, 255))
    rect(im, 3, 4, 1, 12, (240, 242, 236, 255))             # 高光
    grain(im, 2, 4, 16, h - 5, 2, 0.25)
    im.save(OUT / "mug.png")


def duty_sheet():
    w, h = 40, 46
    im = img(w + 2, h + 2)
    rect(im, 2, 2, w, h, SHADOW)
    rect(im, 0, 0, w, h, PAPER)
    frame(im, 0, 0, w, h, (186, 184, 174, 255))
    rect(im, 2, 2, w - 4, 6, (196, 92, 84, 255))
    for r in range(8):
        y = 11 + r * 4
        rect(im, 3, y, 7, 2, INK)
        rect(im, 13, y, rnd.randint(10, 20), 2, (150, 148, 156, 255))
        rect(im, 2, y + 3, w - 4, 1, (212, 210, 198, 255))
    rect(im, 34, 23, 3, 3, (196, 92, 84, 255))
    for (x, y) in ((-2, -1), (w - 8, -1)):                  # 两条斜贴的透明胶
        for k in range(8):
            for t in range(3):
                px, py = x + k + 2, y + t + (k // 3)
                if 0 <= px < w and 0 <= py < h:
                    im.putpixel((px, py), (240, 236, 214, 200))
    grain(im, 1, 1, w - 2, h - 2, 3, 0.25)
    im.save(OUT / "duty_sheet.png")


def tape_label():
    w, h = 44, 9
    im = img(w, h)
    rect(im, 0, 0, w, h, (222, 208, 160, 255))              # 美纹纸
    for j in range(h):                                       # 两头撕开的毛边
        if rnd.random() < 0.5:
            im.putpixel((0, j), (0, 0, 0, 0))
        if rnd.random() < 0.5:
            im.putpixel((w - 1, j), (0, 0, 0, 0))
    grain(im, 1, 0, w - 2, h, 4, 0.4)
    im.save(OUT / "tape_label.png")


def badge():
    s = 13
    im = img(s, s)
    # 方角的校徽：绿底、白书本、红顶条（直角，不画圆）
    rect(im, 0, 0, s, s, PLUM)
    rect(im, 1, 1, s - 2, s - 2, (90, 130, 104, 255))
    rect(im, 1, 1, s - 2, 3, (196, 92, 84, 255))
    rect(im, 3, 6, 3, 5, (232, 230, 220, 255))
    rect(im, 7, 6, 3, 5, (232, 230, 220, 255))
    rect(im, 6, 6, 1, 5, (186, 184, 174, 255))
    rect(im, 6, 2, 1, 1, (236, 200, 120, 255))
    im.save(OUT / "badge.png")


for f in (slogan, wall, timetable, duty, sign, key_board, visitor_log, horn, mug, duty_sheet, tape_label, badge):
    f()
print("写好了", OUT)
