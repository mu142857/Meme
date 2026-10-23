"""校园版：把监控屏下边框的绿键（放行）和红键（封存）拉开。

热梗伪人里两个键挨着（中间 3 像素），手机上容易按错。校园版把绿键挪到读数窗左边、对讲键旁边，
读数窗（连下面三盏灯）和两个旋钮整体往右挪 28 像素，红键不动。两个键中间隔着整个读数窗。

下边框（外壳里 y 228–263）按竖条重新排，零件本身一个像素不改：
  x 60–84    绿键（原来 204–228）
  x 85–87    底板（原来 229–231）
  x 88–197   读数窗和它右边 2 像素底板（原来 60–169）
  x 198–231  两个旋钮和刻度（原来 170–203）
  x 232 起   红键，不动
叠在外壳上的绿键按下、读数窗亮、三盏灯亮三张图跟着一起挪。

读热梗伪人的原图（meme/meme/Art/cctv），写成新文件 *_split.png 到校园版工程，原图不动，可以反复跑。
挪完以后 Art/page1.json 的 archive_key、display_text、knobs 和 page_monitors.tscn 里读数窗的位置要对上（已经改好）。
用法：python3 拉开判定键.py
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "../../../meme/Art/cctv"))
DST = os.path.normpath(os.path.join(HERE, "../../campus/Art/cctv"))

ROWS = (228, 264)                       # 下边框的底板（上面是屏幕凹槽，下面是外壳底边）
MOVES = [((204, 229), 60), ((229, 232), 85), ((60, 170), 88), ((170, 204), 198)]   # (原来的 x 段, 挪到的 x)

for name in ["monitor_frame", "monitor_archive_down", "monitor_display_on", "monitor_lamps_on"]:
	src = Image.open(f"{SRC}/{name}.png").convert("RGBA")
	out = src.copy()
	for (x0, x1), to in MOVES:
		out.paste(src.crop((x0, ROWS[0], x1, ROWS[1])), (to, ROWS[0]))
	out.save(f"{DST}/{name}_split.png")
print("ok")
