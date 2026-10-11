import sys, random
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import Delaunay
D=sys.argv[1]
random.seed(7); np.random.seed(7)
u=Image.open(D+'/monitor_frame.png').convert('RGBA'); W,H=u.size
P=[(188,185,169),(179,173,157),(169,159,145),(156,142,132),(138,118,115),(116,86,91),(89,62,72)]
SURF=set(P[:4])
src=u.load()
img=u.copy(); px=img.load()
# surface mask: bezel pixels at least 2px from outer edge, current colour in surface tones
surf=np.zeros((H,W),bool)
for y in range(2,H-2):
    for x in range(2,W-2):
        if src[x,y][3] and src[x,y][:3] in SURF: surf[y,x]=True
# keep the bottom lip band shape: rows >= 180 stay darker
# --- facets over a jittered grid ---
pts=[]
step=10
for gy in range(-step, H+step, step):
    for gx in range(-step, W+step, step):
        pts.append((gx+random.uniform(-3.5,3.5), gy+random.uniform(-3.5,3.5)))
pts+= [(0,0),(W,0),(0,H),(W,H)]
tri=Delaunay(np.array(pts))
yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
# tone per facet: light from upper-left, bottom bezel darker
cent=tri.points[tri.simplices].mean(1)
tone={}
for i,(cx,cy) in enumerate(cent):
    t=0.25*cx/W + 0.75*cy/H
    v=0.15 + t*1.6 + random.choice([-0.55,0,0,0.45])
    tone[i]=int(np.clip(round(v),0,3))
# the user's layout: top bezel bright, bottom band darker -> respect original tone as anchor
for y in range(H):
    for x in range(W):
        if not surf[y,x]: continue
        orig=P.index(src[x,y][:3])
        f=tone[simp[y,x]]
        v=int(np.clip(round((orig*0.55+f*0.45)),0,3))
        if abs(v-orig)>1: v=orig+(1 if v>orig else -1)
        px[x,y]=P[v]+(255,)
# --- grain: sparse 1px speckles one step darker / lighter ---
for y in range(H):
    for x in range(W):
        if not surf[y,x]: continue
        r=random.random(); c=px[x,y][:3]; i=P.index(c) if c in P else None
        if i is None: continue
        if r<0.035 and i<3: px[x,y]=P[i+1]+(255,)
        elif r<0.05 and i>0: px[x,y]=P[i-1]+(255,)
d=ImageDraw.Draw(img)
def put(x,y,c): px[x,y]=c+(255,)
# --- molded groove 4px inside the outer edge (engraved line) ---
g=4
for x in range(g,W-g):
    put(x,g,P[3]); put(x,g+1,P[0]) if surf[g+1,x] else None
for y in range(g,H-g-8):
    put(g,y,P[3]); put(g+1,y,P[0])
    put(W-g-1,y,P[4])
# --- vents: deeper slots ---
for i in range(8):
    x=W//2-28+i*8
    for xx_ in range(x,x+5):
        put(xx_,7,P[5]); put(xx_,8,P[6]); put(xx_,9,P[0])
    put(x-1,7,P[3]); put(x-1,8,P[3])
# --- screws with cross slot ---
for cx,cy in [(8,8),(W-11,8),(8,H-14),(W-11,H-14)]:
    for dx in range(3):
        for dy in range(3): put(cx+dx,cy+dy,P[3])
    put(cx,cy,P[0]); put(cx+1,cy+1,P[5]); put(cx+2,cy+1,P[5]); put(cx+1,cy+2,P[5]); put(cx+2,cy+2,P[4])
# --- bottom bezel details (y ~ 171-180) ---
by=176
# asset tag sticker with tiny text + barcode
d.rectangle([12,by-1,42,by+5],fill=(206,203,188,255)); d.rectangle([12,by-1,42,by+5],outline=P[3]+(255,))
put(12,by-1,P[2]); put(42,by+5,P[4])
for x in range(14,24,2): put(x,by+1,P[5])
for x in range(14,22): put(x,by+3,P[4]) if x%3 else None
for i,x in enumerate(range(26,41)):
    if i%3!=2: d.line([x,by,x,by+4],fill=P[6]+(255,)) if i%2==0 else d.line([x,by+1,x,by+4],fill=P[5]+(255,))
# knobs (5x5 round): dark body, rim, highlight, notch
shape=[" ### ","#####","#####","#####"," ### "]
for kx in [W//2-12,W//2+6]:
    for Y,row in enumerate(shape):
        for X,ch in enumerate(row):
            if ch!='#': continue
            edge = (Y in (0,4)) or (X in (0,4)) or (row[max(0,X-1)]==' ') or (X+1<5 and row[X+1]==' ')
            c = P[4]
            if edge: c = P[6] if X+Y>=4 else P[5]
            put(kx+X,by+Y,c)
    put(kx+1,by+1,P[1]); put(kx+2,by+1,P[2]); put(kx+1,by+2,P[2])   # highlight
    put(kx+3,by+2,P[0])                                             # white notch
    put(kx+1,by+5,P[3]); put(kx+2,by+5,P[3]); put(kx+3,by+5,P[3])   # cast shadow
# speaker grille dots
for gy in range(by,by+5,2):
    for gx in range(120+(gy//2)%2,152,3): put(gx,gy,P[5]); put(gx+1,gy+1,P[1]) if gy+1<by+5 else None
# LED socket + power button
lx=W-24
d.rectangle([lx-1,by,lx+3,by+4],fill=P[4]+(255,)); d.rectangle([lx,by+1,lx+2,by+3],fill=(82,63,63,255)); put(lx,by+1,(109,91,89))
bx=W-18
d.rectangle([bx,by,bx+6,by+4],fill=P[5]+(255,)); d.rectangle([bx,by,bx+5,by+3],fill=P[2]+(255,))
d.line([bx,by,bx+5,by],fill=P[0]+(255,)); put(bx,by+1,P[0])
# --- wear: a few short scuffs on the lower/left bezel ---
for (sx,sy,l) in [(20,150,3),(160,178,4),(178,60,3),(6,120,2),(60,180,3)]:
    for k in range(l):
        if 0<sx+k<W-1 and 0<sy-k<H-1 and px[sx+k,sy-k][:3] in SURF: put(sx+k,sy-k,P[0])
# dust specks in recess top corners (dark, on recess colours)
for (x,y) in [(16,17),(17,16),(168,17),(18,168)]:
    if px[x,y][3]: put(x,y,(30,33,44))
img.save(D+'/monitor_frame_v2.png')
# preview: user's vs v2, with off glass
g_=Image.open(D+'/monitor_screen_off.png').convert('RGBA')
k=4
def comp(fr):
    bg=Image.new('RGBA',(W+12,H+12),(40,34,48,255)); bg.alpha_composite(g_,(6+15,6+15)); bg.alpha_composite(fr,(6,6))
    return bg.resize((bg.width*k,bg.height*k),Image.NEAREST)
a=comp(u); b=comp(img)
out=Image.new('RGB',(a.width*2+16,a.height),(20,18,26)); out.paste(a.convert('RGB'),(0,0)); out.paste(b.convert('RGB'),(a.width+16,0))
out.save(D+'/预览_v2对比_4x.png')
img.crop((0,140,110,186)).resize((110*8,46*8),Image.NEAREST).convert('RGB').save(D+'/预览_v2细节_8x.png')
print('ok')
