"""10 墙·第二页：切面的深浅由物体位置决定（奥斯卡的墙）。
光从上面来（第一页的两台显示器在这页上方）：越往上越亮、往下和四角压暗；
每个物体在自己下方和右下方的墙上压出一圈暗面，越近越暗；紧贴物体的 1 像素再暗一档。
切面的顶点锚在物体的角上和四周，所以暗面是一块块从物体往外放射的。
要在 page2.py 之后跑（读第二页的素材和坐标）。无边缘、无黑色。"""
import os, json, math, random
import numpy as np
from PIL import Image
from scipy.spatial import Delaunay
from scipy.ndimage import distance_transform_edt, shift as nshift
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W,H=480,270
random.seed(202); np.random.seed(202)
WL=[(88,78,100),(80,71,92),(73,64,85),(66,58,78),(59,52,71),(53,46,65),(47,41,59),(42,37,53)]
P2=json.load(open(A+'/_第二页坐标.json'))
def L(rel): return Image.open(os.path.join(A,rel)).convert('RGBA')
# ---- object silhouette on the wall (from the real files) ----
sil=Image.new('RGBA',(W,H),(0,0,0,0)); GROUPS=[]   # (mask, near strength, near reach, far strength, far reach)
def put(rel,xy): sil.alpha_composite(L(rel),tuple(xy))
def group(near,nr,far,fr):
    global sil
    GROUPS.append((np.array(sil.split()[3])>40,near,nr,far,fr)); sil=Image.new('RGBA',(W,H),(0,0,0,0))
c=P2['board_cork_big']; put('03_便利贴板/board_cork_big.png',c[:2])
p=P2['pegboard']; put('03_便利贴板/pegboard.png',p[:2])
r=P2['board_clip_rail']; put('03_便利贴板/board_clip_rail.png',r[:2])
for i,x in enumerate(range(r[0]+26,r[0]+r[2]-20,58)):
    if i<3: put('03_便利贴板/prop_paper_slip.png',(x-19,r[1]+12))
group(0.40,5,0.20,16)                                                   # boards flat on the wall: tight shadow
s=P2['wall_shelf']; put('03_便利贴板/wall_shelf.png',s[:2])
for n in ('tool_emotion_scanner','tool_polaroid_camera','tool_coin_jar'): put('08_小仪器/'+n+'.png',P2['tools'][n])
put('03_便利贴板/wall_junction_box.png',P2['junction_box'][:2])
group(0.42,6,0.24,20)                                                   # shelf + instruments stick out a bit more
put('07_传送抽屉/drawer_closed.png',P2['drawer']['pos'])
put('06_电话/phone_desk.png',P2['phone']['pos'])
group(0.34,9,0.34,34)                                                   # drawer + phone stand in front: broad soft shadow
M=np.any([g[0] for g in GROUPS],0)
# rects for anchoring facet vertices
def bb(rel,xy):
    im=L(rel); x0,y0,x1,y1=im.getbbox(); return (xy[0]+x0,xy[1]+y0,xy[0]+x1,xy[1]+y1)
RECTS=[(c[0],c[1],c[0]+c[2],c[1]+c[3]),(p[0],p[1],p[0]+p[2],p[1]+p[3]),(r[0],r[1],r[0]+r[2],r[1]+r[3]+46),
       (s[0],s[1],s[0]+s[2],s[1]+s[3]),tuple(P2['junction_box'][:2])+(P2['junction_box'][0]+P2['junction_box'][2],P2['junction_box'][1]+P2['junction_box'][3]),
       bb('07_传送抽屉/drawer_closed.png',P2['drawer']['pos']),bb('06_电话/phone_desk.png',P2['phone']['pos'])]+\
      [bb('08_小仪器/'+n+'.png',P2['tools'][n]) for n in ('tool_emotion_scanner','tool_polaroid_camera','tool_coin_jar')]
# ---- facet vertices: loose grid + rings anchored on every object ----
pts=[(gx+random.uniform(-12,12),gy+random.uniform(-10,10)) for gy in range(-40,H+40,42) for gx in range(-40,W+40,44)]
for (x0,y0,x1,y1) in RECTS:
    for (cx,cy,sx,sy) in [(x0,y0,-1,-1),(x1,y0,1,-1),(x0,y1,-1,1),(x1,y1,1,1)]:
        pts+= [(cx+sx*3,cy+sy*3),(cx+sx*random.uniform(10,16),cy+sy*random.uniform(9,14))]
    n=max(1,int((x1-x0)//50))
    for k in range(1,n+1):                                             # along the bottom edge (the shadow side)
        X=x0+(x1-x0)*k/(n+1); pts+= [(X+random.uniform(-6,6),y1+random.uniform(6,9)),(X+random.uniform(-10,10),y1+random.uniform(20,28))]
pts=np.array(pts)
tri=Delaunay(pts); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
# ---- light field ----
Y,X=np.mgrid[0:H,0:W].astype(float)
base=0.82-0.75*(Y/H)-0.30*((X-W/2)/(W/2))**2                       # light from the screens above; corners fall off
keep=np.ones((H,W))
for (gm,a,ra,b,rb) in GROUPS:
    sh=nshift(gm.astype(float),(5,2),order=0)>0.5                     # cast down-right (light from above, slightly left)
    d=distance_transform_edt(~(sh|gm))
    keep*=1-np.clip(a*np.exp(-d/ra)+b*np.exp(-d/rb),0,0.9)
F=base-(1-keep)
cent=tri.points[tri.simplices].mean(1)
def sample(cx,cy):
    xi=int(min(W-1,max(0,cx))); yi=int(min(H-1,max(0,cy))); return F[yi,xi]
vis=F[~M]; lo,hi=np.percentile(vis,4),np.percentile(vis,97)       # spread the visible wall over the whole palette
FT={}
for i,(cx,cy) in enumerate(cent):
    v=sample(cx,cy)+random.uniform(-0.05,0.05)                         # small per-facet jitter so neighbours read as separate planes
    FT[i]=int(round((hi-v)/(hi-lo)*(len(WL)-1)))
img=Image.new('RGBA',(W,H)); q=img.load()
contact=distance_transform_edt(~M)
for y in range(H):
    for x in range(W):
        t=FT.get(int(simp[y,x]),3)
        if not M[y,x] and contact[y,x]<=1.5: t+=1
        q[x,y]=WL[max(0,min(len(WL)-1,t))]+(255,)
for _ in range(1400):
    x=random.randrange(W); y=random.randrange(H); r_,g_,b_,_=q[x,y]; k=random.choice([-5,5]); q[x,y]=(max(0,r_+k),max(0,g_+k),max(0,b_+k),255)
img.save(A+'/10_墙/wall_page2.png')
print('wall_page2 ok')
