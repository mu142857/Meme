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
# 一点透视：所有往纵深走的线都是从消失点 (VX,VY) 放出去的射线。
# P 点按纵深放大 m 倍（m=1 在尽头墙上，越大越近），射线画到 m=20，画面外的部分 PIL 自己裁掉。
def at(p,m): return (VX+(p[0]-VX)*m, VY+(p[1]-VY)*m)
def band(p,q,fill,m0=1,m1=20): d.polygon([at(p,m0),at(q,m0),at(q,m1),at(p,m1)],fill=fill)
TL,TR,BL,BR=(BX0,BY0),(BX1,BY0),(BX0,BY1),(BX1,BY1)
band(TL,TR,(96,102,104))                  # ceiling
band(TL,BL,(132,140,136))                 # left wall
band(TR,BR,(118,126,124))                 # right wall
band(BL,BR,(92,98,98))                    # floor
d.rectangle([BX0,BY0,BX1,BY1],fill=(124,130,130))                        # back wall
# floor tiles: 竖缝是尽头墙脚等分点放出去的射线；横缝按等距纵深排（离得越近越疏）
for k in range(1,8):
    x=BX0+(BX1-BX0)*k/8; d.line([at((x,BY1),1),at((x,BY1),20)],fill=(80,86,86),width=2)
m=1.0
while True:
    m*=1.32; y=VY+(BY1-VY)*m
    if y>H: break
    d.line([at(BL,m),at(BR,m)],fill=(80,86,86),width=2)
# wall skirting + a stripe along both walls（窄条也是两条射线夹出来的，越近越粗）
for frac,col,h in [(0.62,(104,112,110),3),(0.97,(80,86,86),4)]:
    y=BY0+(BY1-BY0)*frac
    band((BX0,y-h/2),(BX0,y+h/2),col)
    band((BX1,y-h/2),(BX1,y+h/2),col)
# door at the end
d.rectangle([206,150,278,262],fill=(84,90,98)); d.rectangle([210,154,274,262],fill=(104,110,120))
d.line([(242,154),(242,262)],fill=(84,90,98),width=2)
d.rectangle([224,200,232,206],fill=(150,150,140)); d.rectangle([252,200,260,206],fill=(150,150,140))
d.rectangle([222,128,262,142],fill=(70,120,96))                          # exit-style sign above the door
d.rectangle([226,132,258,138],fill=(150,210,170))
# ceiling lights: 天花板上的长条灯，等距排开，也按透视画
for z in (0.92,0.78,0.65,0.53,0.43):
    m0,m1=1/z,1/(z-0.045); half=36
    d.polygon([at((VX-half,BY0),m0),at((VX+half,BY0),m0),at((VX+half,BY0),m1),at((VX-half,BY0),m1)],fill=(214,224,210))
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
