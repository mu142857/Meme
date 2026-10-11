"""06 电话：灰青胶木转盘电话。本体 / 听筒 / 转盘 / 卷线（放下、拿起）分层。"""
import sys, os, random, math
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from PIL import Image, ImageDraw
ART=os.path.dirname(HERE); D=ART+'/06_电话'
random.seed(61)
TL=[(166,198,194),(140,178,176),(116,158,158),(96,138,140),(78,116,120),(60,92,98),(42,66,74),(30,46,54)]   # teal bakelite light->dark
W,H=60,40; PX,PY=204,224          # sprite origin on the 480x270 canvas
def new(): return Image.new('RGBA',(W,H),(0,0,0,0))
def P(im):
    q=im.load()
    def put(x,y,c,a=255):
        if 0<=x<W and 0<=y<H: q[x,y]=c+(a,)
    return put
# ---------------- body ----------------
body=new(); put=P(body); bq=body.load()
# front face: trapezoid y14..33
for y in range(14,34):
    t=(y-14)/19; x0=round(11-7*t); x1=round(48+7*t)
    for x in range(x0,x1+1):
        c=TL[2]
        if y>=31: c=TL[4]
        elif x<x0+2: c=TL[1]
        elif x>x1-2: c=TL[4]
        put(x,y,c)
    put(x0,y,TL[5]); put(x1,y,TL[6])
# top surface (cradle deck) y9..14
for y in range(9,15):
    for x in range(12,48): put(x,y,TL[1] if y<12 else TL[2])
for x in range(12,48): put(x,9,TL[5]); put(x,14,TL[0])
for y in range(9,15): put(11,y,TL[5]); put(48,y,TL[6])
# cradle prongs (visible when handset is lifted)
for cx in (17,42):
    for y in range(5,10):
        for x in range(cx-2,cx+3): put(x,y,TL[2])
    for y in range(5,10): put(cx-2,y,TL[1]); put(cx+2,y,TL[5])
    for x in range(cx-2,cx+3): put(x,5,TL[0])
    put(cx,8,TL[6]); put(cx,9,TL[6])            # hook switch plunger
# subtle grain
for y in range(10,33):
    for x in range(5,55):
        c=bq[x,y]
        if c[3] and c[:3] in (TL[1],TL[2]) and random.random()<0.05:
            put(x,y,TL[3] if random.random()<0.6 else TL[0])
# bottom lip + shadow on desk
for x in range(4,56): put(x,34,TL[7])
for x in range(5,57): put(x,35,(26,20,32),110); put(x,36,(26,20,32),60)
# dial housing ring (dial itself is a separate rotating layer)
DC=(30,24); 
for y in range(-11,12):
    for x in range(-11,12):
        r=math.hypot(x,y)
        if 9.5<r<=11: put(DC[0]+x,DC[1]+y,TL[5] if x+y>0 else TL[1])
        elif r<=9.5: put(DC[0]+x,DC[1]+y,TL[3])
# finger stop (metal, lower right of dial)
for (x,y) in [(39,30),(40,30),(40,31),(41,31),(41,32)]: put(x,y,(212,212,220))
put(42,32,(130,130,144))
body.save(D+'/phone_body.png')
# ---------------- dial (rotatable, 21x21) ----------------
dial=Image.new('RGBA',(21,21),(0,0,0,0)); dq=dial.load()
cx=cy=10
for y in range(21):
    for x in range(21):
        r=math.hypot(x-cx,y-cy)
        if r<=9.4:
            c=(196,198,206) if r>3.6 else (236,234,226)
            if 8.4<r<=9.4: c=(150,152,164)
            if r<=3.6 and r>2.6: c=(186,180,170)
            dq[x,y]=c+(255,)
for k in range(10):                               # finger holes
    a=math.radians(-70-k*29)
    hx=cx+6.2*math.cos(a); hy=cy+6.2*math.sin(a)
    for y in range(21):
        for x in range(21):
            dd_=math.hypot(x-hx,y-hy)
            if dd_<=1.05: dq[x,y]=TL[6]+(255,)
            elif dd_<=1.6 and dq[x,y][3]: dq[x,y]=(160,162,174,255)
dq[cx,cy]=(206,92,104,255); dq[cx-1,cy]=(206,92,104,255)        # number card dot
for x in range(cx-2,cx+3): dq[x,cy+2]=(170,166,156,255)
dial.save(D+'/phone_dial.png')
DIAL_POS=(PX+DC[0]-10,PY+DC[1]-10)
# ---------------- handset (on cradle) ----------------
hs=new(); put=P(hs)
def cup(x0,y0,w,h):
    for y in range(y0,y0+h):
        for x in range(x0,x0+w):
            dx=(x-(x0+w/2-0.5))/(w/2); dy=(y-(y0+h/2-0.5))/(h/2)
            if dx*dx*0.6+dy*dy<=1.05: put(x,y,TL[2])
cup(2,2,14,10); cup(44,2,14,10)
for y in range(3,8):
    for x in range(10,50): put(x,y,TL[2])
# shading: top highlight, bottom shadow
src=hs.load()
for x in range(W):
    col=[y for y in range(H) if src[x,y][3]]
    if not col: continue
    top,bot=min(col),max(col)
    put(x,top,TL[0]); put(x,top+1,TL[1]); put(x,bot,TL[6]); put(x,bot-1,TL[4])
for y in range(H):
    row=[x for x in range(W) if src[x,y][3]]
    if row: put(row[0],y,TL[5]); put(row[-1],y,TL[6])
for x in range(12,48,3): put(x,5,TL[3])            # grip texture
for (x,y) in [(6,11),(7,12),(8,12),(52,11),(53,12)]: put(x,y,(26,20,32),110)   # cast shadow on deck
hs.save(D+'/phone_handset.png')
# ---------------- coiled cord (two states, full canvas) ----------------
def coil(path, im, dark=TL[6], light=TL[3]):
    q=im.load(); n=len(path)
    for i,(x,y) in enumerate(path):
        ox=math.sin(i*1.3)*1.6
        X,Y=round(x+ox),round(y)
        if 0<=X<480 and 0<=Y<270:
            q[X,Y]=dark+(255,)
            if i%3==0 and 0<=X-1<480: q[X-1,Y]=light+(255,)
def line(p0,p1,n):
    return [(p0[0]+(p1[0]-p0[0])*t/n, p0[1]+(p1[1]-p0[1])*t/n) for t in range(n+1)]
c_down=Image.new('RGBA',(480,270),(0,0,0,0))
pts=[]
for t in range(0,61):
    s=t/60; x=PX+4+math.sin(s*math.pi)*-5+s*2; y=PY+10+s*22
    pts.append((x,y))
coil(pts,c_down); c_down.save(D+'/phone_cord_down.png')
c_up=Image.new('RGBA',(480,270),(0,0,0,0))
coil(line((PX+5,PY+30),(PX-2,PY-60),90),c_up); c_up.save(D+'/phone_cord_lifted.png')
# ---------------- previews ----------------
scene=Image.open(ART+'/预览_整张桌面_3x.png').resize((480,270),Image.NEAREST).convert('RGBA')
C5=ART+'/05_监控控制台'
scene.alpha_composite(Image.open(C5+'/console.png'),(14,226)); scene.alpha_composite(Image.open(C5+'/console_mic.png'))
s1=scene.copy(); s1.alpha_composite(c_down); s1.alpha_composite(body,(PX,PY)); s1.alpha_composite(dial,DIAL_POS); s1.alpha_composite(hs,(PX,PY))
s1.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_桌面_3x.png')
s2=scene.copy(); s2.alpha_composite(body,(PX,PY)); s2.alpha_composite(dial.rotate(-40,resample=Image.NEAREST),DIAL_POS); s2.alpha_composite(c_up)
row=Image.new('RGBA',(150,58),(58,50,66,255))
row.alpha_composite(s1.crop((PX-6,PY-14,PX+66,PY+44)),(0,0)); row.alpha_composite(s2.crop((PX-6,PY-14,PX+66,PY+44)),(76,0))
row.resize((150*7,58*7),Image.NEAREST).convert('RGB').save(D+'/预览_细节_放下与拿起_7x.png')
print('ok', DIAL_POS)
