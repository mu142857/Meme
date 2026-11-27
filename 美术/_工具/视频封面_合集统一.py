"""合集「微恐」统一封面：把不散两期、周末一期的 B 站视频封面改成伪人系列那套版式（16:9 1920×1080 + 4:3 1440×1080）。
输出到 meme/宣传素材/合集统一封面/，旧封面一张不动。

版式完全照 大肥鱼/美术/工具/视频封面.py（它又是照 meme/美术/_工具/视频封面.py、meme/校园伪人/美术/_工具/封面.py）：
- 左边：同一台监控屏外壳（校园伪人 campus/Art/cctv/monitor_frame + display_on + lamps_on，270×266 游戏像素），
  外壳的灰米色按这一期换色（彩色的读数窗、对勾、黄黑条、灯不动），读数窗写一句短的（≤6 字）。
- 屏里：游戏自己的场景压暗 + 主角大脸，叠噪点、扫描线、暗角（同前作的监控质感）。主角身后一圈细白边 + 一圈光，从背景里跳出来。
- 右边（16:9）：同一台档案电脑 + 机箱，屏幕铺成这一期的深底色 + 细点纹，压上白下红两行超大像素字（位置、字号同前作）。
- 4:3：监控屏整台放中间，一行「白 + 红」压在顶上横跨，脸往下放不被字挡（同前作）。
像素字：天王星像素（meme/meme/Shared/PixelFont.ttf），按游戏像素在小画布上不抗锯齿地写，再 ×4 最近邻放大。

主角（作者已定，沿用现封面上的人）：
- 不散 ·「我买的凶宅，每天都会变一点？！」：金发麻花辫女孩 Linger/house-rules/Maggie/Character.png，屏里是游戏的房子（house(menu).png，白天）。
- 不散 ·「30秒看我的独立解谜游戏」：黑发绿眼女孩 Linger/house-rules/Maggie/Agent.png，屏里是下雨的房子（ep2/cover_background_rain.png）。
- 周末 ·「作者在家里宅疯了做出的游戏！」：像素主角 故梦之梦/玩法版/art/hero.png 站姿第一帧，人物像素一格不改，只整数倍放大；屏里是游戏卧室。
用法：python3 视频封面_合集统一.py
"""
import colorsys
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
MEME = os.path.normpath(os.path.join(HERE, '../..'))
GAMES = os.path.dirname(MEME)
OUT = MEME + '/宣传素材/合集统一封面'
os.makedirs(OUT, exist_ok=True)
FONT = MEME + '/meme/Shared/PixelFont.ttf'
CAMPUS_ART = MEME + '/校园伪人/campus/Art/'
LINGER = GAMES + '/Linger'
ZHOUMO = GAMES + '/故梦之梦/玩法版'
VK = 4                                      # 一个游戏像素 = 4 个真像素（1920 / 480）
WHITE = (246, 244, 236); RED = (232, 62, 72)
SW, SH = 242 * VK, 212 * VK                 # 监控屏里的画面（高清）

# 每期的配色：墙、外壳色相/饱和度、右边档案屏底色/点纹、字的深色边、人物身后的光、读数窗的字
# 11-27 作者：不散两期是同一个游戏，用同一套字；下面一行不一定是「伪X」，名词就行。第一个是推荐。
BUSE_WORDS = [('看房', '凶宅'), ('我的', '凶宅')]          # 「低价」试过：笔画太密，描边把缝填死，缩略图认不出

EPISODES = {
    'buse1': dict(name='不散1_凶宅每天变一点', wall=(20, 14, 30), shell=(0.80, 0.13), panel=(60, 42, 96), dot=(70, 52, 108),
                  edge=(20, 12, 34), glow=(150, 170, 255), lcd='一切正常',
                  words=BUSE_WORDS),
    'buse2': dict(name='不散2_30秒解谜', wall=(20, 14, 30), shell=(0.80, 0.13), panel=(60, 42, 96), dot=(70, 52, 108),
                  edge=(20, 12, 34), glow=(150, 210, 140), lcd='正在看房',
                  words=BUSE_WORDS),
    'zhoumo': dict(name='周末_变身宅女', wall=(22, 16, 12), shell=(0.10, 0.20), panel=(22, 72, 80), dot=(30, 84, 92),
                   edge=(26, 16, 12), glow=(255, 196, 120), lcd='周六晚八点',
                   words=[('变身', '宅女')]),                  # 11-27 作者定
}


def font(px):
    return ImageFont.truetype(FONT, px)


def recolor(im, hs):
    """外壳换色：低饱和的像素换成同样明暗的这一期色相；彩色的（读数窗的绿、对勾、黄黑条、灯）不动。"""
    H_, S_ = hs
    a = np.array(im.convert('RGBA')).astype(float) / 255
    out = a.copy()
    h, w = a.shape[:2]
    for y in range(h):
        for x in range(w):
            r, g, b, al = a[y, x]
            if al == 0:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
            if ss < 0.30:
                out[y, x, :3] = colorsys.hsv_to_rgb(H_, S_ + ss * 0.3, vv * 0.96)
    return Image.fromarray((out * 255).round().astype(np.uint8), 'RGBA')


_cache = {}


def part(path, hs):
    key = (path, hs)
    if key not in _cache:
        im = recolor(Image.open(CAMPUS_ART + path), hs)
        _cache[key] = im.resize((im.width * VK, im.height * VK), Image.NEAREST)
    return _cache[key]


def part_raw(path):
    im = Image.open(CAMPUS_ART + path).convert('RGBA')
    return im.resize((im.width * VK, im.height * VK), Image.NEAREST)


def scanlines(im, every, alpha=26):
    W, H = im.size
    ov = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for y in range(0, H, every):
        d.line([(0, y), (W, y)], fill=(0, 0, 0, alpha))
    return Image.alpha_composite(im, ov)


def vignette(im, strength=0.45, dark=(8, 6, 16)):
    W, H = im.size
    m = Image.new('L', (W, H), 0)
    ImageDraw.Draw(m).ellipse((-W * 0.25, -H * 0.2, W * 1.25, H * 1.2), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(W * 0.12))
    return Image.composite(im, Image.blend(im, Image.new('RGBA', (W, H), dark + (255,)), strength), m)


def darken(im, k, tint=None, amt=0.0):
    arr = np.array(im.convert('RGB')).astype(float) * k
    if tint is not None:
        arr = arr * (1 - amt) + np.array(tint) * amt
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert('RGBA')


def crop_to(bg, cx, cy, scale, nearest=False):
    """bg 放大 scale 倍，以原图 (cx, cy) 为中心裁出 SW×SH。"""
    W, H = round(bg.width * scale), round(bg.height * scale)
    big = bg.resize((W, H), Image.NEAREST if nearest else Image.LANCZOS)
    x0 = int(min(max(cx * scale - SW / 2, 0), W - SW))
    y0 = int(min(max(cy * scale - SH / 2, 0), H - SH))
    return big.crop((x0, y0, x0 + SW, y0 + SH))


def pop(im, person, at, glow_col, line=True, strength=1.0, paste=True):
    """主角身后：压暗一圈 + 一圈光 + 细白边（同校园伪人的贴纸描边、大肥鱼的蓝光），再贴人（paste=False 时不贴，留给调用的人最后贴）。"""
    W, H = im.size
    a = Image.new('L', (W, H), 0)
    a.paste(person.getchannel('A'), at)
    a = a.point(lambda v: 255 if v > 100 else 0)
    shade = a.filter(ImageFilter.MaxFilter(24 * VK + 1)).filter(ImageFilter.GaussianBlur(30 * VK))
    im = Image.composite(Image.blend(im, Image.new('RGBA', (W, H), (6, 4, 12, 255)), 0.45), im, shade)
    glow = a.filter(ImageFilter.MaxFilter(8 * VK + 1)).filter(ImageFilter.GaussianBlur(8 * VK))
    ov = Image.new('RGBA', (W, H), glow_col + (0,))
    ov.putalpha(glow.point(lambda v: min(255, int(v * 300 * strength) // 255)))
    im = Image.alpha_composite(im, ov)
    if line:
        edge = a.filter(ImageFilter.MaxFilter(3 * VK + 1)).filter(ImageFilter.GaussianBlur(0.5 * VK))
        ln = Image.new('RGBA', (W, H), (246, 248, 255, 0))
        ln.putalpha(edge)
        im = Image.alpha_composite(im, ln)
    if paste:
        im.alpha_composite(person, at)
    return im


def finish(im, seed=5):
    rng = np.random.default_rng(seed)                                                       # 一点监控噪点
    H, W = im.height, im.width
    n = (rng.random((H // 2 + 1, W // 2 + 1)) - 0.5) * 22
    n = np.kron(n, np.ones((2, 2)))[:H, :W]
    arr = np.array(im).astype(float)
    arr[..., :3] = np.clip(arr[..., :3] + n[..., None], 0, 255)
    im = Image.fromarray(arr.astype(np.uint8), 'RGBA')
    im = scanlines(im, VK, 22)
    return vignette(im, 0.4)


# ---------------------------------------------------------------- 三期的监控画面
def girl(path, face_c, s, face, glow):
    """高清立绘：face_c 是原图里脸的中心，放到屏里 (face[0]×SW, face[1]×SH)。"""
    p = Image.open(path).convert('RGBA')
    p = p.convert('RGBa').resize((round(p.width * s), round(p.height * s)), Image.LANCZOS).convert('RGBA')
    at = (int(SW * face[0] - face_c[0] * s), int(SH * face[1] - face_c[1] * s))
    return p, at


def shot_buse1(face, s, hx):
    bg = Image.open(LINGER + '/house-rules/Rooms/Start Animations and House/house(menu).png').convert('RGBA')
    bg = crop_to(bg, hx, 150, 4, nearest=True)                                            # 房子在左边露出来，她站右边
    bg = darken(bg, 0.62, (60, 50, 110), 0.22)                                            # 白天的雾压成监控里的冷灰紫
    p, at = girl(LINGER + '/house-rules/Maggie/Character.png', (590, 560), s, face, None)
    return finish(pop(bg, p, at, EPISODES['buse1']['glow'], strength=0.8), 5)


def shot_buse2(face, s, hx):
    bg = Image.open(LINGER + '/宣传素材/B站视频/ep2/cover_background_rain.png').convert('RGBA')
    bg = crop_to(bg, hx, 600, 0.8)                                                       # 下雨的房子在左边，她站右边
    bg = darken(bg, 0.85)
    p, at = girl(LINGER + '/house-rules/Maggie/Agent.png', (590, 560), s, face, None)
    return finish(pop(bg, p, at, EPISODES['buse2']['glow'], strength=0.55), 6)


FW, FH, HEAD_X, HEAD_Y = 32, 62, 4, 5      # 周末 hero.png 一帧、人物 bbox 左上（同 导出/素材/做素材.py）


def shot_zhoumo(head_top, k=28, cx=0.40):
    c = Image.open(ZHOUMO + '/art/bedroom/on/bg.png').convert('RGBA')
    for n in ('door', 'shelf', 'desk', 'stool', 'bed'):
        c.alpha_composite(Image.open(ZHOUMO + f'/art/bedroom/on/{n}.png').convert('RGBA'))
    bg = crop_to(c, 150, 70, 6, nearest=True)
    bg = darken(bg, 0.55)
    fr = Image.open(ZHOUMO + '/art/hero.png').convert('RGBA').crop((0, 0, FW, FH))
    hero = fr.resize((FW * k, FH * k), Image.NEAREST)
    x = int(SW * cx - (FW * k) / 2)
    y = head_top - HEAD_Y * k
    im = finish(pop(bg, hero, (x, y), EPISODES['zhoumo']['glow'], line=True, paste=False), 7)
    im.alpha_composite(hero, (x, y))                    # 人物最后贴：像素一格不改（周末的规矩），噪点、扫描线只压在背景上
    a = np.array(hero)
    got = np.array(im)
    H, W = got.shape[:2]
    ys, xs = np.nonzero(a[..., 3])
    ok = (ys + y >= 0) & (ys + y < H) & (xs + x >= 0) & (xs + x < W)
    bad = (got[ys[ok] + y, xs[ok] + x, :3] != a[ys[ok], xs[ok], :3]).any(axis=1).sum()
    assert set(np.unique(a[..., 3])) <= {0, 255} and bad == 0, ('人物被改', bad)
    return im


# ---------------------------------------------------------------- 版式（照大肥鱼 video_169 / video_43）
def monitor(canvas, gx, gy, sh, ep):
    canvas.alpha_composite(sh, ((gx + 16) * VK, (gy + 16) * VK))
    canvas.alpha_composite(part('cctv/monitor_frame.png', ep['shell']), (gx * VK, gy * VK))
    canvas.alpha_composite(part_raw('cctv/monitor_display_on.png'), (gx * VK, gy * VK))   # 读数窗（绿）照原样
    canvas.alpha_composite(part_raw('cctv/monitor_lamps_on.png'), (gx * VK, gy * VK))
    d = ImageDraw.Draw(canvas)
    d.fontmode = '1'
    d.text(((gx + 64) * VK, (gy + 236) * VK), ep['lcd'], font=font(11 * VK), fill=(150, 236, 170, 255))


def v_words(lines, width, edgecol, edge=2):
    """游戏像素大小的字层（width×270，最后 ×4）：描一圈深色边再往右下压影子（同前作）。"""
    layer = Image.new('RGBA', (width, 270), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.fontmode = '1'
    for segs, mul, cx, top in lines:
        f = font(14 * mul)
        full = ''.join(t for t, _ in segs)
        l, t, r, b = f.getbbox(full)
        x = cx - (r - l) // 2 - l
        yy = top - t
        for passes in ('shadow', 'edge', 'fill'):
            xx = x
            for tx_, col in segs:
                if passes == 'shadow':
                    for dx, dy in ((2, 2), (3, 3), (2, 3), (3, 2), (4, 4), (5, 5)):
                        d.text((xx + dx, yy + dy), tx_, font=f, fill=edgecol)
                elif passes == 'edge':
                    for dx in range(-edge, edge + 1):
                        for dy in range(-edge, edge + 1):
                            if dx or dy:
                                d.text((xx + dx, yy + dy), tx_, font=f, fill=edgecol)
                else:
                    d.text((xx, yy), tx_, font=f, fill=col)
                xx += f.getlength(tx_)
    return layer.resize((width * VK, 270 * VK), Image.NEAREST)


def video_169(ep, sh, top, bottom):
    c = Image.new('RGBA', (480 * VK, 270 * VK), ep['wall'] + (255,))
    monitor(c, 2, 2, sh, ep)
    for f, at in (('archive/archive_frame.png', (272, 2)), ('pc/pc_case.png', (272, 220))):
        c.alpha_composite(part(f, ep['shell']), (at[0] * VK, at[1] * VK))
    c.alpha_composite(part_raw('pc/pc_case_leds_on.png'), (272 * VK, 220 * VK))
    sx, sy, sw, shh = 280, 10, 190, 194
    scr = Image.new('RGBA', (sw, shh), ep['panel'] + (255,))
    d = ImageDraw.Draw(scr)
    for y in range(0, shh, 3):
        for x in range((y // 3) % 2 * 2, sw, 4):
            d.point((x, y), fill=ep['dot'] + (255,))
    c.alpha_composite(scr.resize((sw * VK, shh * VK), Image.NEAREST), (sx * VK, sy * VK))
    m1 = 6 if len(top) <= 2 else 4
    y2 = 108 if len(top) <= 2 else 96
    c.alpha_composite(v_words([([(top, WHITE)], m1, 368, 22 if len(top) <= 2 else 30), ([(bottom, RED)], 8, 370, y2)], 480, ep['edge']))
    return c.convert('RGB')


def video_43(ep, sh, top, bottom):
    c = Image.new('RGBA', (360 * VK, 270 * VK), ep['wall'] + (255,))
    monitor(c, 45, 2, sh, ep)
    n = len(top) + len(bottom)
    c.alpha_composite(v_words([([(top, WHITE), (bottom, RED)], 6 if n <= 4 else 5, 180, 14)], 360, ep['edge']))
    return c.convert('RGB')


SHOTS = {
    'buse1': (lambda: shot_buse1((0.50, 0.40), 0.66, 330), lambda: shot_buse1((0.50, 0.58), 0.62, 330)),     # 11-27 作者：主角要居中
    'buse2': (lambda: shot_buse2((0.50, 0.40), 0.68, 1300), lambda: shot_buse2((0.50, 0.58), 0.64, 1300)),
    'zhoumo': (lambda: shot_zhoumo(40), lambda: shot_zhoumo(215, 31, 0.46)),
}


def build(keys=None):
    made = []
    for key, ep in EPISODES.items():
        if keys and key not in keys:
            continue
        s169, s43 = SHOTS[key][0](), SHOTS[key][1]()
        for i, (top, bottom) in enumerate(ep['words']):
            tag = f'_{top}{bottom}'                     # 文件名带上字，作者挑哪套一眼看得出
            p1 = f"{OUT}/{ep['name']}_16比9_1920x1080{tag}.png"
            p2 = f"{OUT}/{ep['name']}_4比3_1440x1080{tag}.png"
            video_169(ep, s169, top, bottom).save(p1)
            video_43(ep, s43, top, bottom).save(p2)
            made += [p1, p2]
    return made




# ---------------------------------------------------------------- 对比图：合集 6 期按顺序并排（上 16:9、下 4:3），看是不是一个系列
SERIES = [
    ('1 不散', OUT + '/不散1_凶宅每天变一点_{}_{w}.png'),
    ('2 不散', OUT + '/不散2_30秒解谜_{}_{w}.png'),
    ('3 寻找伪人', MEME + '/宣传素材/视频封面_{}.png'),
    ('4 校园伪人', MEME + '/校园伪人/宣传素材/视频封面_{}_嘉豪伪人.png'),
    ('5 周末', OUT + '/周末_变身宅女_{}_{w}.png'),
    ('6 大肥鱼', GAMES + '/大肥鱼/宣传素材/视频封面_{}.png'),
]


PICK = {''.join(w): {'1 不散': ''.join(w), '2 不散': ''.join(w), '5 周末': '变身宅女'} for w in BUSE_WORDS}


def compare(which=''.join(BUSE_WORDS[0]), th=200, g=16):
    out = OUT + f'/对比_合集6期_{which}.png'
    rows = []
    for size in ('16比9_1920x1080', '4比3_1440x1080'):
        rows.append([Image.open(p.format(size, w=PICK[which].get(lab, ''))).convert('RGB') for lab, p in SERIES])
    rows = [[i.resize((round(i.width * th / i.height), th), Image.LANCZOS) for i in r] for r in rows]
    W = g + max(sum(i.width + g for i in r) for r in rows)
    H = g + len(rows) * (th + 28 + g)
    cv = Image.new('RGB', (W, H), (250, 250, 252))                   # 白底，像 B 站合集页
    d = ImageDraw.Draw(cv)
    for j, r in enumerate(rows):
        y = g + j * (th + 28 + g)
        x = g
        for (lab, _), i in zip(SERIES, r):
            cv.paste(i, (x, y))
            d.text((x, y + th + 6), lab, font=ImageFont.truetype(FONT, 14), fill=(40, 40, 50))
            x += i.width + g
    cv.save(out)
    return out


def alternates(out=OUT + '/备选文字_三期.png', th=240, g=16):
    import glob
    fs = []
    for key in ('不散1', '不散2', '周末'):
        main = sorted(glob.glob(f'{OUT}/{key}_*_16比9_1920x1080*.png'))
        fs.append(main)
    rows = [[Image.open(p).convert('RGB') for p in r] for r in fs]
    rows = [[i.resize((round(i.width * th / i.height), th), Image.LANCZOS) for i in r] for r in rows]
    W = g + max(sum(i.width + g for i in r) for r in rows)
    cv = Image.new('RGB', (W, g + len(rows) * (th + 28 + g)), (250, 250, 252))
    d = ImageDraw.Draw(cv)
    for j, (r, ps) in enumerate(zip(rows, fs)):
        y = g + j * (th + 28 + g)
        x = g
        for i, p in zip(r, ps):
            cv.paste(i, (x, y))
            lab = p.rsplit('_', 1)[1][:-4]
            d.text((x, y + th + 6), lab, font=ImageFont.truetype(FONT, 14), fill=(40, 40, 50))
            x += i.width + g
    cv.save(out)
    return out


if __name__ == '__main__':
    import sys
    for p in build(sys.argv[1:]):
        print(p)
    print(compare())
    print(alternates())
