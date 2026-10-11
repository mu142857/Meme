"""统一去黑边：所有素材（不含预览/样张/屏幕玻璃/界面）里，
- 不透明的近黑像素：保留色相，把亮度提到「同色系深一档」（V≥0.33）；
- 半透明的阴影像素：不透明度最多 48、颜色换成偏紫的暗色（可重复跑，结果不变）；
白名单：显示器凹槽的冷蓝灰（用户定稿）、读数窗/数码管窗这种屏幕。"""
import glob, os, colorsys, sys
from PIL import Image
ART=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEEP={(39,44,56),(55,55,74),(81,72,94),            # monitor recess (user-approved)
      (28,34,32),(20,24,24),(34,30,40),(58,44,48),  # console readout window, pc 7-seg window / unlit segments
      (44,70,58),(40,64,54)}                        # readout glow
SKIP=('预览','_示例','screen_off','archive_ui_','_旧','_旧尺寸','_旧版')
def lift(c):
    r,g,b=[v/255 for v in c]; h,s,v=colorsys.rgb_to_hsv(r,g,b)
    if s<0.12: h,s=0.92,0.22            # neutral-dark -> plum
    v=max(v,0.33); s=min(s,0.45)
    return tuple(round(x*255) for x in colorsys.hsv_to_rgb(h,s,v))
def fix(path):
    im=Image.open(path).convert('RGBA'); q=im.load(); W,H=im.size; n=0
    is_shadow=path.endswith('_shadow.png')
    for y in range(H):
        for x in range(W):
            r,g,b,a=q[x,y]
            if a==0: continue
            lum=0.299*r+0.587*g+0.114*b
            if is_shadow or a<200:
                if lum<70 and (q[x,y][:3]!=(46,34,56) or a>48): q[x,y]=(46,34,56,min(a,48)); n+=1
                continue
            if lum<52 and (r,g,b) not in KEEP:
                q[x,y]=lift((r,g,b))+(a,); n+=1
    im.save(path); return n
tot=0
for f in sorted(glob.glob(ART+'/0*/*.png')):
    if any(s in f for s in SKIP): continue
    n=fix(f); tot+=n
    if n: print(n, os.path.relpath(f,ART))
print('total',tot)
