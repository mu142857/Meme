"""前排 v3（不画桌子，堆叠）：控制台 / 传送抽屉 / 电话（桌上） / 小仪器，按新尺寸原生重画；遮挡阴影。无边缘。"""
import os, sys, math, random
from PIL import Image, ImageDraw
HERE=os.path.dirname(os.path.abspath(__file__)); ART=os.path.dirname(HERE)
CW,CH=480,270
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
class Pt:
    """draw with design coordinates multiplied by k (native redraw, not image scaling)"""
    def __init__(s,im,k=1.0): s.im=im; s.d=ImageDraw.Draw(im); s.k=k
    def b(s,x0,y0,x1,y1): k=s.k; return [round(x0*k),round(y0*k),round((x1+1)*k)-1,round((y1+1)*k)-1]
    def R(s,box,c,a=255): s.d.rectangle(s.b(*box),fill=c+(a,))
    def E(s,box,c): s.d.ellipse(s.b(*box),fill=c+(255,))
    def P(s,pts,c): s.d.polygon([(x*s.k,y*s.k) for x,y in pts],fill=c+(255,))
    def px(s,x,y,c): s.R((x,y,x,y),c)
    def L(s,pts,c,w=1): s.d.line([(x*s.k,y*s.k) for x,y in pts],fill=c+(255,),width=max(1,round(w*s.k)))
POS={}
# =====================================================================================
# 05 监控控制台  (240 x 58, at (0,212); front face runs off the bottom edge)
# =====================================================================================
S=[(158,156,170),(140,138,154),(124,122,140),(108,106,126),(92,90,110),(76,70,92),(62,56,78)]
CX,CY,W,H=0,212,240,58; PAN=36
random.seed(51)
con=new(W,H); q=con.load(); d=ImageDraw.Draw(con)
def rect(x0,y0,x1,y1,c,im=con): ImageDraw.Draw(im).rectangle([x0,y0,x1,y1],fill=c+(255,))
rect(0,0,W-1,PAN-1,S[2]); rect(0,0,W-1,3,S[1])                         # top panel
rect(0,PAN,W-1,PAN+1,S[0])                                              # front edge catches the light
rect(0,PAN+2,W-1,H-1,S[3]); rect(0,H-10,W-1,H-1,S[4])                   # front face, darker toward the bottom
rect(W-6,0,W-1,PAN-1,S[3]); rect(W-6,PAN+2,W-1,H-1,S[4])                 # right end in shade
rect(0,0,3,PAN-1,S[1])                                                  # left end a bit lit
for y in range(4,PAN-1):                                                # grain on the panel
    for x in range(4,W-7):
        if random.random()<0.035: q[x,y]=(S[3] if random.random()<0.6 else S[1])+(255,)
for y in range(PAN+2,H-1):
    for x in range(1,W-7):
        if random.random()<0.025: q[x,y]=(S[4] if random.random()<0.6 else S[2])+(255,)
def recess(x0,y0,x1,y1,fill=S[3]):
    rect(x0,y0,x1,y1,fill); rect(x0,y0,x1,y0+1,S[5]); rect(x0,y0,x0+1,y1,S[5])   # inner walls in shadow (top/left)
    rect(x0,y1,x1,y1,S[1]); rect(x1,y0,x1,y1,S[1])                               # lit inner walls (bottom/right)
for sx in (46,164,202):                                                  # panel seams = a shaded groove
    rect(sx,4,sx,PAN-3,S[4]); rect(sx+1,4,sx+1,PAN-3,S[1])
for (x,y) in [(4,4),(W-9,4),(4,PAN-5),(W-9,PAN-5)]: q[x,y]=S[0]+(255,); q[x+1,y+1]=S[4]+(255,)
# intercom: grille + push-to-talk key
recess(7,6,42,31)
for y in range(10,28,2):
    for x in range(10,25,2): q[x+(y//2)%2,y]=S[5]+(255,)
rect(28,11,39,25,(148,148,160)); rect(28,11,39,12,(196,196,206)); rect(28,23,39,25,(112,112,126)); rect(38,11,39,25,(126,126,140))
for (x,y) in [(33,14),(32,15),(33,15),(34,15),(32,16),(33,16),(34,16),(32,17),(33,17),(34,17),(31,16),(35,16),(31,17),(35,17),(32,18),(33,18),(34,18),(33,19),(32,20),(33,20),(34,20)]: q[x,y]=S[5]+(255,)
PTT=(28,11,39,25)
# face-recognition readout
recess(50,4,160,21,S[5])
rect(52,6,158,19,(28,34,32)); rect(52,6,158,6,(20,24,24))
DISP=(53,7,157,18)
# knobs (dark plum-grey rubber, lit upper-left)
def knob(cx,cy,r=5.5,im=con):
    qq=im.load()
    for y in range(-7,8):
        for x in range(-7,8):
            dd=math.hypot(x,y)
            if dd<=r:
                c=(70,64,84)
                if x+y<-2: c=(96,90,108)
                elif x+y>3: c=(54,48,66)
                qq[cx+x,cy+y]=c+(255,)
    qq[cx,cy-4]=(214,212,220,255); qq[cx,cy-3]=(176,174,186,255)
    for a in range(0,360,45):
        t=math.radians(a-90); qq[cx+round((r+2.5)*math.cos(t)),cy+round((r+2.5)*math.sin(t))]=S[4]+(255,)
knob(78,28); knob(134,28)
rect(86,28,90,28,S[4]); rect(142,25,142,31,S[4])
# ARCHIVE key
G=[(152,208,166),(124,186,142),(102,162,120),(78,128,94),(58,98,72)]
recess(167,5,198,32,S[4])
def akey(im,down=False):
    o=1 if down else 0; dd=ImageDraw.Draw(im)
    dd.rectangle([170,8+o,195,27+o],fill=G[1]+(255,)); dd.rectangle([170,8+o,195,9+o],fill=G[0]+(255,))
    dd.rectangle([194,8+o,195,27+o],fill=G[2]+(255,)); dd.rectangle([170,26+o,195,27+o],fill=G[2]+(255,))
    if not down: dd.rectangle([171,28,195,30],fill=G[4]+(255,))
    pts=[(175,18),(180,23),(190,12)]
    dd.line([(x,y+o) for x,y in pts],fill=(236,244,236,255),width=2)
akey(con)
# SEAL button + hazard flip-cover
RED=[(240,150,156),(214,98,110),(178,66,82),(140,50,66),(108,40,54)]
recess(205,4,234,32,S[4])
def seal(im,down=False):
    qq=im.load(); o=1 if down else 0
    for y in range(-10,11):
        for x in range(-12,13):
            e=(x/11.5)**2+(y/9.5)**2
            if e<=1:
                c=RED[1]
                if x+y>4 and e>0.55: c=RED[3]
                elif x+y>0: c=RED[2]
                if x<-3 and y<-3 and e<0.45: c=RED[0]
                qq[219+x,18+y+o]=c+(255,)
    if not down:
        for x in range(-10,11): qq[219+x,29]=RED[4]+(255,)
def cover(im,closed=True):
    qq=im.load(); YL=(226,196,96); BK=(84,74,86); HL=(246,226,152); SH=(176,150,76)
    if closed:
        for y in range(6,31):
            for x in range(207,233): qq[x,y]=(YL if ((x+y)//5)%2==0 else BK)+(255,)
        for x in range(207,233): qq[x,6]=HL+(255,); qq[x,30]=SH+(255,)
        for y in range(6,31): qq[232,y]=SH+(255,)
        for y in range(12,25):
            for x in range(212,228): qq[x,y]=(232,228,214,255)
        for x in range(212,228): qq[x,12]=(250,248,240,255); qq[x,24]=(206,200,186,255)
        for (x,y) in [(218,14),(219,13),(220,13),(221,13),(222,14),(218,15),(222,15),(218,16),(222,16)]: qq[x,y]=BK+(255,)
        for y in range(17,23):
            for x in range(216,225): qq[x,y]=BK+(255,)
        qq[220,19]=(232,228,214,255); qq[220,20]=(232,228,214,255)
    else:
        for y in range(0,4):
            for x in range(207,233): qq[x,y]=(YL if (x//5)%2==0 else BK)+(255,)
        for x in range(207,233): qq[x,0]=HL+(255,); qq[x,3]=SH+(255,)
        for x in (208,231): qq[x,4]=S[4]+(255,); qq[x,5]=S[4]+(255,)
rect(206,5,233,5,S[5])
base_closed=con.copy(); cover(con,True)
LAMPS=[(135,1),(143,1),(151,1)]
for (x,y) in LAMPS: rect(x,y,x+3,y+1,S[5])
D5=ART+'/05_监控控制台'
con.save(D5+'/console.png')
def ov(): return new(W,H)
o=ov(); a=base_closed.copy(); akey(a,True); o.alpha_composite(a.crop((167,5,199,33)),(167,5)); o.save(D5+'/console_archive_down.png')
a=base_closed.copy(); seal(a); cover(a,False); o=ov(); o.alpha_composite(a.crop((205,0,235,33)),(205,0)); o.save(D5+'/console_seal_open.png')
a=base_closed.copy(); seal(a,True); cover(a,False); o=ov(); o.alpha_composite(a.crop((205,0,235,33)),(205,0)); o.save(D5+'/console_seal_down.png')
o=ov(); od=ImageDraw.Draw(o); od.rectangle([28,12,39,25],fill=(134,134,148,255)); od.rectangle([38,12,39,25],fill=(120,120,134,255))
for (x,y) in [(33,15),(32,16),(33,16),(34,16),(32,17),(33,17),(34,17),(32,18),(33,18),(34,18),(31,17),(35,17),(31,18),(35,18),(32,19),(33,19),(34,19),(33,20),(32,21),(33,21),(34,21)]: o.putpixel((x,y),S[5]+(255,))
o.save(D5+'/console_ptt_down.png')
o=ov(); od=ImageDraw.Draw(o)
for y in range(6,20): od.line([52,y,158,y],fill=((44,70,58) if y%2==0 else (40,64,54))+(255,))
o.save(D5+'/console_display_on.png')
o=ov()
for (x,y),c in zip(LAMPS,[(126,214,152),(232,196,96),(236,92,104)]):
    for xx in range(x,x+4):
        for yy in range(y,y+2): o.putpixel((xx,yy),c+(255,))
    o.putpixel((x,y),tuple(min(255,v+40) for v in c)+(255,))
o.save(D5+'/console_lamps_on.png')
# gooseneck mic (full canvas), neck from the intercom base, head over the CCTV bezel (not the screen)
mic=new(CW,CH); md=ImageDraw.Draw(mic)
def bez(p,n=220):
    m=len(p)-1
    return [(sum(math.comb(m,k)*(1-t/n)**(m-k)*(t/n)**k*p[k][0] for k in range(m+1)),sum(math.comb(m,k)*(1-t/n)**(m-k)*(t/n)**k*p[k][1] for k in range(m+1))) for t in range(n+1)]
neck=bez([(CX+18,CY+8),(CX+16,CY-6),(CX+4,CY-12),(CX+6,CY-24)])
md.line(neck,fill=(80,74,92,255),width=3)
for i,(x,y) in enumerate(neck):
    if i%7<3: mic.putpixel((round(x),round(y)),(126,120,138,255))
hx,hy=CX+1,CY-37
md.rectangle([hx,hy,hx+10,hy+13],fill=(78,72,90,255))
for y in range(hy+2,hy+12):
    for x in range(hx+2,hx+9):
        if (x+y)%2==0: mic.putpixel((x,y),(112,106,124,255))
md.rectangle([hx,hy,hx+10,hy+1],fill=(150,146,162,255)); md.rectangle([hx,hy,hx+1,hy+13],fill=(128,124,140,255))
md.rectangle([hx+9,hy+2,hx+10,hy+13],fill=(66,60,78,255))
mic.save(D5+'/console_mic.png')
POS['console']=(CX,CY,W,H,DISP)
# =====================================================================================
# 07 传送抽屉 (150 x 66 at (230,204); body runs off the bottom edge; lamp on the LEFT)
# =====================================================================================
ST=[(214,210,202),(196,192,186),(178,174,170),(160,156,154),(140,136,136),(120,116,118),(100,96,100)]
DX,DY,DW,DH=232,204,128,66
random.seed(71)
hs=new(DW,DH)
def r2(x0,y0,x1,y1,c,im=hs): ImageDraw.Draw(im).rectangle([x0,y0,x1,y1],fill=c+(255,))
r2(1,0,DW-2,6,ST[0]); r2(0,7,DW-1,DH-1,ST[2]); r2(0,7,DW-1,8,ST[1]); r2(DW-7,7,DW-1,DH-1,ST[3]); r2(0,DH-14,DW-1,DH-1,ST[3])
hq=hs.load()
for y in range(1,DH-1):
    for x in range(1,DW-1):
        if random.random()<0.025: hq[x,y]=(ST[1] if random.random()<0.5 else ST[3])+(255,)
OX0,OY0,OX1,OY1=26,14,DW-14,33
r2(OX0,OY0-1,OX1,OY0-1,ST[4])
for y in range(OY0,OY1+1):
    for x in range(OX0,OX1+1): hq[x,y]=(0,0,0,0)
r2(7,13,19,20,ST[4]); r2(8,14,18,19,(150,120,80)); r2(8,14,18,14,(170,140,100))            # lamp (off), left side
r2(7,24,19,28,ST[1])                                                                        # label plate
for y in range(42,58,4): r2(30,y,DW-18,y,ST[4]); r2(30,y+1,DW-18,y+1,ST[1])                     # vent grille (grooves)
for (x,y) in [(5,4),(DW-8,4)]: hq[x,y]=ST[0]+(255,); hq[x+1,y+1]=ST[4]+(255,)
D7=ART+'/07_传送抽屉'
hs.save(D7+'/drawer_housing.png')
lamp=new(DW,DH); r2(8,14,18,19,(250,196,96),lamp); r2(8,14,18,14,(255,232,170),lamp); lamp.save(D7+'/drawer_lamp_on.png')
TW=OX1-OX0+1; PH=OY1-OY0+1; FLOOR=22; TH=FLOOR+PH; SLIDE=22
tr=new(TW,TH)
r2(0,0,TW-1,FLOOR-1,ST[1],tr); tq=tr.load()
for _ in range(60):
    x=random.randrange(TW); y=random.randrange(3,FLOOR); L_=random.randint(3,10); c=random.choice([ST[0],ST[2]])
    for k_ in range(L_):
        if x+k_<TW: tq[x+k_,y]=c+(255,)
r2(0,0,TW-1,2,ST[3],tr); r2(0,0,1,FLOOR-1,ST[2],tr); r2(TW-2,0,TW-1,FLOOR-1,ST[3],tr)
r2(0,FLOOR,TW-1,TH-1,ST[2],tr); r2(0,FLOOR,TW-1,FLOOR+1,ST[0],tr); r2(0,TH-3,TW-1,TH-1,ST[3],tr)
cxh=TW//2; hy_=FLOOR+PH//2-1
r2(cxh-22,hy_-1,cxh+21,hy_,ST[0],tr); r2(cxh-22,hy_+1,cxh+21,hy_+2,ST[4],tr); r2(cxh-24,hy_-1,cxh-23,hy_+2,ST[3],tr); r2(cxh+22,hy_-1,cxh+23,hy_+2,ST[3],tr)
tr.save(D7+'/drawer_tray.png')
def dstate(off):
    lay=new(DW,DH); lay.alpha_composite(tr,(OX0,OY0-FLOOR+off)); lq=lay.load()
    for y in range(0,OY0):
        for x in range(DW): lq[x,y]=(0,0,0,0)
    out=new(DW,DH); out.alpha_composite(hs)
    if off: out.alpha_composite(lay)          # pulled out: tray in front of the housing face
    else:
        out2=new(DW,DH); out2.alpha_composite(lay); out2.alpha_composite(hs); out=out2
    return out
dstate(0).save(D7+'/drawer_closed.png'); dstate(SLIDE).save(D7+'/drawer_open.png')
POS['drawer']=(DX,DY,DW,DH,(OX0,OY0,OX1,OY1),TW,TH,FLOOR,SLIDE)
# =====================================================================================
# 06 电话（桌上）: same shape definition, rendered at 0.62, cut by the bottom edge
# =====================================================================================
src=open(HERE+'/phone_v2.py').read(); src=src[:src.index('# ---------------- desk version')]
g={'__file__':HERE+'/phone_v2.py'}; exec(src,g)
ph=g['render'](0.62); PX,PY=356,214
ph=ph.crop((0,0,min(ph.width,CW-PX),min(ph.height,CH-PY))); ph.save(ART+'/06_电话/phone_desk.png')
POS['phone']=(PX,PY,ph.width,ph.height)
# =====================================================================================
# 08 小仪器 (k = 1.6, native)
# =====================================================================================
K=1.6; D8=ART+'/08_小仪器'; random.seed(81)
def tool(w,h): im=new(round(w*K),round(h*K)); return im,Pt(im,K)
SG=[(196,214,184),(176,198,166),(156,180,148),(136,160,130),(116,138,112)]
im,p=tool(30,20)
p.R((1,3,27,5),SG[0]); p.R((0,6,28,18),SG[2]); p.R((0,6,28,6),SG[1]); p.R((25,6,28,18),SG[3]); p.R((0,17,28,18),SG[3])
p.R((3,8,14,14),(224,226,214)); p.R((3,8,14,8),(206,208,196))
for k_ in range(5): p.px(4+k_*2,13,(160,150,140))
p.L([(8.5,13.5),(12.5,9.5)],(196,92,104),1)
p.R((17,9,22,11),SG[4]); p.R((17,13,22,14),SG[1])
p.R((16,0,24,3),(236,232,220)); p.R((16,0,24,0),(222,218,204))
for x in range(16,25): p.px(x,1+(1 if (x//2)%2 else 0),(196,92,104))
T={'tool_emotion_scanner':im}
CRc=[(240,234,218),(226,220,204),(210,204,188),(192,186,170)]
im,p=tool(24,20)
p.R((1,2,22,4),CRc[0]); p.R((0,5,23,18),CRc[1]); p.R((20,5,23,18),CRc[2]); p.R((0,16,23,18),CRc[2]); p.R((2,0,9,2),CRc[2])
p.E((5,7,16,18),(120,124,138)); p.E((7,9,14,16),(84,90,110)); p.E((9,11,12,14),(108,118,146)); p.px(9,10,(200,208,226))
p.R((18,7,21,8),(206,120,112)); p.R((18,9,21,10),(214,178,104)); p.R((18,11,21,12),(132,170,140)); p.R((1,18,22,19),CRc[3])
T['tool_polaroid_camera']=im
im,p=tool(16,24)
p.R((2,0,13,2),(172,168,176)); p.R((2,0,13,0),(196,192,200)); p.R((11,0,13,2),(150,146,156)); p.R((1,3,14,22),(190,200,206)); p.R((1,3,14,4),(170,180,190))
for y in range(12,22):
    for x in range(2,14):
        if y>12 or 4<x<11: p.px(x,y,(182,146,80) if y>19 else ((206,170,96) if (x+y*3)%5 else (230,200,128)))
p.R((3,5,3,18),(232,238,240)); p.R((4,5,4,9),(220,228,232)); p.R((13,5,14,22),(166,176,184))
T['tool_coin_jar']=im
YLc=[(236,214,140),(220,194,112),(200,172,92),(176,150,76),(150,126,64)]
im,p=tool(30,16)
p.P([(0,3),(23,2),(28,4),(28,10),(0,10)],YLc[1]); p.R((1,2,22,3),YLc[0]); p.R((0,8,27,9),YLc[3]); p.R((0,4,2,8),(120,116,124)); p.px(1,5,(170,166,176))
p.P([(15,9),(22,9),(25,15),(19,15)],YLc[2]); p.R((22,10,24,15),YLc[3]); p.R((14,9,16,12),(206,92,104)); p.R((18,4,24,7),(70,90,80)); p.R((19,5,23,6),(110,150,128))
T['tool_thermometer']=im
im,p=tool(26,12)
p.E((0,0,11,11),(176,170,176)); p.E((1,1,10,10),(196,212,222)); p.E((2,2,9,9),(214,226,234)); p.px(3,3,(246,250,252)); p.px(4,3,(236,242,246)); p.px(3,4,(236,242,246))
p.R((11,5,13,7),(176,170,176)); p.R((14,4,25,7),(150,108,92)); p.R((14,4,25,4),(176,132,112)); p.R((14,7,25,7),(124,88,76))
T['tool_magnifier']=im
TPOS={'tool_coin_jar':(392,165),'tool_polaroid_camera':(424,171),'tool_emotion_scanner':(306,172),'tool_thermometer':(234,179),'tool_magnifier':(408,185)}
with open(D8+'/_positions.txt','w') as f:
    for n in ['tool_emotion_scanner','tool_thermometer','tool_coin_jar','tool_polaroid_camera','tool_magnifier']:
        T[n].save(D8+f'/{n}.png'); f.write(f'{n} {T[n].size[0]}x{T[n].size[1]} {TPOS[n]}\n')

# small wall shelf under the cork board (tools stand on it)
WDc=[(145,110,117),(133,99,106),(124,91,98),(115,84,91),(102,74,83),(84,58,69)]
sh_=new(94,12); sd=ImageDraw.Draw(sh_)
sd.rectangle([0,0,93,2],fill=WDc[0]+(255,)); sd.rectangle([0,3,93,6],fill=WDc[2]+(255,)); sd.rectangle([0,7,93,7],fill=WDc[4]+(255,))
for bx in (8,80):
    sd.polygon([(bx,8),(bx+6,8),(bx+6,11),(bx+3,11)],fill=WDc[3]+(255,))
    sd.rectangle([bx,8,bx+1,11],fill=WDc[2]+(255,))
random.seed(5); sq_=sh_.load()
for _ in range(40):
    x=random.randrange(1,92); y=random.randrange(3,7); sq_[x,y]=random.choice([WDc[1],WDc[3]])+(255,)
sh_.save(ART+'/03_便利贴板/wall_shelf.png')
# =====================================================================================
# occlusion shadows: front items darken the back layer just above / behind their top edges
# =====================================================================================
occ=new(CW,CH); oq=occ.load()
def shade(x0,x1,ytop,rows=3,a=60):
    for i in range(rows):
        y=ytop-1-i
        for x in range(max(0,x0),min(CW,x1)):
            if 0<=y<CH: oq[x,y]=(46,34,56,max(8,a-i*18))
shade(0,240,CY); shade(DX,DX+DW,DY); shade(PX+6,PX+ph.width-6,PY+3)
shade(386,480,206,2,40)
occ.save(ART+'/09_桌面/front_occlusion.png')
POS['tools']=TPOS
print(POS)
