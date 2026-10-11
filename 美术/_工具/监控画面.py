"""12 监控画面：监控屏里那条走廊（档案馆入口），来访者站在里面。
这是「摄像头拍到的真实画面」，不是像素画：按 2 倍分辨率画（484×424），再模糊、加噪点，
在 Godot 里缩到屏幕大小（242×212），上面再盖一层老电视滤镜（扫描线、色散、噪点、滚动条）。
构图：一点透视，消失点在画面中上；尽头是入馆的金属门，顶上一排日光灯，地上是旧地砖。
来访者的脚踩在 FLOOR_Y 附近（Godot 里按这个放）。"""
import os, random, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
random.seed(7); np.random.seed(7)
W,H=484,424; VX,VY=242,170
im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im)
BX0,BY0,BX1,BY1=170,110,314,262          # back wall
d.polygon([(0,0),(W,0),(BX1,BY0),(BX0,BY0)],fill=(96,102,104))          # ceiling
d.polygon([(0,0),(BX0,BY0),(BX0,BY1),(0,H)],fill=(132,140,136))         # left wall
d.polygon([(W,0),(BX1,BY0),(BX1,BY1),(W,H)],fill=(118,126,124))         # right wall
d.polygon([(0,H),(BX0,BY1),(BX1,BY1),(W,H)],fill=(92,98,98))            # floor
d.rectangle([BX0,BY0,BX1,BY1],fill=(124,130,130))                        # back wall
# floor tiles (perspective)
for k in range(-6,7):
    x=VX+k*70; d.line([(BX0+(BX1-BX0)*(k+6)/12,BY1),(x*1.0+(x-VX)*0.9,H)],fill=(80,86,86),width=2)
for i in range(1,9):
    t=(i/9)**1.8; y=BY1+(H-BY1)*t; xl=BX0*(1-t); xr=BX1+(W-BX1)*t
    d.line([(xl,y),(xr,y)],fill=(80,86,86),width=2)
# wall skirting + a stripe along both walls
for side in (0,1):
    for frac,col,wd in [(0.62,(104,112,110),6),(0.95,(80,86,86),8)]:
        if side==0: d.line([(0,H*frac),(BX0,BY0+(BY1-BY0)*frac)],fill=col,width=wd)
        else: d.line([(W,H*frac),(BX1,BY0+(BY1-BY0)*frac)],fill=col,width=wd)
# door at the end
d.rectangle([206,150,278,262],fill=(84,90,98)); d.rectangle([210,154,274,262],fill=(104,110,120))
d.line([(242,154),(242,262)],fill=(84,90,98),width=2)
d.rectangle([224,200,232,206],fill=(150,150,140)); d.rectangle([252,200,260,206],fill=(150,150,140))
d.rectangle([222,128,262,142],fill=(70,120,96))                          # exit-style sign above the door
d.rectangle([226,132,258,138],fill=(150,210,170))
# ceiling lights
for i in range(5):
    t=(i+0.5)/5; y=BY0*(t**1.3); half=(60+(1-t)*110)*0.5; h=4+(1-t)*10
    cx=VX
    d.rectangle([cx-half,y,cx+half,y+h],fill=(214,224,210))
# light falloff: bright in the middle, dark edges
arr=np.asarray(im).astype(float)
yy,xx=np.mgrid[0:H,0:W]
fall=1.0-0.55*(((xx-W/2)/(W/2))**2*0.7+((yy-H*0.4)/(H*0.7))**2)
arr*=np.clip(fall,0.35,1.05)[...,None]
# a soft light pool on the floor where visitors stand
pool=np.exp(-(((xx-W/2)/150)**2+((yy-372)/50)**2))
arr+=pool[...,None]*np.array([22,26,22])
im=Image.fromarray(np.clip(arr,0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.6))
arr=np.asarray(im).astype(float)+np.random.normal(0,5,(H,W,1))
Image.fromarray(np.clip(arr,0,255).astype('uint8')).save(A+'/12_监控画面/feed_corridor.png')
print('ok', 'FLOOR_Y(screen px) =', 372/2)
