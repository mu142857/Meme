"""按「布局_v2」重画全部已定素材：监控屏 214、档案电脑 158、主机 158×30、三块板 82 宽，以及后壳/阴影/线。"""
import sys, os, math, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from pixkit import P, RC, rr_mask, flat_frame, texture, groove, screw, knob, scuffs, screen_off
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.spatial import Delaunay
ART=os.path.dirname(HERE)
M1=ART+'/01_监控屏'; M2=ART+'/02_档案电脑'; B3=ART+'/03_便利贴板'; C4=ART+'/04_主机'
FONT='/Users/jiamulin/Desktop/程序programs/小游戏/Linger/house-rules/Shared/PixelFont.ttf'
CROP=HERE+'/素材裁切'
CW,CH=480,270; DESK_Y=212
# ---- layout ----
MX,MY,MW=6,7,214; MB=15; MSW=MW-2*MB                     # CCTV, screen 184
AX,AY,AW=226,22,158; AB=8; ACH=16; ASW=AW-2*AB; ASH=AW-AB-ACH   # archive, screen 142x134
KX,KY,KW,KH=226,180,158,32                               # pc case
BOARD_STRIP=(392,10,82,29); BOARD_RAIL=(392,46,82,27); BOARD_TALL=(392,80,82,126)
C=[(186,182,192),(174,169,182),(162,155,171),(148,140,158),(128,118,140),(106,86,104),(80,62,82)]
CS=set(C[:4])
def cv(): return Image.new('RGBA',(CW,CH),(0,0,0,0))
def putp(px,x,y,c,a=255,w=None,h=None):
    W_,H_=(w,h) if w else (CW,CH)
    if 0<=x<W_ and 0<=y<H_: px[x,y]=c+(a,)

# ======================= 01 CCTV monitor =======================
W=H=MW
img,hole=flat_frame(W,H,MB,MB,MSW,MSW,8)
texture(img,seed=7); groove(img)
px=img.load(); d=ImageDraw.Draw(img)
def put(x,y,c): px[x,y]=c+(255,)
for i in range(9):                                       # vents
    x=W//2-34+i*8
    for xx in range(x,x+5): put(xx,7,P[5]); put(xx,8,P[6]); put(xx,9,P[0])
    put(x-1,7,P[3]); put(x-1,8,P[3])
for (cx,cy) in [(8,8),(W-11,8),(8,H-14),(W-11,H-14)]: screw(img,cx,cy)
by=H-10
d.rectangle([14,by-1,48,by+5],fill=(206,203,188,255)); d.rectangle([14,by-1,48,by+5],outline=P[3]+(255,))  # asset tag
for x in range(16,26,2): put(x,by+1,P[5])
for x in range(16,24):
    if x%3: put(x,by+3,P[4])
for i,x in enumerate(range(30,47)):
    if i%3!=2:
        if i%2==0: d.line([x,by,x,by+4],fill=P[6]+(255,))
        else: d.line([x,by+1,x,by+4],fill=P[5]+(255,))
knob(img,W//2-14,by); knob(img,W//2+8,by)
for gy in range(by,by+5,2):                              # speaker grille
    for gx in range(int(W*0.64)+(gy//2)%2,int(W*0.82),3):
        put(gx,gy,P[5])
        if gy+1<by+5: put(gx+1,gy+1,P[1])
lx=W-26
d.rectangle([lx-1,by,lx+3,by+4],fill=P[4]+(255,)); d.rectangle([lx,by+1,lx+2,by+3],fill=(82,63,63,255)); put(lx,by+1,(109,91,89))
bx=W-19
d.rectangle([bx,by,bx+6,by+4],fill=P[5]+(255,)); d.rectangle([bx,by,bx+5,by+3],fill=P[2]+(255,))
d.line([bx,by,bx+5,by],fill=P[0]+(255,)); put(bx,by+1,P[0])
scuffs(img,[(22,170,3),(185,206,4),(206,70,3),(6,140,2),(70,206,3)])
for (x,y) in [(16,17),(17,16),(196,17),(18,196)]:
    if px[x,y][3]: put(x,y,(30,33,44))
img.save(M1+'/monitor_frame.png')
Image.new('RGBA',(3,3),(126,214,152,255)).save(M1+'/monitor_led_on.png')
MON_LED=(MX+lx,MY+by+1)
moff=screen_off(hole); moff.save(M1+'/monitor_screen_off.png')
mframe=img

# ======================= 02 archive monitor =======================
W=H=AW; HX=HY=AB; HW=ASW; HH=ASH
img=Image.new('RGBA',(W,H),C[1]+(255,)); px=img.load()
def put(x,y,c): px[x,y]=c+(255,)
for y in range(H):
    for x in range(W):
        c=C[1]
        if y>=HY+HH: c=C[2]
        if y>=H-4: c=C[3]
        put(x,y,c)
for x in range(2,W-2): put(x,HY+HH+2,C[4]); put(x,HY+HH+3,C[0])
for x in range(W): put(x,0,C[5]); put(x,1,C[0]); put(x,H-1,C[6]); put(x,H-2,C[4])
for y in range(H): put(0,y,C[5]); put(1,y,C[0]); put(W-1,y,C[6]); put(W-2,y,C[4])
put(W-1,0,C[5]); put(0,H-1,C[5])
random.seed(21); np.random.seed(21)
step=14
pts=[(gx+random.uniform(-4,4),gy+random.uniform(-4,4)) for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
shift={i:random.choice([-1,0,0,0,0,1]) for i in range(len(tri.simplices))}
src=img.copy().load()
for y in range(3,H-3):
    for x in range(3,W-3):
        c=src[x,y][:3]
        if c in CS: put(x,y,C[max(0,min(3,C.index(c)+shift[simp[y,x]]))])
for y in range(3,H-3):
    for x in range(3,W-3):
        c=px[x,y][:3]
        if c in CS:
            i=C.index(c); r=random.random()
            if r<0.018 and i<3: put(x,y,C[i+1])
            elif r<0.028 and i>0: put(x,y,C[i-1])
for y in range(HY-2,HY+HH+2):
    for x in range(HX-2,HX+HW+2):
        if x in (HX-2,HX+HW+1) or y in (HY-2,HY+HH+1): put(x,y,RC[1])
        elif x==HX-1 or y==HY-1: put(x,y,RC[0])
        elif x==HX+HW or y==HY+HH: put(x,y,RC[2])
ahole=rr_mask(HW,HH,2); ahm=ahole.load()
for y in range(HH):
    for x in range(HW):
        if ahm[x,y]: px[HX+x,HY+y]=(0,0,0,0)
cy=HY+HH+6
for i,col in enumerate([(196,132,140),(206,170,112),(150,176,140),(132,140,190)]):
    for x in range(8,15): put(x,cy+i,col)
for y in range(cy,cy+4): put(7,y,C[4])
for x in range(18,34,2): put(x,cy+1,C[4]); put(x,cy+2,C[0])
# brightness / contrast knobs (instead of a floppy: the case has the drive now)
def sknob(kx):
    for (a,b) in [(1,0),(2,0),(0,1),(3,1),(0,2),(3,2),(1,3),(2,3)]: put(kx+a,cy+b,C[5])
    put(kx+1,cy+1,C[1]); put(kx+2,cy+1,C[2]); put(kx+1,cy+2,C[2]); put(kx+2,cy+2,C[3]); put(kx+2,cy,C[0])
for kx in (60,68,76): sknob(kx)
for x in range(84,92,2): put(x,cy+1,C[4])
LA=(W-36,cy+1); LB=(W-31,cy+1)
for lx_ in (W-36,W-31):
    for y in range(cy,cy+4):
        for x in range(lx_-1,lx_+3): put(x,y,C[4])
put(W-36,cy+1,(82,63,63)); put(W-35,cy+1,(82,63,63)); put(W-36,cy+2,(70,56,56)); put(W-35,cy+2,(70,56,56))
put(W-31,cy+1,(96,74,60)); put(W-30,cy+1,(96,74,60)); put(W-31,cy+2,(84,64,52)); put(W-30,cy+2,(84,64,52))
for y in range(cy-1,cy+5):
    for x in range(W-22,W-13): put(x,y,C[5])
for y in range(cy,cy+4):
    for x in range(W-21,W-14): put(x,y,C[2])
for x in range(W-21,W-14): put(x,cy,C[0])
put(W-21,cy+1,C[0]); put(W-18,cy+2,C[5])
img.save(M2+'/archive_frame.png'); aframe=img
Image.new('RGBA',(2,2),(126,214,152,255)).save(M2+'/archive_led_power_on.png')
Image.new('RGBA',(2,2),(232,178,96,255)).save(M2+'/archive_led_disk_on.png')
g=Image.new('RGBA',(HW,HH),(0,0,0,0)); gp=g.load(); G=[(44,44,60),(50,50,68),(56,56,76),(62,63,84)]
for y in range(HH):
    for x in range(HW):
        if not ahm[x,y]: continue
        dx=abs(x-HW/2)/(HW/2); dy=abs(y-HH/2)/(HH/2); r=max(dx,dy)**4*0.7+(dx*dx+dy*dy)*0.15
        gp[x,y]=(G[3] if r<0.15 else G[2] if r<0.32 else G[1] if r<0.55 else G[0])+(255,)
for y in range(5,50):
    for x in range(5,50):
        s=x+y
        if 18<=s<=20: gp[x,y]=(86,86,110,255)
        elif s==24: gp[x,y]=(74,74,98,255)
g.save(M2+'/archive_screen_off.png'); aoff=g

# ---- archive UI (14号, rows 16px) ----
NAVY=(64,60,110); NAVY2=(52,48,92); TITLE=(74,70,124); TITLEL=(96,92,146)
WIN=(176,184,190); WIN2=(170,178,184); WINL=(204,210,214); WINS=(132,142,152)
ROW_A=(204,209,212); ROW_B=(192,198,202); FIELD=(222,226,228)
CARD=(78,88,152); CARD2=(74,83,145); CARDL=(104,116,178); CARDS=(58,64,118)
def base():
    im=Image.new('RGBA',(HW,HH)); p=im.load()
    for y in range(HH):
        for x in range(HW): p[x,y]=(WIN if y%2==0 else WIN2)+(255,)
    return im
def bout(d,x0,y0,x1,y1,fill=WIN):
    d.rectangle([x0,y0,x1,y1],fill=fill+(255,)); d.line([x0,y0,x1,y0],fill=WINL+(255,)); d.line([x0,y0,x0,y1],fill=WINL+(255,))
    d.line([x0,y1,x1,y1],fill=WINS+(255,)); d.line([x1,y0,x1,y1],fill=WINS+(255,))
def bin_(d,x0,y0,x1,y1,fill=FIELD):
    d.rectangle([x0,y0,x1,y1],fill=fill+(255,)); d.line([x0,y0,x1,y0],fill=WINS+(255,)); d.line([x0,y0,x0,y1],fill=WINS+(255,))
    d.line([x0,y1,x1,y1],fill=WINL+(255,)); d.line([x1,y0,x1,y1],fill=WINL+(255,))
def title(im,d):
    p=im.load()
    for y in range(0,15):
        for x in range(HW): p[x,y]=(TITLE if y%2==0 else NAVY)+(255,)
    d.line([0,0,HW-1,0],fill=TITLEL+(255,)); d.line([0,14,HW-1,14],fill=NAVY2+(255,))
    bx=HW-12; bout(d,bx,3,bx+9,11)
    for k in range(5): p[bx+2+k,4+k]=NAVY+(255,); p[bx+6-k,4+k]=NAVY+(255,)
def finish(im):
    p=im.load()
    for y in range(HH):
        for x in range(HW):
            if not ahm[x,y]: p[x,y]=(0,0,0,0)
    return im
L=base(); d=ImageDraw.Draw(L); p=L.load(); title(L,d)
SBX1=HW-38
bin_(d,3,17,SBX1,31)
for (a,b) in [(1,0),(2,0),(3,0),(0,1),(4,1),(0,2),(4,2),(0,3),(4,3),(1,4),(2,4),(3,4),(5,5),(6,6)]: p[6+a,20+b]=NAVY+(255,)
bout(d,SBX1+3,17,HW-4,31)
LX1=HW-13; ROWH=16; ROWS=[35+i*ROWH for i in range(5)]; LY1=ROWS[-1]+ROWH
bin_(d,3,34,LX1,LY1,ROW_A)
for i,y0 in enumerate(ROWS):
    d.rectangle([4,y0,LX1-1,y0+ROWH-1],fill=(ROW_A if i%2==0 else ROW_B)+(255,))
    d.rectangle([6,y0+1,19,y0+14],fill=WINS+(255,)); d.line([6,y0+1,19,y0+1],fill=NAVY+(255,)); d.line([6,y0+1,6,y0+14],fill=NAVY+(255,))
SX0=HW-10; SX1=HW-3
bin_(d,SX0,34,SX1,LY1,WIN2); bout(d,SX0,34,SX1,41); bout(d,SX0,LY1-7,SX1,LY1)
for (x,y) in [(SX0+3,36),(SX0+4,36),(SX0+2,37),(SX0+5,37),(SX0+1,38),(SX0+6,38)]: p[x,y]=NAVY+(255,)
for (x,y) in [(SX0+1,LY1-4),(SX0+6,LY1-4),(SX0+2,LY1-3),(SX0+5,LY1-3),(SX0+3,LY1-2),(SX0+4,LY1-2)]: p[x,y]=NAVY+(255,)
bout(d,SX0,43,SX1,72)
for y in (55,57,59): d.line([SX0+2,y,SX1-2,y],fill=WINS+(255,))
bin_(d,3,LY1+3,HW-4,HH-2,WIN2)
finish(L).save(M2+'/archive_ui_list.png')
R=Image.new('RGBA',(LX1-4,ROWH),CARD+(255,)); rd=ImageDraw.Draw(R); rd.line([0,0,LX1-5,0],fill=CARDL+(255,)); rd.line([0,ROWH-1,LX1-5,ROWH-1],fill=CARDS+(255,))
R.save(M2+'/archive_ui_row_selected.png')
Image.new('RGBA',(1,12),NAVY+(255,)).save(M2+'/archive_ui_caret.png')
Tt=base(); d=ImageDraw.Draw(Tt); p=Tt.load(); title(Tt,d)
bout(d,2,3,15,11)
for (x,y) in [(6,7),(7,6),(7,8),(8,5),(8,9)]: p[x,y]=NAVY+(255,)
for x in range(9,13): p[x,7]=NAVY+(255,)
DE=10; y0c,y1c=17,80
for y in range(y0c,y1c+1):
    for x in range(2,HW-2):
        if y-y0c<DE and x>HW-3-DE+(y-y0c): continue
        p[x,y]=(CARD if y%2==0 else CARD2)+(255,)
for x in range(2,HW-2-DE): p[x,y0c]=CARDL+(255,)
for y in range(y0c,y1c+1): p[2,y]=CARDL+(255,)
for x in range(2,HW-2): p[x,y1c]=CARDS+(255,)
for y in range(y0c+DE,y1c+1): p[HW-3,y]=CARDS+(255,)
for k in range(DE):
    for x in range(HW-2-DE,HW-2-DE+k+1): p[x,y0c+k]=CARDL+(255,)
    p[HW-2-DE+k,y0c+k]=CARDS+(255,)
for x in range(HW-2-DE,HW-2): p[x,y0c+DE]=CARDS+(255,)
random.seed(5)
for y in range(y0c+1,y1c):
    for x in range(3,HW-3):
        if p[x,y][:3] in (CARD,CARD2) and random.random()<0.03: p[x,y]=(CARDS if random.random()<0.6 else CARDL)+(255,)
PH=(5,19,48,77)
d.rectangle(list(PH),fill=(150,162,172,255)); d.rectangle(list(PH),outline=(40,40,70,255))
for (cx,cy_,dx,dy) in [(PH[0]+1,PH[1]+1,1,1),(PH[2]-1,PH[1]+1,-1,1),(PH[0]+1,PH[3]-1,1,-1),(PH[2]-1,PH[3]-1,-1,-1)]:
    for k in range(3):
        for j in range(3-k): p[cx+dx*j,cy_+dy*k]=(214,220,232,255)
FROWS=[18,33,48,63]; FX=54
for yb in FROWS:
    for x in range(FX,HW-4):
        if x%2==0: p[x,yb+14]=CARDS+(255,)
tw=(HW-6)//3; TABS=[(3,3+tw-1),(3+tw+1,3+2*tw),(3+2*tw+2,HW-4)]
for i,(a,b) in enumerate(TABS):
    if i==0:
        d.rectangle([a,83,b,96],fill=WINL+(255,)); d.line([a,83,b,83],fill=(232,236,238,255)); d.line([a,83,a,96],fill=(232,236,238,255)); d.line([b,83,b,96],fill=WINS+(255,))
    else: bout(d,a,84,b,96)
bin_(d,3,97,HW-4,HH-2)
for yb in (113,129):
    for x in range(6,HW-6):
        if x%3==0: p[x,yb]=(200,206,210,255)
finish(Tt).save(M2+'/archive_ui_detail.png')
font=ImageFont.truetype(FONT,14); top=font.getbbox('馆')[1]
def text(im,x,y,s,c):
    m=Image.new('L',im.size,0); dm=ImageDraw.Draw(m); dm.fontmode='1'; dm.text((x,y-top+1),s,font=font,fill=255)
    im.paste(Image.new('RGBA',im.size,c+(255,)),(0,0),m)
def thumb(n,box,s=12): return Image.open(CROP+'/'+n).crop(box).convert('RGBA').resize((s,s),Image.LANCZOS)
WH=(238,240,242)
lp=L.copy(); text(lp,4,0,'馆藏检索',WH); text(lp,15,17,'刀盾',NAVY); lp.alpha_composite(Image.open(M2+'/archive_ui_caret.png'),(44,18)); text(lp,SBX1+7,17,'检索',NAVY)
items=[('我的刀盾','c_daodun.png',(95,20,215,140)),('胆子真是肥嘟嘟','c_daishu.png',(0,25,130,145)),('牛来','c_niulai.png',(0,25,140,140)),('大狗叫','c_dagou.png',(110,0,245,137)),('叮咚鸡',None,None)]
for i,(n,f,b) in enumerate(items):
    y0=ROWS[i]
    if i==0: lp.alpha_composite(R,(4,y0))
    if f: lp.alpha_composite(thumb(f,b),(7,y0+2))
    text(lp,23,y0+1,n,WH if i==0 else NAVY)
text(lp,6,LY1+4,'共 8 条',NAVY)
dp=Tt.copy(); text(dp,19,0,'No.0213',WH)
dp.alpha_composite(Image.open(CROP+'/c_daodun.png').crop((110,20,200,135)).convert('RGBA').resize((PH[2]-PH[0]-1,PH[3]-PH[1]-1),Image.LANCZOS),(PH[0]+1,PH[1]+1))
for yb,s in zip(FROWS,['我的刀盾','2026.02','空耳·AI','刀 · 盾']): text(dp,FX,yb,s,WH)
for (a,b),s in zip(TABS,['档案','备注','数值']): text(dp,a+(b-a)//2-14,83,s,NAVY)
for y,s in zip((99,115),['口头禅：我的刀盾？','热度：37.5~38.5℃']): text(dp,6,y,s,NAVY)
lp.save(M2+'/_示例_列表页.png'); dp.save(M2+'/_示例_详情页.png')

# ======================= 04 PC case =======================
exec(open(HERE+'/_pc_case_body.py').read())

# ======================= 03 boards =======================
exec(open(HERE+'/_boards_body.py').read())

# ======================= depth layers =======================
exec(open(HERE+'/_depth_body.py').read())
print('ok')
