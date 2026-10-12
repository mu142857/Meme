"""06 电话 v2：桌上只露一部分（被屏幕底边切掉）；点击后出特写大电话（号码盘/拨号轮/号码卡/听筒分层）。
同一套形状定义，按不同比例逐像素渲染，保证两种尺寸是同一台电话。"""
import sys, os, math, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from PIL import Image, ImageDraw
ART=os.path.dirname(HERE); D=ART+'/06_电话'
TL=[(178,208,204),(150,188,186),(124,166,166),(102,146,148),(82,124,128),(62,96,102),(44,70,78),(30,48,56)]
DW,DH=200,150        # design space
DIAL_C=(100,100); DIAL_R=40; PLATE_R=35; HOLE_RR=25; HOLE_R=5.6; CARD_R=12.5
def region(x,y,with_handset=True):
    """design-space point -> region name"""
    if with_handset:
        for (cx,cy) in ((28,30),(172,30)):
            if ((x-cx)/26)**2+((y-cy)/15)**2<=1: return 'hs'
        if 40<=x<=160 and 21<=y<=36: return 'hs'
    if (56<=x<=66 or 134<=x<=144) and 30<=y<=46: return 'prong'
    r=math.hypot(x-DIAL_C[0],y-DIAL_C[1])
    if r<=DIAL_R:
        return 'ring' if r>PLATE_R else 'dial'
    if 38<=x<=162 and 44<=y<62: return 'deck'
    if 60<=y<140:
        t=(y-60)/80; x0=36-24*t; x1=164+24*t
        if x0<=x<=x1: return 'body'
    if 140<=y<146:
        if 12<=x<=188: return 'lip'
    return None
BASE={'hs':2,'prong':2,'ring':4,'deck':1,'body':2,'lip':5}
def render(scale, with_handset=True, dial_detail=False, crop=None):
    W=math.ceil(DW*scale); H=math.ceil(DH*scale)
    reg=[[region((x+0.5)/scale,(y+0.5)/scale,with_handset) for x in range(W)] for y in range(H)]
    im=Image.new('RGBA',(W,H),(0,0,0,0)); q=im.load(); random.seed(7)
    for y in range(H):
        for x in range(W):
            r=reg[y][x]
            if r is None: continue
            if r=='dial' and dial_detail: continue           # separate layers at close-up
            dx,dy=x/scale,y/scale
            # plane lighting only (no outlines): light from upper-left
            if r=='hs':
                i = 1 if dy<25 else (2 if dy<32 else 4)
                if dx>150 and dy>=25: i+=1
            elif r=='prong':
                i = 1 if dy<34 else 2
            elif r=='deck':
                i = 0 if dy<56 else 3               # top face light, front edge face darker
                if dx>140 and dy<56: i=1
            elif r=='body':
                t_=(dy-60)/80
                i = 1 if dx<64-18*t_ else (3 if dx>140+20*t_ else 2)
                if t_>0.78: i+=1
            elif r=='lip':
                i = 4
            elif r=='ring':
                rr=math.hypot(dx-DIAL_C[0],dy-DIAL_C[1]); ang=math.atan2(dy-DIAL_C[1],dx-DIAL_C[0])
                i = 1 if (dx-DIAL_C[0])+(dy-DIAL_C[1])<0 else 4
            if r=='dial':
                rr=math.hypot(dx-DIAL_C[0],dy-DIAL_C[1])
                c=(206,208,216) if (dx-DIAL_C[0])+(dy-DIAL_C[1])<8 else (190,192,202)
                if rr<=CARD_R: c=(236,234,226)
                for k in range(10):
                    a=math.radians(-62-k*29.5); hx=DIAL_C[0]+HOLE_RR*math.cos(a); hy=DIAL_C[1]+HOLE_RR*math.sin(a)
                    if math.hypot(dx-hx,dy-hy)<=HOLE_R:
                        c=TL[5] if (dx-hx)+(dy-hy)<0 else TL[4]       # inside the hole: shadow on the upper-left wall
                q[x,y]=c+(255,); continue
            if r in ('body','deck','hs') and random.random()<0.03: i+=random.choice([-1,1])
            q[x,y]=TL[max(0,min(7,i))]+(255,)
    # glossy highlight streaks (bakelite)
    d=ImageDraw.Draw(im)
    def streak(pts,c):
        P_=[(px_*scale,py_*scale) for px_,py_ in pts]
        d.line(P_,fill=c+(255,),width=max(1,round(1.4*scale)))
    if with_handset: streak([(48,24),(150,24)],TL[0])
    streak([(44,66),(30,110)],TL[0])
    # finger stop (metal)
    fs=[(DIAL_C[0]+33*math.cos(math.radians(55))+k*0.7, DIAL_C[1]+33*math.sin(math.radians(55))+k*0.7) for k in range(-4,5)]
    d.line([(x*scale,y*scale) for x,y in fs],fill=(224,224,232,255),width=max(1,round(2*scale)))
    if crop: im=im.crop(crop)
    return im
# ---------------- desk version: bigger (close to viewer), bottom cut by the screen edge ----------------
S_DESK=0.40
desk=render(S_DESK)                         # 80x60
DX,DY=198,226                               # placed so the lower part falls off the bottom edge (y>=270)
vis_h=270-DY
desk=desk.crop((0,0,desk.width,min(desk.height,vis_h)))
desk.save(D+'/phone_desk.png')
# ---------------- close-up layers ----------------
S_CU=1.05
body=render(S_CU,with_handset=False,dial_detail=True); body.save(D+'/phone_closeup_body.png')
hs_full=render(S_CU,with_handset=True,dial_detail=True)
# handset-only layer = 听筒形状里的像素（region == 'hs'）。
# 不能用「和机身图不一样的像素」：两张图的颗粒共用一串随机数，听筒吃掉一些以后机身上的颗粒全错开了，
# 错开的颗粒会混进听筒层，拿起听筒时一片散点跟着跑（2026-10-12 作者发现）。
hf=hs_full.load(); hs=Image.new('RGBA',body.size,(0,0,0,0)); hq=hs.load()
for y in range(body.height):
    for x in range(body.width):
        if hf[x,y][3] and region((x+0.5)/S_CU,(y+0.5)/S_CU)=='hs': hq[x,y]=hf[x,y]
hs.save(D+'/phone_closeup_handset.png')
CW_,CH_=body.size
R=round(PLATE_R*S_CU)+1; sz=2*R+1; cx=cy=R
# number plate (fixed) with digits under the holes
DIG={'1':["010","110","010","010","111"],'2':["111","001","111","100","111"],'3':["111","001","111","001","111"],'4':["101","101","111","001","001"],
     '5':["111","100","111","001","111"],'6':["111","100","111","101","111"],'7':["111","001","001","001","001"],'8':["111","101","111","101","111"],
     '9':["111","101","111","001","111"],'0':["111","101","101","101","111"]}
plate=Image.new('RGBA',(sz,sz),(0,0,0,0)); pq=plate.load()
for y in range(sz):
    for x in range(sz):
        rr=math.hypot(x-cx,y-cy)
        if rr<=R: pq[x,y]=((206,208,216) if (x-cx)+(y-cy)<10 else (192,194,204))+(255,)
for k,ch in enumerate('1234567890'):
    a=math.radians(-62-k*29.5); hx=cx+HOLE_RR*S_CU*math.cos(a); hy=cy+HOLE_RR*S_CU*math.sin(a)
    for j,row in enumerate(DIG[ch]):
        for i_,b in enumerate(row):
            if b=='1': pq[round(hx)-1+i_,round(hy)-2+j]=(84,96,140,255)
plate.save(D+'/phone_closeup_plate.png')
# finger wheel (rotates): clear chrome ring with 10 holes
wheel=Image.new('RGBA',(sz,sz),(0,0,0,0)); wq=wheel.load()
for y in range(sz):
    for x in range(sz):
        rr=math.hypot(x-cx,y-cy)
        if CARD_R*S_CU+1<rr<=R-1:
            c=(226,228,236,150) if (x-cx)+(y-cy)<0 else (206,208,220,150)
            hole=False
            for k in range(10):
                a=math.radians(-62-k*29.5); hx=cx+HOLE_RR*S_CU*math.cos(a); hy=cy+HOLE_RR*S_CU*math.sin(a)
                if math.hypot(x-hx,y-hy)<=HOLE_R*S_CU: hole=True
            if not hole: wq[x,y]=c
wheel.save(D+'/phone_closeup_wheel.png')
# center number card (fixed, on top)
cr=round(CARD_R*S_CU); csz=2*cr+1
card=Image.new('RGBA',(csz,csz),(0,0,0,0)); kq=card.load()
for y in range(csz):
    for x in range(csz):
        rr=math.hypot(x-cr,y-cr)
        if rr<=cr: kq[x,y]=((242,240,232) if (x-cr)+(y-cr)<4 else (228,224,214))+(255,)
for x in range(cr-7,cr+8):
    if 0<=x<csz: kq[x,cr+3]=(196,190,178,255)
kq[cr,cr-4]=(206,92,104,255); kq[cr-1,cr-4]=(206,92,104,255)
card.save(D+'/phone_closeup_card.png')
CU_X=(480-CW_)//2; CU_Y=(270-CH_)//2+6
DIAL_XY=(CU_X+round(DIAL_C[0]*S_CU)-R, CU_Y+round(DIAL_C[1]*S_CU)-R)
CARD_XY=(CU_X+round(DIAL_C[0]*S_CU)-cr, CU_Y+round(DIAL_C[1]*S_CU)-cr)
# coiled cord for close-up (from body left, off screen bottom-left)
cord=Image.new('RGBA',(480,270),(0,0,0,0)); cq=cord.load()
def _bz(p0,p1,p2,p3,s):
    return tuple((1-s)**3*a+3*(1-s)**2*s*b+3*(1-s)*s*s*c+s**3*d_ for a,b,c,d_ in zip(p0,p1,p2,p3))
P0=(CU_X+14*S_CU,CU_Y+42*S_CU); P1=(CU_X-34,CU_Y+70*S_CU); P2=(CU_X-30,CU_Y+128*S_CU); P3=(CU_X+26*S_CU,CU_Y+134*S_CU)
for t_ in range(0,260):
    s=t_/259; x,y=_bz(P0,P1,P2,P3,s); x+=math.sin(t_*0.95)*3.2
    X,Y=round(x),round(y)
    c=TL[2] if (t_//3)%2==0 else TL[4]
    for (a,b) in [(0,0),(1,0)]:
        if 0<=X+a<480 and 0<=Y+b<270: cq[X+a,Y+b]=c+(255,)
cord.save(D+'/phone_closeup_cord.png')
# ---------------- previews ----------------
base=Image.open(ART+'/预览_整张桌面_3x.png').resize((480,270),Image.NEAREST).convert('RGBA')
C5=ART+'/05_监控控制台'
base.alpha_composite(Image.open(C5+'/console.png'),(14,226)); base.alpha_composite(Image.open(C5+'/console_mic.png'))
s1=base.copy(); s1.alpha_composite(desk,(DX,DY)); s1.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_桌面_3x.png')
s2=s1.copy(); s2.alpha_composite(Image.new('RGBA',(480,270),(16,12,22,190)))
s2.alpha_composite(cord); s2.alpha_composite(body,(CU_X,CU_Y)); s2.alpha_composite(plate,DIAL_XY); s2.alpha_composite(wheel,DIAL_XY)
s2.alpha_composite(card,CARD_XY); s2.alpha_composite(hs,(CU_X,CU_Y))
s2.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_特写_3x.png')
s3=s1.copy(); s3.alpha_composite(Image.new('RGBA',(480,270),(16,12,22,190)))
s3.alpha_composite(body,(CU_X,CU_Y)); s3.alpha_composite(plate,DIAL_XY); s3.alpha_composite(wheel.rotate(-50,resample=Image.BICUBIC),DIAL_XY); s3.alpha_composite(card,CARD_XY); s3.alpha_composite(cord)
s3.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_特写_拿起拨号_3x.png')
print('desk',desk.size,(DX,DY),'closeup',body.size,(CU_X,CU_Y),'dial',DIAL_XY,sz,'card',CARD_XY,csz)
