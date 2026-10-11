"""08 小仪器 v5：按最终尺寸逐像素画（更多部件和层次），再加奥斯卡式切面明暗。无边缘、无黑色。"""
import os, sys, math, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from PIL import Image, ImageDraw
from oscar_shade import facet
ART=os.path.dirname(HERE); D=ART+'/08_小仪器'
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
OUT={}
METAL=[(222,222,230),(196,196,206),(168,168,182),(140,140,156),(116,114,132)]
DARK=(84,78,98); DARK2=(70,64,84)          # darkest tones: plum-grey, never black
# =============== 情绪扫描仪（测谎仪式）78x58 + 垂下的电极线 ===============
SG=[(208,224,194),(188,208,176),(168,190,158),(148,170,140),(128,150,122),(110,130,106)]
im=new(78,58); d=ImageDraw.Draw(im); R=lambda b,c: d.rectangle(b,fill=c+(255,)); E=lambda b,c: d.ellipse(b,fill=c+(255,))
R((2,14,71,19),SG[0])                       # top face
R((0,20,71,55),SG[2])                       # front face
R((0,20,71,21),SG[1])                       # front top bevel
R((72,16,77,55),SG[4]); R((72,16,77,17),SG[3])   # right side plane (shade)
R((0,52,71,55),SG[3])                       # lower band
# paper rolls + strip
for x0 in (1,62):
    R((x0,3,x0+12,15),(232,228,214)); R((x0,12,x0+12,15),(210,206,192)); R((x0,3,x0+12,4),(246,244,236))
    R((x0+4,7,x0+8,10),(196,190,176)); R((x0+5,8,x0+7,9),(170,164,152))         # roll core
R((12,6,63,12),(238,234,222)); R((12,11,63,12),(220,216,202))
for x in range(12,64):                       # two waveforms
    y=9+round(1.6*math.sin(x*0.55)+ (1.2 if x%11<2 else 0)); im.putpixel((x,max(6,min(11,y))),(206,92,104,255))
    y2=9+round(1.1*math.sin(x*0.32+1.3)); im.putpixel((x,max(6,min(11,y2+1))),(104,126,194,255))
R((12,13,63,14),SG[3])                      # paper shadow on the top face
# styluses
for px_ in (24,36,48):
    d.line([(px_,17),(px_-5,10)],fill=DARK+(255,),width=1); E((px_-1,16,px_+1,18),METAL[1]); im.putpixel((px_-5,10),(206,92,104,255))
# front panel recess
R((6,24,66,50),SG[3]); R((6,24,66,25),SG[5]); R((6,24,7,50),SG[5]); R((6,50,66,50),SG[1]); R((66,24,66,50),SG[1])
# gauge
E((9,28,27,46),METAL[2]); E((10,29,26,45),(238,236,226)); E((10,29,26,30),(222,220,208))
for a in range(-150,-20,26):
    t=math.radians(a); im.putpixel((18+round(6.5*math.cos(t)),37+round(6.5*math.sin(t))),(150,140,130,255))
d.line([(18,37),(23,32)],fill=(200,84,96,255),width=1); im.putpixel((18,37),DARK+(255,))
# toggle + lamp
R((32,28,37,31),SG[4]); R((34,25,35,29),METAL[1]); im.putpixel((34,25),METAL[0]+(255,))
E((51,27,56,32),(176,64,80)); E((52,28,54,30),(220,96,108)); im.putpixel((52,28),(250,176,180,255))
# knobs
for kx in (34,45,56):
    E((kx-3,37,kx+3,43),DARK); E((kx-3,37,kx+1,41),(110,104,124)); im.putpixel((kx,38),METAL[0]+(255,))
# label plate + screws
R((36,45,62,48),(216,210,188)); R((36,45,62,45),(232,228,210))
for x in range(38,60,3): im.putpixel((x,47),(170,160,140,255))
for (x,y) in [(8,26),(64,26),(8,48),(64,48)]: im.putpixel((x,y),SG[0]+(255,)); im.putpixel((x+1,y+1),SG[5]+(255,))
im=facet(im,cell=9,min_area=40,seed=11)
OUT['tool_emotion_scanner']=im
cb=new(18,52); cd=ImageDraw.Draw(cb)          # electrode cable hanging off the shelf edge
pts=[(1,1),(6,8),(9,20),(8,34),(10,42)]
cd.line(pts,fill=(96,88,110,255),width=2); cd.line([(x-0.5,y) for x,y in pts],fill=(140,132,154,255),width=1)
cd.rectangle([6,42,14,46],fill=METAL[2]+(255,)); cd.rectangle([6,42,14,43],fill=METAL[0]+(255,)); cd.rectangle([8,46,12,50],fill=(200,92,104,255))
OUT['tool_emotion_scanner_cable']=cb
# =============== 拍立得 56x46 ===============
CR=[(244,238,222),(230,224,206),(214,208,190),(196,190,172),(176,170,152)]
im=new(56,46); d=ImageDraw.Draw(im); R=lambda b,c: d.rectangle(b,fill=c+(255,)); E=lambda b,c: d.ellipse(b,fill=c+(255,))
R((5,0,20,8),CR[2]); R((5,0,20,1),CR[1]); R((8,3,16,6),(120,132,160)); R((8,3,10,4),(176,190,214))   # viewfinder hump + window
R((33,1,50,8),CR[2]); R((35,3,48,7),(228,234,238)); R((35,3,48,3),(246,248,250)); R((44,4,47,6),(250,252,252))  # flash
R((1,8,51,10),CR[0])                          # top face
R((0,11,51,41),CR[1]); R((0,11,51,12),CR[0])  # front
R((52,9,55,41),CR[3]); R((52,9,55,10),CR[2])  # right side
R((0,33,51,41),CR[2])                         # leatherette band
for y in range(34,41,2):
    for x in range(2+(y//2)%2,50,3): im.putpixel((x,y),CR[3]+(255,))
R((4,41,47,44),CR[4]); R((8,42,43,43),(140,134,120))   # print slot
E((8,13,36,41),(150,146,160)); E((10,15,34,39),(118,114,132)); E((13,18,31,36),(90,86,108))   # lens rings
E((15,20,29,34),(74,84,114)); E((16,21,24,28),(104,122,166)); E((17,22,20,25),(170,190,224)); im.putpixel((18,22),(240,246,252,255))
d.arc((15,20,29,34),start=200,end=250,fill=(150,170,210,255))
E((42,13,48,19),(196,82,96)); E((43,14,46,16),(232,120,130))      # shutter button
for i,c in enumerate([(210,122,114),(218,180,104),(134,172,142),(122,142,196)]): R((43,21+i*3,48,23+i*3),c)
R((53,16,55,20),METAL[2])                                        # strap lug
im=facet(im,cell=9,min_area=40,seed=12)
OUT['tool_polaroid_camera']=im
# =============== 硬币罐 38x56 ===============
im=new(38,56); d=ImageDraw.Draw(im); R=lambda b,c: d.rectangle(b,fill=c+(255,)); E=lambda b,c: d.ellipse(b,fill=c+(255,))
R((4,0,33,7),METAL[2]); R((4,0,33,1),METAL[0]); R((30,0,33,7),METAL[3])
for x in range(6,32,3): R((x,2,x,6),METAL[1])            # ribbed lid edge
R((2,8,35,55),(194,206,214)); R((2,8,35,10),(176,188,198))  # glass
R((32,8,35,55),(170,182,192)); R((2,52,35,55),(178,190,200))   # shaded side + thick bottom
random.seed(5)
coins=[]
for row in range(7):
    for k in range(5):
        cx=5+k*6+(3 if row%2 else 0)+random.randint(-1,1); cy=50-row*3+random.randint(-1,0)
        if row>=5 and not (8<cx<30): continue
        coins.append((cx,cy))
for (cx,cy) in sorted(coins,key=lambda c:c[1]):
    E((cx-3,cy-1,cx+3,cy+2),(206,170,94)); R((cx-2,cy-1,cx+2,cy-1),(238,206,134)); R((cx-2,cy+2,cx+2,cy+2),(170,136,72))
R((5,12,6,48),(238,244,246)); R((8,12,8,30),(222,232,236))      # glass highlights (front)
R((9,16,28,24),(232,224,200)); R((9,16,28,16),(244,238,220))    # paper label
for x in range(12,26,2): im.putpixel((x,20),(196,92,104,255))
im=facet(im,cell=8,min_area=40,seed=13)
OUT['tool_coin_jar']=im
# =============== 测温枪 68x36 ===============
YL=[(240,220,148),(226,202,122),(208,180,100),(186,158,82),(160,134,68),(136,112,58)]
im=new(68,36); d=ImageDraw.Draw(im); R=lambda b,c: d.rectangle(b,fill=c+(255,)); P=lambda pts,c: d.polygon(pts,fill=c+(255,))
P([(6,4),(52,2),(62,6),(62,20),(6,20)],YL[2])                  # body
P([(6,4),(52,2),(60,5),(6,7)],YL[0])                           # top face
R((6,8,61,9),YL[1])                                            # upper side band
R((6,17,61,20),YL[4])                                          # underside
P([(0,6),(7,4),(7,20),(0,18)],METAL[3]); R((0,8,3,16),DARK); R((1,9,2,11),(110,124,160)); im.putpixel((1,9),(200,214,236,255))   # sensor nose
R((8,9,10,15),(206,92,104)); im.putpixel((9,10),(244,150,156,255))   # laser window
R((38,8,56,15),(84,104,96)); R((39,9,55,14),(126,160,140))      # LCD
DIG3={'3':["111","001","111","001","111"],'6':["111","100","111","101","111"],'5':["111","100","111","001","111"]}
LCDc=(52,78,68)
for ch,x0 in (('3',40),('6',44),('5',50)):
    for j,row in enumerate(DIG3[ch]):
        for i_,b in enumerate(row):
            if b=='1': im.putpixel((x0+i_,9+j),LCDc+(255,))
im.putpixel((48,13),LCDc+(255,))      # decimal point -> "36.5"

P([(30,20),(46,20),(52,35),(38,35)],YL[3]); P([(30,20),(46,20),(47,23),(31,23)],YL[2])   # grip
for y in range(24,34,2):
    for x in range(38,50,2):
        if (x-38)>=(y-24)*0.2: im.putpixel((x+(y//2)%2,y),YL[5]+(255,))   # rubber texture
P([(25,20),(30,20),(31,28),(27,28)],(196,82,96)); R((26,21,27,24),(232,124,132))        # trigger
d.line([(22,20),(22,28),(32,30)],fill=YL[4]+(255,),width=1)      # trigger guard
R((16,11,30,12),YL[3])                                           # seam
im=facet(im,cell=9,min_area=40,seed=14)
OUT['tool_thermometer']=im
# =============== 放大镜（横放画，挂的时候转 90°）58x26 ===============
im=new(58,26); d=ImageDraw.Draw(im); E=lambda b,c: d.ellipse(b,fill=c+(255,)); R=lambda b,c: d.rectangle(b,fill=c+(255,))
E((0,0,25,25),METAL[3]); E((1,1,24,24),METAL[1]); E((3,3,22,22),(196,212,224)); E((4,4,21,21),(212,226,236))
d.arc((5,5,20,20),start=200,end=260,fill=(246,250,252,255)); d.arc((6,6,19,19),start=30,end=70,fill=(176,194,210,255))
im.putpixel((7,7),(255,255,255,255)); im.putpixel((8,7),(244,248,250,255))
R((25,10,30,15),METAL[2]); R((25,10,30,10),METAL[0]); R((27,10,27,15),METAL[3])        # ferrule
WDc=[(176,132,110),(156,112,94),(136,96,80),(118,82,70)]
R((31,9,57,16),WDc[1]); R((31,9,57,10),WDc[0]); R((31,15,57,16),WDc[3])
for x in range(33,56,4): R((x,12,x+2,12),WDc[2])               # grain
R((53,12,55,13),(110,96,104))                                   # hanging hole
im=facet(im,cell=8,min_area=40,seed=15)
OUT['tool_magnifier']=im
for n,i in OUT.items(): i.save(D+f'/{n}.png'); print(n,i.size)
