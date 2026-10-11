"""Shared pixel-art helpers for the 伪人梗 console (user-approved monitor style)."""
import random
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import Delaunay

# user's casing palette (light -> dark) and cool recess tones
P=[(188,185,169),(179,173,157),(169,159,145),(156,142,132),(138,118,115),(116,86,91),(89,62,72)]
RC=[(39,44,56),(55,55,74),(81,72,94)]
SURF=set(P[:4])

def rr_mask(w,h,r):
    m=Image.new('L',(w,h),0); ImageDraw.Draw(m).rounded_rectangle([0,0,w-1,h-1],radius=r,fill=255); return m

def flat_frame(W,H,hx,hy,hw,hh,hr):
    """Casing in the user's structure: square corners, top P0 / sides P1 / bottom P2 + lip P3,
    1px outline P5 (top/left) P6 (bottom/right), cool recess ring, transparent hole."""
    img=Image.new('RGBA',(W,H),P[1]+(255,)); px=img.load()
    for y in range(H):
        for x in range(W):
            c=P[1]
            if y<hy: c=P[0]
            if y>=hy+hh: c=P[2]
            if y>=H-6: c=P[3]
            px[x,y]=c+(255,)
    for x in range(W):
        px[x,0]=P[5]+(255,); px[x,1]=P[0]+(255,); px[x,H-1]=P[6]+(255,); px[x,H-2]=P[4]+(255,)
    for y in range(H):
        px[0,y]=P[5]+(255,); px[1,y]=P[0]+(255,); px[W-1,y]=P[6]+(255,); px[W-2,y]=P[4]+(255,)
    px[W-1,0]=P[5]+(255,); px[0,H-1]=P[5]+(255,)
    # recess ring: 4px around the hole, rounded like the hole
    ring=rr_mask(hw+8,hh+8,hr+4); rm=ring.load()
    for y in range(hh+8):
        for x in range(hw+8):
            if not rm[x,y]: continue
            X,Y=hx-4+x,hy-4+y
            if x<2 or y<2: c=RC[0]
            elif x<4 or y<4: c=RC[1]
            elif x>=hw+6 or y>=hh+6: c=P[3]
            elif x>=hw+4 or y>=hh+4: c=RC[2]
            else: c=RC[1]
            px[X,Y]=c+(255,)
    hole=rr_mask(hw,hh,hr); hm=hole.load()
    for y in range(hh):
        for x in range(hw):
            if hm[x,y]: px[hx+x,hy+y]=(0,0,0,0)
    return img, hole

def texture(img, seed=7, step=10, grain=0.05):
    """Fine low-poly facets + 1px grain on casing surface (anchored to each pixel's base tone)."""
    random.seed(seed); np.random.seed(seed)
    W,H=img.size; px=img.load(); src=img.copy().load()
    surf=np.zeros((H,W),bool)
    for y in range(2,H-2):
        for x in range(2,W-2):
            if src[x,y][3] and src[x,y][:3] in SURF: surf[y,x]=True
    pts=[(gx+random.uniform(-3.5,3.5), gy+random.uniform(-3.5,3.5))
         for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
    tri=Delaunay(np.array(pts))
    yy,xx=np.mgrid[0:H,0:W]
    simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
    cent=tri.points[tri.simplices].mean(1)
    tone={i:int(np.clip(round(0.15+(0.25*cx/W+0.75*cy/H)*1.6+random.choice([-0.55,0,0,0.45])),0,3))
          for i,(cx,cy) in enumerate(cent)}
    for y in range(H):
        for x in range(W):
            if not surf[y,x]: continue
            o=P.index(src[x,y][:3]); f=tone[simp[y,x]]
            v=int(np.clip(round(o*0.55+f*0.45),0,3))
            if abs(v-o)>1: v=o+(1 if v>o else -1)
            px[x,y]=P[v]+(255,)
    for y in range(H):
        for x in range(W):
            if not surf[y,x]: continue
            c=px[x,y][:3]
            if c not in P: continue
            i=P.index(c); r=random.random()
            if r<grain*0.7 and i<3: px[x,y]=P[i+1]+(255,)
            elif r<grain and i>0: px[x,y]=P[i-1]+(255,)
    return img

def groove(img, g=4, bottom_stop=8):
    W,H=img.size; px=img.load()
    for x in range(g,W-g):
        px[x,g]=P[3]+(255,); px[x,g+1]=P[0]+(255,)
    for y in range(g,H-g-bottom_stop):
        px[g,y]=P[3]+(255,); px[g+1,y]=P[0]+(255,); px[W-g-1,y]=P[4]+(255,)

def screw(img,cx,cy):
    px=img.load()
    for dx in range(3):
        for dy in range(3): px[cx+dx,cy+dy]=P[3]+(255,)
    px[cx,cy]=P[0]+(255,)
    for (a,b) in [(1,1),(2,1),(1,2)]: px[cx+a,cy+b]=P[5]+(255,)
    px[cx+2,cy+2]=P[4]+(255,)

def knob(img,kx,ky):
    px=img.load(); shape=[" ### ","#####","#####","#####"," ### "]
    for Y,row in enumerate(shape):
        for X,ch in enumerate(row):
            if ch!='#': continue
            edge=(Y in (0,4)) or (X in (0,4)) or row[max(0,X-1)]==' ' or (X+1<5 and row[X+1]==' ')
            c=P[4]
            if edge: c=P[6] if X+Y>=4 else P[5]
            px[kx+X,ky+Y]=c+(255,)
    px[kx+1,ky+1]=P[1]+(255,); px[kx+2,ky+1]=P[2]+(255,); px[kx+1,ky+2]=P[2]+(255,); px[kx+3,ky+2]=P[0]+(255,)
    for X in (1,2,3): px[kx+X,ky+5]=P[3]+(255,)

def scuffs(img, marks):
    W,H=img.size; px=img.load()
    for (sx,sy,l) in marks:
        for k in range(l):
            x,y=sx+k,sy-k
            if 1<x<W-2 and 1<y<H-2 and px[x,y][:3] in SURF: px[x,y]=P[0]+(255,)

def screen_off(hole, seed=1):
    """Dark glass with CRT-ish darker corners and two clean diagonal reflection streaks."""
    w,h=hole.size; hm=hole.load(); g=Image.new('RGBA',(w,h),(0,0,0,0)); gp=g.load()
    G=[(46,44,60),(52,50,68),(58,57,76),(66,66,86)]
    for y in range(h):
        for x in range(w):
            if not hm[x,y]: continue
            dx=abs(x-w/2)/(w/2); dy=abs(y-h/2)/(h/2); r=max(dx,dy)**3*0.6+(dx*dx+dy*dy)*0.25
            gp[x,y]=(G[3] if r<0.18 else G[2] if r<0.35 else G[1] if r<0.6 else G[0])+(255,)
    for y in range(h):
        for x in range(w):
            if not hm[x,y] or x>60 or y>60 or x<5 or y<5: continue
            s=x+y
            if 20<=s<=23: gp[x,y]=(92,92,116,255)
            elif 28<=s<=29: gp[x,y]=(80,80,104,255)
            elif 24<=s<=27 and x>7 and y>7: gp[x,y]=(70,70,92,255)
    return g

def preview(layers, size, scale, path, bg=(40,34,48)):
    W,H=size; out=Image.new('RGBA',(W+12,H+12),bg+(255,))
    for im,(x,y) in layers: out.alpha_composite(im,(6+x,6+y))
    out.resize((out.width*scale,out.height*scale),Image.NEAREST).convert('RGB').save(path)
