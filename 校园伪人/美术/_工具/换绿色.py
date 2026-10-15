"""校园版：把热梗伪人的蓝紫色外壳、墙、档案界面换成绿色。

读热梗伪人的原图（meme/meme/Art），写到校园版工程（校园伪人/campus/Art），原图不动，可以反复跑。
只动蓝紫色的像素（色相 180°～300°），黄黑翻盖、红灯、绿勾这些别的颜色不碰。
用法：python3 换绿色.py
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "../../../meme/Art"))
DST = os.path.normpath(os.path.join(HERE, "../../campus/Art"))

FILES = [
    "archive/archive_frame.png",
    "archive/archive_screen_off.png",
    "archive/archive_ui_list.png",
    "archive/archive_ui_detail.png",
    "archive/archive_ui_row_selected.png",
    "archive/archive_ui_caret.png",
    "pc/pc_case.png",
    "pc/pc_case_leds_on.png",
    "cctv/monitor_screen_off.png",
    "wall/wall.png",
    "wall/wall_page2.png",
]

GREEN = 135.0      # 蓝紫的中心（240°）落到这里
SQUEEZE = 0.5      # 色相差压一半，免得一片绿里出现黄绿和青色


def rgb_to_hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    safe = np.where(d == 0, 1, d)
    h = np.where(mx == r, ((g - b) / safe) % 6, h)
    h = np.where(mx == g, (b - r) / safe + 2, h)
    h = np.where(mx == b, (r - g) / safe + 4, h)
    h = np.where(d == 0, 0, h) * 60.0
    s = np.where(mx == 0, 0, d / np.where(mx == 0, 1, mx))
    return h, s, mx


def hsv_to_rgb(h, s, v):
    c = v * s
    hp = (h % 360) / 60.0
    x = c * (1 - np.abs(hp % 2 - 1))
    z = np.zeros_like(h)
    conds = [hp < 1, hp < 2, hp < 3, hp < 4, hp < 5, hp >= 5]
    rs = [c, x, z, z, x, c]
    gs = [x, c, c, x, z, z]
    bs = [z, z, x, c, c, x]
    r = np.select(conds, rs)
    g = np.select(conds, gs)
    b = np.select(conds, bs)
    m = v - c
    return np.stack([r + m, g + m, b + m], -1)


def recolor(path_in, path_out):
    im = np.asarray(Image.open(path_in).convert("RGBA")).astype(np.float64) / 255.0
    rgb, a = im[..., :3], im[..., 3:]
    h, s, v = rgb_to_hsv(rgb)
    blue = (h >= 180) & (h <= 300)
    nh = np.where(blue, GREEN + (h - 240.0) * SQUEEZE, h)
    out = np.where(blue[..., None], hsv_to_rgb(nh, s, v), rgb)
    res = np.concatenate([out, a], -1)
    Image.fromarray((res * 255 + 0.5).clip(0, 255).astype(np.uint8), "RGBA").save(path_out)


if __name__ == "__main__":
    for f in FILES:
        recolor(os.path.join(SRC, f), os.path.join(DST, f))
        print("换好", f)
