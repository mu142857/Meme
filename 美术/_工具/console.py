"""05 监控控制台：对讲机、人脸识别读数窗、信号旋钮、归档键、封存键（翻盖）、指示灯。深灰紫喷漆金属。"""
import sys, os, random, math
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from pixkit import RC
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import Delaunay
ART=os.path.dirname(HERE); D=ART+'/05_监控控制台'
random.seed(51); np.random.seed(51)
# slate-purple painted metal, light -> dark, + outlines
S=[(156,154,168),(138,136,152),(122,120,138),(106,104,124),(90,88,108),(70,62,84),(50,42,60)]
SS=set(S[:4])
CX,CY=14,226; W,H=183,37; PANEL=28    # top panel rows 0..27, front lip 28..33, shadow 34..36
img=Image.new('RGBA',(W,H),(0,0,0,0)); px=img.load()
def put(x,y,c,a=255,im=None):
    q=(im or img).load() if im else px
    if 0<=x<W and 0<=y<H: q[x,y]=c+(a,)
# --- body: top panel (slight trapezoid), front lip ---
for y in range(PANEL):
    inset=max(0,2-y//4)
    for x in range(inset,W-inset): put(x,y,S[1] if y<3 else S[2])
for y in range(PANEL,PANEL+6):
    for x in range(W): put(x,y,S[3] if y<PANEL+4 else S[4])
for x in range(2,W-2): put(x,0,S[5])
for x in range(W): put(x,PANEL,S[0]); put(x,PANEL-1,S[4]); put(x,PANEL+5,S[6])
for y in range(H-3):
    if px[0,y][3]: put(0,y,S[5]) 
    if px[1,y][3] and y<PANEL: put(1,y,S[0])
for y in range(H-3):
    for x in range(W-1,0,-1):
        if px[x,y][3]: put(x,y,S[6]); 
        if px[x,y][3]: break
for y in range(PANEL+6,H):
    for x in range(2,W-2): put(x,y,(26,20,32),100 if y==PANEL+6 else 60)
# --- facets + grain on panel ---
step=11
pts=[(gx+random.uniform(-3,3),gy+random.uniform(-3,3)) for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
sh={i:random.choice([-1,0,0,0,1]) for i in range(len(tri.simplices))}
src=img.copy().load()
for y in range(2,PANEL-1):
    for x in range(2,W-2):
        c=src[x,y][:3]
        if c in SS: put(x,y,S[max(0,min(3,S.index(c)+sh[simp[y,x]]))])
for y in range(2,PANEL-1):
    for x in range(2,W-2):
        c=px[x,y][:3]
        if c in SS and random.random()<0.04:
            i=S.index(c); put(x,y,S[min(3,i+1)] if random.random()<0.6 else S[max(0,i-1)])
d=ImageDraw.Draw(img)
def rect(x0,y0,x1,y1,c): d.rectangle([x0,y0,x1,y1],fill=c+(255,))
def inset(x0,y0,x1,y1,fill):
    rect(x0,y0,x1,y1,fill); d.line([x0,y0,x1,y0],fill=S[5]+(255,)); d.line([x0,y0,x0,y1],fill=S[5]+(255,))
    d.line([x0,y1,x1,y1],fill=S[0]+(255,)); d.line([x1,y0,x1,y1],fill=S[0]+(255,))
def screw(x,y): put(x,y,S[0]); put(x+1,y,S[4]); put(x,y+1,S[4]); put(x+1,y+1,S[5])
for (x,y) in [(3,3),(W-5,3),(3,PANEL-4),(W-5,PANEL-4)]: screw(x,y)
# panel seams between sections
for sx in (35,126,155):
    for y in range(3,PANEL-2): put(sx,y,S[5]); put(sx+1,y,S[0])

# ---------- 1. intercom base (x 4..37) ----------
inset(5,5,32,24,S[3])
for y in range(8,22,2):                     # speaker grille
    for x in range(8,19,2): put(x+(y//2)%2,y,S[6])
# push-to-talk key
rect(21,9,30,19,S[6]); rect(22,9,29,17,(150,150,162)); d.line([22,9,29,9],fill=(196,196,206,255)); d.line([22,17,29,17],fill=(110,110,124,255))
for (x,y) in [(25,10),(24,11),(25,11),(26,11),(24,12),(25,12),(26,12),(24,13),(25,13),(26,13),(23,12),(27,12),(23,13),(27,13),(24,14),(25,14),(26,14),(25,15),(24,16),(25,16),(26,16)]: put(x,y,S[5])   # mic glyph
PTT=(21,9,30,19)
# ---------- 2. face-recognition readout + signal knobs (x 42..111) ----------
rect(38,3,123,16,S[6]); rect(39,4,122,15,(28,34,32))                   # display window (off)
d.line([39,4,122,4],fill=(20,24,24,255)); d.line([40,16,124,16],fill=S[0]+(255,))
DISP=(40,5,121,14)                                                      # text area (inner)
for (x,y) in [(38,3),(123,3),(38,16),(123,16)]: put(x,y,S[5])
def knob(kx,ky,r=4):
    for yy_ in range(-r,r+1):
        for xx_ in range(-r,r+1):
            dd=xx_*xx_+yy_*yy_
            if dd<=r*r+1:
                c=(44,40,52)
                if dd>=(r-1)*(r-1)+1: c=(30,26,36)
                if xx_+yy_<=-r+1 and dd<r*r: c=(78,74,90)
                put(kx+xx_,ky+yy_,c)
    put(kx,ky-r+1,(214,212,220)); put(kx,ky-r+2,(170,168,180))            # indicator line
    for a in range(0,360,45):                                            # tick marks
        t=math.radians(a-90); put(kx+round((r+2)*math.cos(t)),ky+round((r+2)*math.sin(t)),S[5])
knob(58,22); knob(102,22)
# small labels: tiny bars (H / V)
for x in range(64,68): put(x,22,S[5])
for y in range(20,25): put(109,y,S[5])
# ---------- 3. ARCHIVE key (x 114..144) ----------
G=[(150,206,164),(122,184,140),(100,160,118),(74,124,90),(52,92,66)]
inset(128,4,153,25,S[4])
def archive_key(im,down=False):
    q=im.load(); o=1 if down else 0
    def p(x,y,c): q[x,y]=c+(255,)
    for y in range(6+o,22+o):
        for x in range(131,151): p(x,y,G[1])
    for x in range(131,151): p(x,6+o,G[0]); p(x,21+o,G[3])
    for y in range(6+o,22+o): p(131,y,G[0]); p(150,y,G[3])
    if not down:
        for x in range(132,151): p(x,22,G[4]); p(x,23,G[4])
    for (x,y) in [(135,14),(136,15),(137,16),(138,17),(139,16),(140,15),(141,14),(142,13),(143,12),(144,11),(145,10)]:  # check mark
        p(x,y+o,(236,244,236)); p(x,y+1+o,G[3])
archive_key(img)
ARCH_KEY=(131,6,150,23)
# ---------- 4. SEAL button under hazard flip-cover (x 148..180) ----------
inset(157,3,180,25,S[4])
# red mushroom (drawn under cover; visible when open)
RED=[(240,150,156),(212,96,108),(176,64,80),(130,44,60),(90,30,44)]
def seal_btn(im,down=False):
    q=im.load(); o=1 if down else 0
    for yy_ in range(-7,8):
        for xx_ in range(-9,10):
            if (xx_/8.5)**2+(yy_/7.5)**2<=1:
                c=RED[1]
                if (xx_/8.5)**2+(yy_/7.5)**2>0.72: c=RED[3] if xx_+yy_>0 else RED[2]
                if xx_<-2 and yy_<-2 and (xx_/8.5)**2+(yy_/7.5)**2<0.5: c=RED[0]
                q[169+xx_,14+yy_+o]=c+(255,)
    if not down:
        for xx_ in range(-8,9): q[169+xx_,22]=RED[4]+(255,)
def hazard_cover(im,closed=True):
    q=im.load()
    YL=(226,196,92); BK=(52,46,56); EDGE=(150,124,60)
    if closed:
        for y in range(5,24):
            for x in range(159,179):
                q[x,y]=(YL if ((x+y)//4)%2==0 else BK)+(255,)
        for x in range(159,179): q[x,5]=(246,226,150,255); q[x,23]=EDGE+(255,)
        for y in range(5,24): q[159,y]=(246,226,150,255); q[178,y]=EDGE+(255,)
        # lock icon plate
        for y in range(10,19):
            for x in range(163,176): q[x,y]=(232,228,214,255)
        for x in range(163,176): q[x,10]=(250,248,240,255); q[x,18]=(170,164,150,255)
        for (x,y) in [(167,12),(168,11),(169,11),(170,11),(171,12),(167,13),(171,13)]: q[x,y]=BK+(255,)
        for y in range(14,18):
            for x in range(166,173): q[x,y]=BK+(255,)
        q[169,15]=(232,228,214,255); q[169,16]=(232,228,214,255)
        for x in range(160,178): q[x,24]=(26,20,32,140)            # cover shadow
    else:
        # cover flipped up: seen edge-on as a thin striped plate above the housing (goes above the panel)
        for y in range(0,3):
            for x in range(159,179):
                q[x,y]=(YL if (x//4)%2==0 else BK)+(255,)
        for x in range(159,179): q[x,0]=(246,226,150,255); q[x,2]=EDGE+(255,)
        for x in (160,177): q[x,3]=(110,104,120,255); q[x,4]=(110,104,120,255)   # hinges
# hinge bar
for x in range(158,180): put(x,4,S[6])
base_closed=img.copy()
hazard_cover(img,closed=True)
SEAL=(159,5,178,24)
# ---------- 5. lamps on the back edge ----------
LAMPS=[(104,1),(110,1),(116,1)]
for (x,y) in LAMPS:
    rect(x-1,y,x+2,y+1,S[6])
img.save(D+'/console.png')
# ---------- state overlays (all W x H, placed at the same origin) ----------
def blank(): return Image.new('RGBA',(W,H),(0,0,0,0))
o=blank(); rect_d=ImageDraw.Draw(o)
# archive key pressed: redraw region from clean body then key down
ak=base_closed.copy(); archive_key(ak,down=True); ak=ak.crop((128,4,154,26)); o.alpha_composite(ak,(128,4)); o.save(D+'/console_archive_down.png')
co=base_closed.copy(); seal_btn(co); hazard_cover(co,closed=False); co.crop((157,0,181,26)).save(D+'/_tmp.png')
o=blank(); o.alpha_composite(Image.open(D+'/_tmp.png'),(157,0)); o.save(D+'/console_seal_open.png')
cd=base_closed.copy(); seal_btn(cd,down=True); hazard_cover(cd,closed=False)
o=blank(); o.alpha_composite(cd.crop((157,0,181,26)),(157,0)); o.save(D+'/console_seal_down.png')
os.remove(D+'/_tmp.png')
pt=blank(); q=pt.load()
for y in range(10,19):
    for x in range(22,30): q[x,y]=(130,130,144,255)
for (x,y) in [(25,11),(24,12),(25,12),(26,12),(24,13),(25,13),(26,13),(24,14),(25,14),(26,14),(23,13),(27,13),(23,14),(27,14),(24,15),(25,15),(26,15),(25,16),(24,17),(25,17),(26,17)]: q[x,y]=S[5]+(255,)
pt.save(D+'/console_ptt_down.png')
disp=blank(); q=disp.load()
for y in range(4,16):
    for x in range(39,123): q[x,y]=((44,70,58) if y%2==0 else (40,64,54))+(255,)
disp.save(D+'/console_display_on.png')      # screen glow; text drawn by Godot in DISP area
lamps=blank(); q=lamps.load()
for (x,y),c in zip(LAMPS,[(126,214,152),(232,196,96),(236,92,104)]):
    for (a,b) in [(0,0),(1,0)]: q[x+a,y+b]=c+(255,)
    q[x,y]=(min(255,c[0]+30),min(255,c[1]+30),min(255,c[2]+30),255)
lamps.save(D+'/console_lamps_on.png')
# ---------- gooseneck microphone (absolute canvas 480x270) ----------
mic=Image.new('RGBA',(480,270),(0,0,0,0)); md=ImageDraw.Draw(mic)
def bez(pts,n=200):
    m=len(pts)-1; out=[]
    for i in range(n+1):
        t=i/n
        out.append((sum(math.comb(m,k)*(1-t)**(m-k)*t**k*pts[k][0] for k in range(m+1)),sum(math.comb(m,k)*(1-t)**(m-k)*t**k*pts[k][1] for k in range(m+1))))
    return out
neck=bez([(CX+14,CY+6),(CX+12,CY-6),(CX+2,CY-12),(CX-1,CY-20)])
md.line(neck,fill=(36,30,42,255),width=3)
for i,(x,y) in enumerate(neck):
    if i%6<3: mic.putpixel((round(x),round(y)),(96,90,106,255))     # coiled gooseneck ribs
hx,hy=CX-6,CY-29
md.rectangle([hx,hy,hx+8,hy+10],fill=(30,26,36,255))
md.rectangle([hx+1,hy+1,hx+7,hy+9],fill=(52,46,60,255))
for y in range(hy+2,hy+9):
    for x in range(hx+2,hx+7):
        if (x+y)%2==0: mic.putpixel((x,y),(96,90,108,255))
md.line([hx+1,hy+1,hx+7,hy+1],fill=(150,146,160,255)); md.line([hx+1,hy+1,hx+1,hy+9],fill=(120,116,132,255))
md.line([hx+2,hy+10,hx+6,hy+10],fill=(26,20,32,160))
mic.save(D+'/console_mic.png')

# ---------- previews ----------
scene=Image.open(ART+'/预览_整张桌面_3x.png').resize((480,270),Image.NEAREST).convert('RGBA')
scene.alpha_composite(img,(CX,CY)); scene.alpha_composite(mic)
scene.alpha_composite(disp,(CX,CY)); scene.alpha_composite(lamps,(CX,CY))
sd=ImageDraw.Draw(scene)
from PIL import ImageFont
f=ImageFont.truetype('/Users/jiamulin/Desktop/程序programs/小游戏/Linger/house-rules/Shared/PixelFont.ttf',14)
m=Image.new('L',(480,270),0); dm=ImageDraw.Draw(m); dm.fontmode='1'; dm.text((CX+40,CY+4-f.getbbox('未')[1]),'未识别到人脸',font=f,fill=255)
scene.paste(Image.new('RGBA',(480,270),(150,236,170,255)),(0,0),m)
scene.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_桌面_3x.png')
scene.crop((0,180,205,270)).resize((205*6,90*6),Image.NEAREST).convert('RGB').save(D+'/预览_细节_6x.png')
# states strip
strip=Image.new('RGBA',(W*2+10,H*2+10),(58,50,66,255))
a=img.copy(); strip.alpha_composite(a,(0,0))
b=img.copy(); b.alpha_composite(Image.open(D+'/console_seal_open.png')); b.alpha_composite(Image.open(D+'/console_archive_down.png')); strip.alpha_composite(b,(W+10,0))
c_=img.copy(); c_.alpha_composite(Image.open(D+'/console_seal_down.png')); c_.alpha_composite(pt); strip.alpha_composite(c_,(0,H+10))
d_=img.copy(); d_.alpha_composite(disp); d_.alpha_composite(lamps); strip.alpha_composite(d_,(W+10,H+10))
strip.resize((strip.width*4,strip.height*4),Image.NEAREST).convert('RGB').save(D+'/预览_状态_4x.png')
print('ok')
