"""导出后跑（bilibili/export_web.sh 会调）：把网页加载界面要的两样东西嵌进 index.html。
- __LOADING_BG__   bilibili/loading/bg.png（游戏第一页的截图，bilibili/加载图.tscn 截的）
- __LOADING_MASCOT__ 代言人（站在档案电脑前面笑的那位）：MASCOT 那张梗图，裁掉透明边、缩小、存成 WebP。
  热梗伪人是大笑奶龙，校园版是郭嘉欣（jiaxin_02）；以后换代言人改 MASCOT（位置、大小在 shell.html 的 #mascot）
- __LOADING_FONT__ 游戏的像素字体 Shared/PixelFont.ttf，只留加载界面上出现的字（几十 KB 变成几 KB）
都写成 data: 地址，加载界面一出来就是完整的，不用再等别的文件。
  python3 bilibili/加载界面.py <导出目录>"""
import os, sys, re, base64, io
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = sys.argv[1]
html_path = os.path.join(out, 'index.html')
html = open(html_path, encoding='utf-8').read()

# 加载界面上可能出现的字：页面里所有非 ASCII 的字 + 全部可打印 ASCII（百分比、版本号、报错）
chars = {c for c in html if ord(c) > 127} | {chr(i) for i in range(32, 127)}
font = TTFont(os.path.join(ROOT, 'Shared', 'PixelFont.ttf'))
opts = subset.Options()
opts.flavor = 'woff'
opts.layout_features = []
opts.name_IDs = []
opts.notdef_outline = True
sub = subset.Subsetter(opts)
sub.populate(unicodes=[ord(c) for c in chars])
sub.subset(font)
buf = io.BytesIO()
font.flavor = 'woff'
font.save(buf)
font_url = 'data:font/woff;base64,' + base64.b64encode(buf.getvalue()).decode()

# 底图压成 256 色的调色板 PNG（像素画，不抖动看不出区别），114 KB → 约 47 KB
from PIL import Image
im = Image.open(os.path.join(ROOT, 'bilibili', 'loading', 'bg.png')).convert('RGB')
pb = io.BytesIO()
im.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(pb, 'PNG', optimize=True)
bg = pb.getvalue()
bg_url = 'data:image/png;base64,' + base64.b64encode(bg).decode()

MASCOT = 'Art/memes/people/jiaxin_02.png'   # 校园版：郭嘉欣（作者 2026-10-24「不应该是最漂亮的嘉欣吗」；教学关、第 2 天来的也是她）
m = Image.open(os.path.join(ROOT, MASCOT)).convert('RGBA')
m = m.crop(m.getbbox())
m = m.resize((round(m.width * 400 / m.height), 400), Image.LANCZOS)   # 手机上放大以后也够清楚
mb = io.BytesIO()
m.save(mb, 'WEBP', quality=82, method=6)
mascot_url = 'data:image/webp;base64,' + base64.b64encode(mb.getvalue()).decode()

assert '__LOADING_FONT__' in html and '__LOADING_BG__' in html and '__LOADING_MASCOT__' in html
html = html.replace('__LOADING_FONT__', font_url).replace('__LOADING_BG__', bg_url).replace('__LOADING_MASCOT__', mascot_url)
open(html_path, 'w', encoding='utf-8').write(html)
print('加载界面：底图 %d KB，代言人 %d KB，字体 %d 个字 %d KB' % (len(bg) // 1024, len(mb.getvalue()) // 1024, len(chars), len(buf.getvalue()) // 1024))
