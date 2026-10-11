"""09 桌面：旧木桌（y≥212），木纹+显示器的冷光+生活痕迹；接触阴影单独一层。无边缘。"""
import os, random, math
from PIL import Image, ImageDraw
ART=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D=ART+'/09_桌面'
random.seed(91)
W,Y0=480,212; H=270-Y0
WD=[(140,112,100),(128,100,90),(118,90,82),(108,82,76),(98,74,70),(88,66,64),(80,60,60)]   # warm brown, light->dark
im=Image.new('RGBA',(W,H)); q=im.load()
# planks (no seams drawn: neighbouring planks differ by tone only)
PL=[0,9,21,35,58]
ptone=[2,3,2,3]
for y in range(H):
    pi=max(i for i in range(len(PL)-1) if y>=PL[i])
    for x in range(W):
        t=ptone[pi]
        # screen glow: lighter near the monitors (far edge), darker toward the viewer
        if y<14: t-=1
        if y>40: t+=1
        if y<3: t=5                     # far edge in shadow where the desk meets the wall
        elif y<5: t=4
        q[x,y]=WD[max(0,min(6,t))]+(255,)
# cool glow pools in front of the two screens (subtle)
def glow(cx,cy,rx,ry,tint):
    for y in range(H):
        for x in range(W):
            d=((x-cx)/rx)**2+((y-cy)/ry)**2
            if d<1 and y>=4:
                r,g,b,a=q[x,y]; k=0.12*(1-d)
                q[x,y]=(round(r+(tint[0]-r)*k),round(g+(tint[1]-g)*k),round(b+(tint[2]-b)*k),255)
glow(113,6,130,26,(170,180,210)); glow(305,6,90,22,(180,180,220))
# wood grain: long thin streaks one tone off
for _ in range(900):
    x=random.randrange(W); y=random.randrange(5,H); L=random.randint(6,26)
    r,g,b,a=q[x,y]; s=random.choice([-6,6])
    for k in range(L):
        if x+k<W:
            r_,g_,b_,_=q[x+k,y]; q[x+k,y]=(max(0,min(255,r_+s)),max(0,min(255,g_+s)),max(0,min(255,b_+s)),255)
# knots
for (kx,ky) in [(150,30),(420,48),(60,52)]:
    for y in range(-2,3):
        for x in range(-4,5):
            if (x/4)**2+(y/2)**2<=1 and 0<=kx+x<W and 0<=ky+y<H:
                r,g,b,a=q[kx+x,ky+y]; q[kx+x,ky+y]=(r-10,g-9,b-8,255)
# coffee ring (between the PC case and the drawer)
cx,cy=332,9
for t in range(0,360,3):
    a=math.radians(t); x=round(cx+8*math.cos(a)); y=round(cy+3*math.sin(a))
    r,g,b,_=q[x,y]; q[x,y]=(r-12,g-12,b-10,255)
    if t%9==0 and 0<=x+1<W: r,g,b,_=q[x+1,y]; q[x+1,y]=(r-6,g-6,b-5,255)
# a few light scratches
for (sx,sy,L,dy) in [(30,20,9,0),(240,40,7,-1),(400,24,6,0),(460,44,8,1)]:
    for k in range(L):
        y=sy+(k*dy)//4
        r,g,b,_=q[sx+k,y]; q[sx+k,y]=(r+14,g+12,b+10,255)
im.save(D+'/desk.png')
# ---------- contact shadows (separate, soft, purple, translucent; full canvas) ----------
sh=Image.new('RGBA',(480,270),(0,0,0,0)); sq=sh.load()
SC=(46,34,56)
def band(x0,x1,y,h,a):
    for yy in range(y,y+h):
        for x in range(x0,x1):
            if 0<=x<480 and 0<=yy<270: sq[x,yy]=SC+(a if yy==y else a//2,)
band(8,220,221,3,70)       # under the CCTV monitor
band(226,384,212,2,70)     # under the PC case
band(14,197,263,3,60)      # under the console
band(272,384,258,3,60)     # under the drawer housing
for (x0,x1,y) in [(398,428,246),(432,456,244),(456,472,254)]: band(x0,x1,y,2,55)   # back-row tools
sh.save(D+'/desk_contact_shadows.png')
print('ok')
