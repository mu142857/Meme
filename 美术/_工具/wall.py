"""10 墙：地下室深夜的墙。奥斯卡房间背景那样的大块低多边形切面，暗灰紫；
屏幕冷光照亮附近的墙、贴着显示器的墙更暗（离墙很近）、四角压暗。第一页和第二页共用。无边缘。"""
import os, json, math, random
import numpy as np
from PIL import Image
from scipy.spatial import Delaunay
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W,H=480,270
random.seed(101); np.random.seed(101)
# dark lavender night palette (light -> dark)
WL=[(84,74,96),(76,67,88),(69,61,81),(63,55,75),(57,50,69),(51,45,63),(45,40,57)]
step=44
pts=[(gx+random.uniform(-14,14),gy+random.uniform(-12,12)) for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
ftone={i:random.choice([2,3,3,3,4]) for i in range(len(tri.simplices))}
G=json.load(open(A+'/_第一页坐标.json'))
boxes=[(G['cctv']['pos'][0],G['cctv']['pos'][1],G['cctv']['size'][0],G['cctv']['size'][1]),
       (G['archive']['pos'][0],G['archive']['pos'][1],G['archive']['size'][0],G['archive']['size'][1]+G['pc_case']['size'][1])]
screens=[G['cctv']['screen'],G['archive']['screen']]
def dist_to_box(x,y,b):
    x0,y0,w,h=b; dx=max(x0-x,0,x-(x0+w-1)); dy=max(y0-y,0,y-(y0+h-1)); return math.hypot(dx,dy)
# per-facet tone (flat facets, Oscar style): vignette + screen glow decided by each facet's centroid
cent=tri.points[tri.simplices].mean(1)
def facet_tone(i):
    cx,cy=cent[i]; t=ftone[i]
    v=((cx-W/2)/(W/2))**2*0.6+((cy-H/2)/(H/2))**2*0.8
    if v>0.55: t+=1
    if v>1.0: t+=1
    for (sx,sy,sw,sh) in screens:
        e=((cx-(sx+sw/2))/(sw*0.8))**2+((cy-(sy+sh/2))/(sh*0.8))**2
        if e<0.6: t-=1; break
    return t
FT={i:facet_tone(i) for i in range(len(tri.simplices))}
img=Image.new('RGBA',(W,H)); q=img.load()
for y in range(H):
    for x in range(W):
        t=FT[simp[y,x]]
        dmin=min(dist_to_box(x,y,b) for b in boxes)
        if dmin<=1: t+=2
        elif dmin<=3: t+=1
        q[x,y]=WL[max(0,min(6,t))]+(255,)
# sparse plaster speckles (fine texture)
for _ in range(1400):
    x=random.randrange(W); y=random.randrange(H); r,g,b,_=q[x,y]; s=random.choice([-5,5])
    q[x,y]=(max(0,r+s),max(0,g+s),max(0,b+s),255)
img.save(A+'/10_墙/wall.png')
# page 2: same wall without the page-1 monitor contact shading
w2=Image.new('RGBA',(W,H)); q2=w2.load()
for y in range(H):
    for x in range(W): q2[x,y]=WL[max(0,min(6,FT[simp[y,x]]))]+(255,)
random.seed(102)
for _ in range(1400):
    x=random.randrange(W); y=random.randrange(H); r,g,b,_=q2[x,y]; s=random.choice([-5,5]); q2[x,y]=(max(0,r+s),max(0,g+s),max(0,b+s),255)
w2.save(A+'/10_墙/wall_page2.png')
print('ok')
