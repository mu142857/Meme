"""第一页（显示屏页）：两台显示器占满屏幕。监控屏下边框嵌控制条（对讲机/读数窗/旋钮/归档/封存/指示灯）。
档案电脑 + 主机在右边。画法沿用定稿：直角、旧卡其+梅子描边（监控屏）/冷灰紫（电脑）、冷色凹槽、细纹理；控制件无边缘。"""
import sys, os, math, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from pixkit import P, RC, rr_mask, flat_frame, texture, groove, screw, screen_off, scuffs
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.spatial import Delaunay
ART=os.path.dirname(HERE); M1=ART+'/01_监控屏'; M2=ART+'/02_档案电脑'; C4=ART+'/04_主机'
FONT='/Users/jiamulin/Desktop/程序programs/小游戏/Linger/house-rules/Shared/PixelFont.ttf'; CROP=HERE+'/素材裁切'
CW,CH=480,270
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
# ---------------- layout ----------------
MX,MY,MW,MH=2,2,270,266; MB=14; MCHIN=40; MSW=MW-2*MB; MSH=MH-MB-MCHIN      # screen 242x212
AX,AY,AW,AH=272,2,206,218; AB=8; ACH=16; ASW=AW-2*AB; ASH=AH-AB-ACH          # screen 190x194
KX,KY,KW,KH=272,220,206,48
C=[(186,182,192),(174,169,182),(162,155,171),(148,140,158),(128,118,140),(106,86,104),(80,62,82)]; CS=set(C[:4])
# =====================================================================================
# 01 CCTV monitor with control strip in the chin
# =====================================================================================
img,hole=flat_frame(MW,MH,MB,MB,MSW,MSH,8)
texture(img,seed=7); groove(img,4,MCHIN-4)
px=img.load(); d=ImageDraw.Draw(img)
def put(x,y,c): px[x,y]=c+(255,)
def rect(x0,y0,x1,y1,c,im=None): ImageDraw.Draw(im or img).rectangle([x0,y0,x1,y1],fill=c+(255,))
for i in range(10):
    x=MW//2-38+i*8
    for xx in range(x,x+5): put(xx,7,P[5]); put(xx,8,P[6]); put(xx,9,P[0])
    put(x-1,7,P[3]); put(x-1,8,P[3])
for (cx,cy) in [(6,6),(MW-9,6),(6,MH-7),(MW-9,MH-7)]: screw(img,cx,cy)
TOPC=MB+MSH+5                  # first row of the control strip (below the recess ring)
def recess(x0,y0,x1,y1,fill=P[3],im=None):
    rect(x0,y0,x1,y1,fill,im); rect(x0,y0,x1,y0+1,P[5],im); rect(x0,y0,x0+1,y1,P[5],im)
    rect(x0,y1,x1,y1,P[0],im); rect(x1,y0,x1,y1,P[0],im)
y0=TOPC+2; y1=MH-8
# intercom grille + push-to-talk
recess(14,y0,38,y1)
for y in range(y0+3,y1-1,2):
    for x in range(17,36,2): put(x+(y//2)%2,y,P[6])
PTT=(42,y0+3,54,y1-3)
rect(42,y0+3,54,y1-3,(214,210,196)); rect(42,y0+3,54,y0+4,(236,232,220)); rect(42,y1-5,54,y1-3,(170,164,150)); rect(53,y0+3,54,y1-3,(186,180,166))
MIC=[(0,0),(-1,1),(0,1),(1,1),(-1,2),(0,2),(1,2),(-1,3),(0,3),(1,3),(-2,2),(2,2),(-2,3),(2,3),(-1,4),(0,4),(1,4),(0,5),(-1,6),(0,6),(1,6)]
for (a,b) in MIC: put(48+a,y0+6+b,P[5])
# readout window
recess(60,y0,168,y0+16,P[5])
rect(62,y0+2,166,y0+14,(28,34,32)); rect(62,y0+2,166,y0+2,(20,24,24))
DISP=(63,y0+3,165,y0+13)
# lamps under the readout
LAMPS=[(64,y1-3),(72,y1-3),(80,y1-3)]
for (x,y) in LAMPS: rect(x-1,y-1,x+4,y+1,P[5])
# knobs
def knob(cx,cy,r=5.5,im=None):
    qq=(im or img).load()
    for yy in range(-7,8):
        for xx in range(-7,8):
            dd=math.hypot(xx,yy)
            if dd<=r: qq[cx+xx,cy+yy]=((96,90,108) if xx+yy<-2 else (54,48,66) if xx+yy>3 else (70,64,84))+(255,)
    qq[cx,cy-4]=(214,212,220,255); qq[cx,cy-3]=(176,174,186,255)
    for a in range(0,360,45):
        t=math.radians(a-90); qq[cx+round((r+2.5)*math.cos(t)),cy+round((r+2.5)*math.sin(t))]=P[4]+(255,)
KY_=(y0+y1)//2
knob(178,KY_); knob(194,KY_)
# archive key
G=[(152,208,166),(124,186,142),(102,162,120),(78,128,94),(58,98,72)]
AK=(204,y0,228,y1)
recess(*AK,P[4])
def akey(im,down=False):
    o=1 if down else 0; dd=ImageDraw.Draw(im); x0,y0_,x1,y1_=AK[0]+3,AK[1]+3,AK[2]-3,AK[3]-4
    dd.rectangle([x0,y0_+o,x1,y1_+o],fill=G[1]+(255,)); dd.rectangle([x0,y0_+o,x1,y0_+1+o],fill=G[0]+(255,))
    dd.rectangle([x1-1,y0_+o,x1,y1_+o],fill=G[2]+(255,)); dd.rectangle([x0,y1_-1+o,x1,y1_+o],fill=G[2]+(255,))
    if not down: dd.rectangle([x0+1,y1_+1,x1,y1_+2],fill=G[4]+(255,))
    cx=(x0+x1)//2; cy=(y0_+y1_)//2
    dd.line([(cx-6,cy+o),(cx-2,cy+4+o),(cx+6,cy-4+o)],fill=(236,244,236,255),width=2)
akey(img)
# seal: red mushroom under hazard flip-cover
RED=[(240,150,156),(214,98,110),(178,66,82),(140,50,66),(108,40,54)]
SK=(232,y0-1,MW-12,y1)
recess(*SK,P[4])
SCX=(SK[0]+SK[2])//2; SCY=(SK[1]+SK[3])//2
def seal(im,down=False):
    qq=im.load(); o=1 if down else 0
    for yy in range(-9,10):
        for xx in range(-10,11):
            e=(xx/9.5)**2+(yy/8.5)**2
            if e<=1:
                c=RED[1]
                if xx+yy>4 and e>0.55: c=RED[3]
                elif xx+yy>0: c=RED[2]
                if xx<-3 and yy<-3 and e<0.45: c=RED[0]
                qq[SCX+xx,SCY+yy+o]=c+(255,)
def cover(im,closed=True):
    qq=im.load(); YL=(226,196,96); BK=(84,74,86); HL=(246,226,152); SH=(176,150,76)
    x0,y0_,x1,y1_=SK[0]+2,SK[1]+2,SK[2]-2,SK[3]-2
    if closed:
        for y in range(y0_,y1_+1):
            for x in range(x0,x1+1): qq[x,y]=(YL if ((x+y)//5)%2==0 else BK)+(255,)
        for x in range(x0,x1+1): qq[x,y0_]=HL+(255,); qq[x,y1_]=SH+(255,)
        for y in range(y0_,y1_+1): qq[x1,y]=SH+(255,)
        lx,ly=SCX-6,SCY-5
        for y in range(ly,ly+12):
            for x in range(lx,lx+13): qq[x,y]=(232,228,214,255)
        for x in range(lx,lx+13): qq[x,ly]=(250,248,240,255); qq[x,ly+11]=(206,200,186,255)
        for (a,b) in [(4,2),(5,1),(6,1),(7,1),(8,2),(4,3),(8,3),(4,4),(8,4)]: qq[lx+a,ly+b]=BK+(255,)
        for y in range(ly+5,ly+10):
            for x in range(lx+3,lx+10): qq[x,y]=BK+(255,)
        qq[lx+6,ly+7]=(232,228,214,255)
    else:
        for y in range(y0_-6,y0_-2):
            for x in range(x0,x1+1): qq[x,y]=(YL if (x//5)%2==0 else BK)+(255,)
        for x in range(x0,x1+1): qq[x,y0_-6]=HL+(255,); qq[x,y0_-3]=SH+(255,)
base=img.copy(); cover(img,True)
scuffs(img,[(22,200,3),(240,250,4),(250,90,3),(6,160,2)])
img.save(M1+'/monitor_frame.png'); mframe=img
screen_off(hole).save(M1+'/monitor_screen_off.png')
def ov(): return new(MW,MH)
o=ov(); a=base.copy(); akey(a,True); o.alpha_composite(a.crop(AK[:2]+(AK[2]+1,AK[3]+1)),AK[:2]); o.save(M1+'/monitor_archive_down.png')
reg=(SK[0],SK[1]-8,SK[2]+1,SK[3]+1)
a=base.copy(); seal(a); cover(a,False); o=ov(); o.alpha_composite(a.crop(reg),reg[:2]); o.save(M1+'/monitor_seal_open.png')
a=base.copy(); seal(a,True); cover(a,False); o=ov(); o.alpha_composite(a.crop(reg),reg[:2]); o.save(M1+'/monitor_seal_down.png')
o=ov(); od=ImageDraw.Draw(o); od.rectangle([42,y0+4,54,y1-3],fill=(196,192,178,255)); od.rectangle([53,y0+4,54,y1-3],fill=(176,170,156,255))
for (a_,b) in MIC: o.putpixel((48+a_,y0+7+b),P[5]+(255,))
o.save(M1+'/monitor_ptt_down.png')
o=ov(); od=ImageDraw.Draw(o)
for y in range(y0+2,y0+15): od.line([62,y,166,y],fill=((44,70,58) if y%2==0 else (40,64,54))+(255,))
o.save(M1+'/monitor_display_on.png')
o=ov()
for (x,y),c in zip(LAMPS,[(126,214,152),(232,196,96),(236,92,104)]):
    for xx in range(x,x+4): o.putpixel((xx,y),c+(255,))
o.save(M1+'/monitor_lamps_on.png')
GEOM={'cctv':dict(pos=(MX,MY),size=(MW,MH),screen=(MX+MB,MY+MB,MSW,MSH),display_text=(MX+DISP[0],MY+DISP[1],DISP[2]-DISP[0]+1,DISP[3]-DISP[1]+1),
      ptt=PTT,archive_key=AK,seal=SK,knobs=[(182,KY_),(204,KY_)])}
# =====================================================================================
# 02 archive monitor (cool lavender, thin bezel + chin)
# =====================================================================================
W,H=AW,AH; HX=HY=AB; HW=ASW; HH=ASH
im2=Image.new('RGBA',(W,H),C[1]+(255,)); q=im2.load()
def p2(x,y,c): q[x,y]=c+(255,)
for y in range(H):
    for x in range(W): p2(x,y,C[2] if y>=HY+HH else C[1]) if y<H-4 else p2(x,y,C[3])
for x in range(2,W-2): p2(x,HY+HH+2,C[4]); p2(x,HY+HH+3,C[0])
for x in range(W): p2(x,0,C[5]); p2(x,1,C[0]); p2(x,H-1,C[6]); p2(x,H-2,C[4])
for y in range(H): p2(0,y,C[5]); p2(1,y,C[0]); p2(W-1,y,C[6]); p2(W-2,y,C[4])
random.seed(21); np.random.seed(21); step=14
pts=[(gx+random.uniform(-4,4),gy+random.uniform(-4,4)) for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
shift={i:random.choice([-1,0,0,0,0,1]) for i in range(len(tri.simplices))}
src=im2.copy().load()
for y in range(3,H-3):
    for x in range(3,W-3):
        c=src[x,y][:3]
        if c in CS: p2(x,y,C[max(0,min(3,C.index(c)+shift[simp[y,x]]))])
for y in range(3,H-3):
    for x in range(3,W-3):
        c=q[x,y][:3]
        if c in CS:
            i=C.index(c); r=random.random()
            if r<0.018 and i<3: p2(x,y,C[i+1])
            elif r<0.028 and i>0: p2(x,y,C[i-1])
for y in range(HY-2,HY+HH+2):
    for x in range(HX-2,HX+HW+2):
        if x in (HX-2,HX+HW+1) or y in (HY-2,HY+HH+1): p2(x,y,RC[1])
        elif x==HX-1 or y==HY-1: p2(x,y,RC[0])
        elif x==HX+HW or y==HY+HH: p2(x,y,RC[2])
ahole=rr_mask(HW,HH,2); ahm=ahole.load()
for y in range(HH):
    for x in range(HW):
        if ahm[x,y]: q[HX+x,HY+y]=(0,0,0,0)
cy=HY+HH+6
for i,col in enumerate([(196,132,140),(206,170,112),(150,176,140),(132,140,190)]):
    for x in range(8,15): p2(x,cy+i,col)
for x in range(18,34,2): p2(x,cy+1,C[4]); p2(x,cy+2,C[0])
def sknob(kx):
    for (a,b) in [(1,0),(2,0),(0,1),(3,1),(0,2),(3,2),(1,3),(2,3)]: p2(kx+a,cy+b,C[5])
    p2(kx+1,cy+1,C[1]); p2(kx+2,cy+1,C[2]); p2(kx+1,cy+2,C[2]); p2(kx+2,cy+2,C[3]); p2(kx+2,cy,C[0])
for kx in (W//2-12,W//2-4,W//2+4): sknob(kx)
LA=(W-36,cy+1); LB=(W-31,cy+1)
for lx_ in (W-36,W-31):
    for y in range(cy,cy+4):
        for x in range(lx_-1,lx_+3): p2(x,y,C[4])
for (x,y,c) in [(W-36,cy+1,(82,63,63)),(W-35,cy+1,(82,63,63)),(W-36,cy+2,(70,56,56)),(W-35,cy+2,(70,56,56)),(W-31,cy+1,(96,74,60)),(W-30,cy+1,(96,74,60)),(W-31,cy+2,(84,64,52)),(W-30,cy+2,(84,64,52))]: p2(x,y,c)
for y in range(cy-1,cy+5):
    for x in range(W-22,W-13): p2(x,y,C[5])
for y in range(cy,cy+4):
    for x in range(W-21,W-14): p2(x,y,C[2])
for x in range(W-21,W-14): p2(x,cy,C[0])
p2(W-21,cy+1,C[0]); p2(W-18,cy+2,C[5])
im2.save(M2+'/archive_frame.png'); aframe=im2
Image.new('RGBA',(2,2),(126,214,152,255)).save(M2+'/archive_led_power_on.png')
Image.new('RGBA',(2,2),(232,178,96,255)).save(M2+'/archive_led_disk_on.png')
g=new(HW,HH); gp=g.load(); GG=[(44,44,60),(50,50,68),(56,56,76),(62,63,84)]
for y in range(HH):
    for x in range(HW):
        if not ahm[x,y]: continue
        dx=abs(x-HW/2)/(HW/2); dy=abs(y-HH/2)/(HH/2); r=max(dx,dy)**4*0.7+(dx*dx+dy*dy)*0.15
        gp[x,y]=(GG[3] if r<0.15 else GG[2] if r<0.32 else GG[1] if r<0.55 else GG[0])+(255,)
for y in range(5,60):
    for x in range(5,60):
        s=x+y
        if 22<=s<=24: gp[x,y]=(86,86,110,255)
        elif s==29: gp[x,y]=(74,74,98,255)
g.save(M2+'/archive_screen_off.png')
GEOM['archive']=dict(pos=(AX,AY),size=(AW,AH),screen=(AX+AB,AY+AB,ASW,ASH),led_power=(AX+LA[0],AY+LA[1]),led_disk=(AX+LB[0],AY+LB[1]))
# ---- archive UI (14号, rows 16px) ----
NAVY=(64,60,110); NAVY2=(52,48,92); TITLE=(74,70,124); TITLEL=(96,92,146)
WIN=(176,184,190); WIN2=(170,178,184); WINL=(204,210,214); WINS=(132,142,152)
ROW_A=(204,209,212); ROW_B=(192,198,202); FIELD=(222,226,228)
CARD=(78,88,152); CARD2=(74,83,145); CARDL=(104,116,178); CARDS=(58,64,118)
def base_ui():
    im=new(HW,HH); p=im.load()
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
    for y in range(15):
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
L=base_ui(); d=ImageDraw.Draw(L); p=L.load(); title(L,d)
SBX1=HW-38; bin_(d,3,17,SBX1,31)
for (a,b) in [(1,0),(2,0),(3,0),(0,1),(4,1),(0,2),(4,2),(0,3),(4,3),(1,4),(2,4),(3,4),(5,5),(6,6)]: p[6+a,20+b]=NAVY+(255,)
bout(d,SBX1+3,17,HW-4,31)
ROWH=16; NROW=(HH-2-35-16)//ROWH; ROWS=[35+i*ROWH for i in range(NROW)]; LY1=ROWS[-1]+ROWH; LX1=HW-13
bin_(d,3,34,LX1,LY1,ROW_A)
for i,yr in enumerate(ROWS):
    d.rectangle([4,yr,LX1-1,yr+ROWH-1],fill=(ROW_A if i%2==0 else ROW_B)+(255,))
    d.rectangle([6,yr+1,19,yr+14],fill=WINS+(255,))
SX0=HW-10; SX1=HW-3
bin_(d,SX0,34,SX1,LY1,WIN2); bout(d,SX0,34,SX1,41); bout(d,SX0,LY1-7,SX1,LY1)
for (x,y) in [(SX0+3,36),(SX0+4,36),(SX0+2,37),(SX0+5,37),(SX0+1,38),(SX0+6,38)]: p[x,y]=NAVY+(255,)
for (x,y) in [(SX0+1,LY1-4),(SX0+6,LY1-4),(SX0+2,LY1-3),(SX0+5,LY1-3),(SX0+3,LY1-2),(SX0+4,LY1-2)]: p[x,y]=NAVY+(255,)
bout(d,SX0,43,SX1,90)
for y in (64,66,68): d.line([SX0+2,y,SX1-2,y],fill=WINS+(255,))
bin_(d,3,LY1+3,HW-4,HH-2,WIN2)
finish(L).save(M2+'/archive_ui_list.png')
Rr=new(LX1-4,ROWH); rd=ImageDraw.Draw(Rr); rd.rectangle([0,0,LX1-5,ROWH-1],fill=CARD+(255,)); rd.line([0,0,LX1-5,0],fill=CARDL+(255,)); rd.line([0,ROWH-1,LX1-5,ROWH-1],fill=CARDS+(255,))
Rr.save(M2+'/archive_ui_row_selected.png')
Image.new('RGBA',(1,12),NAVY+(255,)).save(M2+'/archive_ui_caret.png')
Tt=base_ui(); d=ImageDraw.Draw(Tt); p=Tt.load(); title(Tt,d)
bout(d,2,3,15,11)
for (x,y) in [(6,7),(7,6),(7,8),(8,5),(8,9)]: p[x,y]=NAVY+(255,)
for x in range(9,13): p[x,7]=NAVY+(255,)
DE=10; y0c,y1c=17,96
for y in range(y0c,y1c+1):
    for x in range(2,HW-2):
        if y-y0c<DE and x>HW-3-DE+(y-y0c): continue
        p[x,y]=(CARD if y%2==0 else CARD2)+(255,)
for k in range(DE):
    for x in range(HW-2-DE,HW-2-DE+k+1): p[x,y0c+k]=CARDL+(255,)
random.seed(5)
for y in range(y0c+1,y1c):
    for x in range(3,HW-3):
        if p[x,y][:3] in (CARD,CARD2) and random.random()<0.03: p[x,y]=(CARDS if random.random()<0.6 else CARDL)+(255,)
PH=(5,20,60,92)
d.rectangle(list(PH),fill=(150,162,172,255))
for (cx,cy_,dx,dy) in [(PH[0],PH[1],1,1),(PH[2],PH[1],-1,1),(PH[0],PH[3],1,-1),(PH[2],PH[3],-1,-1)]:
    for k in range(3):
        for j in range(3-k): p[cx+dx*j,cy_+dy*k]=(214,220,232,255)
FROWS=[18,33,48,63,78]; FX=66
for yb in FROWS:
    for x in range(FX,HW-4):
        if x%2==0: p[x,yb+14]=CARDS+(255,)
tw=(HW-6)//3; TABS=[(3,3+tw-1),(3+tw+1,3+2*tw),(3+2*tw+2,HW-4)]; TY=99
for i,(a,b) in enumerate(TABS):
    if i==0: d.rectangle([a,TY,b,TY+13],fill=WINL+(255,)); d.line([a,TY,b,TY],fill=(232,236,238,255))
    else: bout(d,a,TY+1,b,TY+13)
bin_(d,3,TY+14,HW-4,HH-2)
CROWS=[TY+16+i*16 for i in range((HH-2-(TY+16))//16)]
for yb in CROWS:
    for x in range(6,HW-6):
        if x%3==0: p[x,yb+15]=(200,206,210,255)
finish(Tt).save(M2+'/archive_ui_detail.png')
font=ImageFont.truetype(FONT,14); top=font.getbbox('馆')[1]
def text(im,x,y,s,c):
    m=Image.new('L',im.size,0); dm=ImageDraw.Draw(m); dm.fontmode='1'; dm.text((x,y-top+1),s,font=font,fill=255)
    im.paste(Image.new('RGBA',im.size,c+(255,)),(0,0),m)
def thumb(n,box,s=12): return Image.open(CROP+'/'+n).crop(box).convert('RGBA').resize((s,s),Image.LANCZOS)
WH=(238,240,242)
lp=L.copy(); text(lp,4,0,'馆藏检索',WH); text(lp,15,17,'刀盾',NAVY); lp.alpha_composite(Image.open(M2+'/archive_ui_caret.png'),(44,18)); text(lp,SBX1+7,17,'检索',NAVY)
items=[('我的刀盾','c_daodun.png',(95,20,215,140)),('胆子真是肥嘟嘟的','c_daishu.png',(0,25,130,145)),('牛来','c_niulai.png',(0,25,140,140)),('大狗叫','c_dagou.png',(110,0,245,137)),
       ('叮咚鸡',None,None),('大笑奶龙','c_nailong.png',(40,0,200,140)),('琵琶曲',None,None),('14酱','c_14.png',(0,0,120,137))]
for i,(n,f,b) in enumerate(items[:NROW]):
    yr=ROWS[i]
    if i==0: lp.alpha_composite(Rr,(4,yr))
    if f: lp.alpha_composite(thumb(f,b),(7,yr+2))
    text(lp,23,yr+1,n,WH if i==0 else NAVY)
text(lp,6,LY1+5,'共 8 条',NAVY)
dp=Tt.copy(); text(dp,19,0,'No.0213',WH)
dp.alpha_composite(Image.open(CROP+'/c_daodun.png').crop((110,20,200,135)).convert('RGBA').resize((PH[2]-PH[0]+1,PH[3]-PH[1]+1),Image.LANCZOS),(PH[0],PH[1]))
for yb,s in zip(FROWS,['我的刀盾','2026.02','空耳·AI','刀 · 盾','迷茫 99%']): text(dp,FX,yb,s,WH)
for (a,b),s in zip(TABS,['档案','备注','数值']): text(dp,a+(b-a)//2-14,TY,s,NAVY)
for y,s in zip(CROWS,['口头禅：我的刀盾？','热度：37.5~38.5℃','合法变体：红马甲版','包浆：约 70%']): text(dp,6,y,s,NAVY)
lp.save(M2+'/_示例_列表页.png'); dp.save(M2+'/_示例_详情页.png')
GEOM['archive_ui']=dict(rows=NROW,row_top=ROWS,row_h=ROWH,photo=PH,fields_x=FX,fields_top=FROWS,tabs=TABS,tabs_y=TY,content_rows=CROWS)
# =====================================================================================
# 04 PC case under the archive monitor
# =====================================================================================
exec(open(HERE+'/_pc_case_body.py').read())
pk=Image.open(C4+'/pc_case.png').convert('RGBA'); kd=ImageDraw.Draw(pk); kq=pk.load()
for y in range(28,41,3):                        # lower grille band (fills the taller front)
    kd.line([20,y,KW-20,y],fill=C[4]+(255,)); kd.line([20,y+1,KW-20,y+1],fill=C[0]+(255,))
pk.save(C4+'/pc_case.png')
GEOM['pc_case']=dict(pos=(KX,KY),size=(KW,KH))
import json; json.dump(GEOM,open(ART+'/_第一页坐标.json','w'),ensure_ascii=False,indent=1)
# ---------------- preview: page 1 ----------------
s=Image.new('RGBA',(CW,CH),(58,50,66,255)); sp=s.load()
for y in range(CH):
    for x in range(CW):
        if (x*7+y*3)%23==0: sp[x,y]=(62,54,71,255)
s.alpha_composite(pk,(KX,KY)); s.alpha_composite(Image.open(C4+'/pc_case_leds_on.png'),(KX,KY)); s.alpha_composite(Image.open(C4+'/pc_case_display_66.png'),(KX,KY))
s.alpha_composite(Image.open(M1+'/monitor_screen_off.png'),(MX+MB,MY+MB)); s.alpha_composite(mframe,(MX,MY))
s.alpha_composite(Image.open(M1+'/monitor_display_on.png'),(MX,MY)); s.alpha_composite(Image.open(M1+'/monitor_lamps_on.png'),(MX,MY))
m=Image.new('L',(CW,CH),0); dm=ImageDraw.Draw(m); dm.fontmode='1'
dx,dy,_,_=GEOM['cctv']['display_text']; dm.text((dx+2,dy-top),'未识别到人脸',font=font,fill=255)
s.paste(Image.new('RGBA',(CW,CH),(150,236,170,255)),(0,0),m)
s.alpha_composite(lp,(AX+AB,AY+AB)); s.alpha_composite(aframe,(AX,AY)); s.alpha_composite(Image.open(M2+'/archive_led_power_on.png'),GEOM['archive']['led_power'])
s.resize((1440,810),Image.NEAREST).convert('RGB').save(ART+'/预览_第一页_3x.png')
s2=s.copy(); s2.alpha_composite(Image.open(M1+'/monitor_seal_open.png'),(MX,MY))
s2.crop((0,200,280,270)).resize((280*5,70*5),Image.NEAREST).convert('RGB').save(ART+'/预览_第一页_控制条_5x.png')
print(json.dumps(GEOM,ensure_ascii=False)[:600])
