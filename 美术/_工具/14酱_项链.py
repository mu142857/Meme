"""14 酱的项链怪异：把十字架吊坠换掉，出三套图（平时 / 害羞 / 哭，三张都换，说话时也一直是换过的样子）。
- skull：骷髅头吊坠（一眼能看出来）
- eye：一只眼睛吊坠（一眼能看出来）
- none：只剩链子，吊坠没了（细节，第三晚以后）
输出到 meme/Art/memes/swap/，在 Data/roster.json 里 14 酱的 swaps 引用。
跑法：python3 14酱_项链.py   （跑完要让 Godot 导入一次新图）"""
import os
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
MEMES = os.path.join(os.path.dirname(os.path.dirname(HERE)), 'meme', 'Art', 'memes')
OUT = os.path.join(MEMES, 'swap')
INK = (18, 18, 20)
S = 16   # 超采样倍数：先画大再缩，边缘和原图的墨线一样软

# 每张图里十字架的位置：x0, y0, x1, y1（含），y0 是挂在链子上的那一点
CROSS = {
    'shisan': (247, 434, 267, 453),
    'shisan_blush': (245, 379, 264, 398),
    'shisan_cry': (120, 211, 128, 219),
}


def erase(im, box):
    """十字架抹成周围的白底（只抹十字架那块，不碰上面的链子）。"""
    x0, y0, x1, y1 = box
    px = im.load()
    light = sorted(px[x, y][:3] for x in range(x0 - 4, x1 + 5) for y in range(y0, y1 + 4)
                   if sum(px[x, y][:3]) > 600)
    bg = light[len(light) // 2] if light else (250, 250, 250)
    for x in range(x0 - 2, x1 + 3):
        for y in range(y0 + 1, y1 + 3):
            px[x, y] = bg + (255,)
    return im


def stamp(im, mask, cx, top):
    """把画好的大尺寸 mask（白 = 墨）缩到目标大小，挂在 (cx, top)。"""
    w, h = mask.size[0] // S, mask.size[1] // S
    small = mask.resize((w, h), Image.LANCZOS)
    ink = Image.new('RGBA', (w, h), INK + (255,))
    im.alpha_composite(Image.composite(ink, Image.new('RGBA', (w, h), (0, 0, 0, 0)), small), (int(cx - w / 2), top))


def skull(w):
    """骷髅头：圆脑壳 + 下巴，挖出眼窝、鼻孔、牙缝。w = 宽（像素）。"""
    h = int(w * 1.12)
    W, H = w * S, h * S
    m = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(m)
    d.ellipse((0, 0.06 * H, W, 0.80 * H), fill=255)                      # 脑壳
    d.rounded_rectangle((0.2 * W, 0.55 * H, 0.8 * W, H), radius=0.12 * W, fill=255)   # 下巴
    d.ellipse((0.42 * W, -0.02 * H, 0.58 * W, 0.14 * H), outline=255, width=max(S, int(0.07 * W)))   # 挂环
    d.ellipse((0.12 * W, 0.34 * H, 0.45 * W, 0.62 * H), fill=0)          # 眼窝
    d.ellipse((0.55 * W, 0.34 * H, 0.88 * W, 0.62 * H), fill=0)
    d.polygon([(0.43 * W, 0.72 * H), (0.57 * W, 0.72 * H), (0.5 * W, 0.62 * H)], fill=0)   # 鼻孔
    for x in (0.38, 0.5, 0.62):                                           # 牙缝
        d.rectangle(((x - 0.035) * W, 0.82 * H, (x + 0.035) * W, 0.96 * H), fill=0)
    return m


def eye(w):
    """眼睛吊坠：杏仁形眼眶 + 黑眼珠，眼白是空的。"""
    h = int(w * 0.75)
    W, H = w * S, h * S
    m = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(m)
    d.ellipse((0.42 * W, 0.0, 0.58 * W, 0.2 * H), outline=255, width=max(S, int(0.06 * W)))  # 挂环
    lens = Image.new('L', (W, H), 0)                       # 两个圆的交集 = 杏仁形
    a = Image.new('L', (W, H), 0)
    ImageDraw.Draw(a).ellipse((-0.1 * W, 0.16 * H, 1.1 * W, 2.1 * H), fill=255)
    b = Image.new('L', (W, H), 0)
    ImageDraw.Draw(b).ellipse((-0.1 * W, -1.1 * H, 1.1 * W, 0.98 * H), fill=255)
    lens.paste(a, mask=b)
    m.paste(255, mask=lens)
    inner = lens.resize((int(W * 0.78), int(H * 0.62)))            # 眼白：缩小一圈挖空
    hole = Image.new('L', (W, H), 0)
    hole.paste(inner, (int(W * 0.11), int(H * 0.27)))
    m.paste(0, mask=hole)
    r = 0.17 * W                                                    # 眼珠
    cy = 0.58 * H
    d.ellipse((0.5 * W - r, cy - r, 0.5 * W + r, cy + r), fill=255)
    return m


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, box in CROSS.items():
        src = Image.open(os.path.join(MEMES, name + '.png')).convert('RGBA')
        x0, y0, x1, y1 = box
        cx = (x0 + x1 + 1) / 2
        cw = x1 - x0 + 1
        for kind in ('skull', 'eye', 'none'):
            im = erase(src.copy(), box)
            if kind == 'skull':
                stamp(im, skull(round(cw * 2.2)), cx, y0 - 1)
            elif kind == 'eye':
                stamp(im, eye(round(cw * 2.5)), cx, y0 - 1)
            path = os.path.join(OUT, f'{name}_{kind}.png')
            im.save(path)
            print(path)


if __name__ == '__main__':
    main()
