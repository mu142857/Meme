"""校园版：主机上的数码管从 66 改成 67。

和热梗伪人 `美术/_工具/_pc_case_body.py` 画 66 的办法一样：两位七段数码管，亮的段红色、灭的段暗色。
输出 campus/Art/pc/pc_case_display_67.png（206×48，叠在主机上）。
用法：python3 主机显示67.py
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../campus/Art/pc/pc_case_display_67.png"))

W, H = 206, 48
LIT = (246, 108, 96)
SEG_OFF = (58, 44, 48)
SEGS = {'a': [(1, 0), (2, 0), (3, 0)], 'b': [(4, 1), (4, 2)], 'c': [(4, 4), (4, 5)], 'd': [(1, 6), (2, 6), (3, 6)],
        'e': [(0, 4), (0, 5)], 'f': [(0, 1), (0, 2)], 'g': [(1, 3), (2, 3), (3, 3)]}


def seg_digit(px, ox, oy, on):
    for k, pts in SEGS.items():
        c = LIT if k in on else SEG_OFF
        for (a, b) in pts:
            px[ox + a, oy + b] = c + (255,)


img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
px = img.load()
seg_digit(px, 59, 15, 'acdefg')   # 6
seg_digit(px, 66, 15, 'abc')      # 7
img.save(OUT)
print("写好", OUT)
