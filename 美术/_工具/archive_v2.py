"""02 档案电脑 v2：冷灰紫外壳、窄边框+下巴、薄胶圈；界面按 14 号字重排。"""
import sys, os, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from pixkit import rr_mask, RC
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.spatial import Delaunay
ART=os.path.dirname(HERE); D=ART+'/02_档案电脑'
FONT='/Users/jiamulin/Desktop/程序programs/小游戏/Linger/house-rules/Shared/PixelFont.ttf'
CROP=HERE+'/素材裁切'
# cool lavender-grey plastic, plum outlines
C=[(186,182,192),(174,169,182),(162,155,171),(148,140,158),(128,118,140),(106,86,104),(80,62,82)]
CS=set(C[:4])
W=H=149; B=8; CHIN=16; HX=HY=B; HW=W-2*B; HH=H-B-CHIN   # screen 133x125
def put(px,x,y,c): px[x,y]=c+(255,)

# ---------------- frame ----------------
img=Image.new('RGBA',(W,H),C[1]+(255,)); px=img.load()
for y in range(H):
    for x in range(W):
        c=C[1]
        if y>=HY+HH: c=C[2]
        if y>=H-4: c=C[3]
        put(px,x,y,c)
# chin seam
for x in range(2,W-2): put(px,x,HY+HH+2,C[4]); put(px,x,HY+HH+3,C[0])
# outlines
for x in range(W):
    put(px,x,0,C[5]); put(px,x,1,C[0]); put(px,x,H-1,C[6]); put(px,x,H-2,C[4])
for y in range(H):
    put(px,0,y,C[5]); put(px,1,y,C[0]); put(px,W-1,y,C[6]); put(px,W-2,y,C[4])
put(px,W-1,0,C[5]); put(px,0,H-1,C[5])
# soft facets + light grain (smoother than the CCTV monitor)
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
        if c not in CS: continue
        i=C.index(c); v=max(0,min(3,i+shift[simp[y,x]]))
        put(px,x,y,C[v])
for y in range(3,H-3):
    for x in range(3,W-3):
        c=px[x,y][:3]
        if c not in CS: continue
        i=C.index(c); r=random.random()
        if r<0.018 and i<3: put(px,x,y,C[i+1])
        elif r<0.028 and i>0: put(px,x,y,C[i-1])
# thin gasket (2px) around the screen hole
for y in range(HY-2,HY+HH+2):
    for x in range(HX-2,HX+HW+2):
        outer = x in (HX-2,HX+HW+1) or y in (HY-2,HY+HH+1)
        if outer: put(px,x,y,RC[1])
        else:
            if x==HX-1 or y==HY-1: put(px,x,y,RC[0])
            elif x==HX+HW or y==HY+HH: put(px,x,y,RC[2])
hole=rr_mask(HW,HH,2); hm=hole.load()
for y in range(HH):
    for x in range(HW):
        if hm[x,y]: px[HX+x,HY+y]=(0,0,0,0)
# chin details, y 138..144
cy=HY+HH+6
# logo: muted 4-stripe badge + embossed name bars
for i,col in enumerate([(196,132,140),(206,170,112),(150,176,140),(132,140,190)]):
    for x in range(8,15): put(px,x,cy+i,col)
for y in range(cy,cy+4): put(px,7,y,C[4])
for x in range(18,34,2): put(px,x,cy+1,C[4]); put(px,x,cy+2,C[0])
# floppy slot + eject
for x in range(52,96):
    put(px,x,cy,C[3]); put(px,x,cy+1,C[6]); put(px,x,cy+2,RC[0]); put(px,x,cy+3,C[0])
put(px,51,cy+1,C[5]); put(px,51,cy+2,C[5])
for x in range(98,103): put(px,x,cy+1,C[2]); put(px,x,cy+3,C[5]); put(px,x,cy+2,C[2])
for x in range(98,103): put(px,x,cy+1,C[0])
# LEDs (off) + power button
for lx in (116,121):
    for y in range(cy,cy+4):
        for x in range(lx-1,lx+3): put(px,x,y,C[4])
put(px,116,cy+1,(82,63,63)); put(px,117,cy+1,(82,63,63)); put(px,116,cy+2,(70,56,56)); put(px,117,cy+2,(70,56,56))
put(px,121,cy+1,(96,74,60)); put(px,122,cy+1,(96,74,60)); put(px,121,cy+2,(84,64,52)); put(px,122,cy+2,(84,64,52))
for y in range(cy-1,cy+5):
    for x in range(129,138): put(px,x,y,C[5])
for y in range(cy,cy+4):
    for x in range(130,137): put(px,x,y,C[2])
for x in range(130,137): put(px,x,cy,C[0])
put(px,130,cy+1,C[0]); put(px,133,cy+2,C[5])
img.save(D+'/archive_frame.png')
Image.new('RGBA',(2,2),(126,214,152,255)).save(D+'/archive_led_power_on.png')
Image.new('RGBA',(2,2),(232,178,96,255)).save(D+'/archive_led_disk_on.png')
LED_POS={'power':(HX*0+116,cy+1),'disk':(121,cy+1)}

# screen-off glass (flat LCD-ish CRT, softer than CCTV)
g=Image.new('RGBA',(HW,HH),(0,0,0,0)); gp=g.load()
G=[(44,44,60),(50,50,68),(56,56,76),(62,63,84)]
for y in range(HH):
    for x in range(HW):
        if not hm[x,y]: continue
        dx=abs(x-HW/2)/(HW/2); dy=abs(y-HH/2)/(HH/2); r=max(dx,dy)**4*0.7+(dx*dx+dy*dy)*0.15
        gp[x,y]=(G[3] if r<0.15 else G[2] if r<0.32 else G[1] if r<0.55 else G[0])+(255,)
for y in range(5,50):
    for x in range(5,50):
        s=x+y
        if 18<=s<=20: gp[x,y]=(86,86,110,255)
        elif 24<=s<=24: gp[x,y]=(74,74,98,255)
g.save(D+'/archive_screen_off.png')

# ---------------- UI (14号字) ----------------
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
    for k in range(5): p[bx+2+k,5+k-1]=NAVY+(255,); p[bx+6-k,5+k-1]=NAVY+(255,)
def finish(im):
    p=im.load()
    for y in range(HH):
        for x in range(HW):
            if not hm[x,y]: p[x,y]=(0,0,0,0)
    im.save if False else None
    return im
# LIST
L=base(); d=ImageDraw.Draw(L); p=L.load(); title(L,d)
bin_(d,3,17,96,31)
for (a,b) in [(1,0),(2,0),(3,0),(0,1),(4,1),(0,2),(4,2),(0,3),(4,3),(1,4),(2,4),(3,4),(5,5),(6,6)]: p[6+a,20+b]=NAVY+(255,)
bout(d,99,17,129,31)
bin_(d,3,34,119,110,ROW_A)
ROWS=[35+i*15 for i in range(5)]
for i,y0 in enumerate(ROWS):
    d.rectangle([4,y0,118,y0+14],fill=(ROW_A if i%2==0 else ROW_B)+(255,))
    d.rectangle([6,y0+1,18,y0+13],fill=WINS+(255,)); d.line([6,y0+1,18,y0+1],fill=NAVY+(255,)); d.line([6,y0+1,6,y0+13],fill=NAVY+(255,))
bin_(d,122,34,129,110,WIN2); bout(d,122,34,129,41); bout(d,122,103,129,110)
for (x,y) in [(125,36),(126,36),(124,37),(127,37),(123,38),(128,38)]: p[x,y]=NAVY+(255,)
for (x,y) in [(123,106),(128,106),(124,107),(127,107),(125,108),(126,108)]: p[x,y]=NAVY+(255,)
bout(d,122,43,129,70)
for y in (54,56,58): d.line([124,y,127,y],fill=WINS+(255,))
bin_(d,3,112,129,124,WIN2)
finish(L).save(D+'/archive_ui_list.png')
R=Image.new('RGBA',(115,15),CARD+(255,)); rd=ImageDraw.Draw(R); rd.line([0,0,114,0],fill=CARDL+(255,)); rd.line([0,14,114,14],fill=CARDS+(255,))
R.save(D+'/archive_ui_row_selected.png')
Image.new('RGBA',(1,12),NAVY+(255,)).save(D+'/archive_ui_caret.png')
# DETAIL
Tt=base(); d=ImageDraw.Draw(Tt); p=Tt.load(); title(Tt,d)
bout(d,2,3,15,11)
for (x,y) in [(6,7),(7,6),(7,8),(8,5),(8,9)]: p[x,y]=NAVY+(255,)
for x in range(9,13): p[x,7]=NAVY+(255,)
DE=10; y0c,y1c=17,74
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
d.rectangle([5,19,45,72],fill=(150,162,172,255)); d.rectangle([5,19,45,72],outline=(40,40,70,255))
for (cx,cy_,dx,dy) in [(6,20,1,1),(44,20,-1,1),(6,71,1,-1),(44,71,-1,-1)]:
    for k in range(3):
        for j in range(3-k): p[cx+dx*j,cy_+dy*k]=(214,220,232,255)
FROWS=[18,32,46,60]
for yb in FROWS:
    for x in range(50,HW-4):
        if x%2==0: p[x,yb+13]=CARDS+(255,)
TABS=[(3,44),(46,87),(89,129)]
for i,(a,b) in enumerate(TABS):
    if i==0:
        d.rectangle([a,77,b,90],fill=WINL+(255,)); d.line([a,77,b,77],fill=(232,236,238,255)); d.line([a,77,a,90],fill=(232,236,238,255)); d.line([b,77,b,90],fill=WINS+(255,))
    else: bout(d,a,78,b,90)
bin_(d,3,91,129,124)
for yb in (106,121):
    for x in range(6,127):
        if x%3==0: p[x,yb]=(200,206,210,255)
finish(Tt).save(D+'/archive_ui_detail.png')

# ---------------- previews ----------------
font=ImageFont.truetype(FONT,14)
top=font.getbbox('馆')[1]
def text(im,x,y,s,c):
    m=Image.new('L',im.size,0); dm=ImageDraw.Draw(m); dm.fontmode='1'; dm.text((x,y-top+1),s,font=font,fill=255)
    im.paste(Image.new('RGBA',im.size,c+(255,)),(0,0),m)
def thumb(n,box,s=11):
    return Image.open(CROP+'/'+n).crop(box).convert('RGBA').resize((s,s),Image.LANCZOS)
WH=(238,240,242)
lp=L.copy(); text(lp,4,0,'馆藏检索',WH); text(lp,15,17,'刀盾',NAVY); lp.alpha_composite(Image.open(D+'/archive_ui_caret.png'),(44,18)); text(lp,101,17,'检索',NAVY)
items=[('我的刀盾','c_daodun.png',(95,20,215,140)),('胆子真是肥嘟','c_daishu.png',(0,25,130,145)),('牛来','c_niulai.png',(0,25,140,140)),('大狗叫','c_dagou.png',(110,0,245,137)),('叮咚鸡',None,None)]
for i,(n,f,b) in enumerate(items):
    y0=ROWS[i]
    if i==0: lp.alpha_composite(R,(4,y0))
    if f: lp.alpha_composite(thumb(f,b),(7,y0+2))
    text(lp,22,y0,n,WH if i==0 else NAVY)
text(lp,6,111,'共 8 条',NAVY)
dp=Tt.copy(); text(dp,19,0,'No.0213',WH)
dp.alpha_composite(Image.open(CROP+'/c_daodun.png').crop((110,20,200,135)).convert('RGBA').resize((40,53),Image.LANCZOS),(6,20))
for yb,s in zip(FROWS,['我的刀盾','2026.02','空耳·AI','刀 · 盾']): text(dp,50,yb,s,WH)
for (a,b),s in zip(TABS,['档案','备注','数值']): text(dp,a+7,77,s,NAVY)
for y,s in zip((92,107),['口头禅：我的刀盾？','热度：37.5~38.5℃']): text(dp,6,y,s,NAVY)
lp_on=Image.open(D+'/archive_led_power_on.png'); ld_on=Image.open(D+'/archive_led_disk_on.png')
def wall(w,h):
    bg=Image.new('RGBA',(w,h),(58,50,66,255)); bp=bg.load()
    for y in range(h):
        for x in range(w):
            if (x*7+y*3)%23==0: bp[x,y]=(62,54,71,255)
    return bg
for ui,name in [(lp,'预览_列表页_4x.png'),(dp,'预览_详情页_4x.png'),(g,'预览_关机_4x.png')]:
    bg=wall(W+12,H+12); bg.alpha_composite(ui,(6+HX,6+HY)); bg.alpha_composite(img,(6,6))
    if ui is not g: bg.alpha_composite(lp_on,(6+116,6+cy+1)); bg.alpha_composite(ld_on,(6+121,6+cy+1))
    bg.resize((bg.width*4,bg.height*4),Image.NEAREST).convert('RGB').save(D+'/'+name)
mf=Image.open(ART+'/01_监控屏/monitor_frame_v2.png'); mo=Image.open(ART+'/01_监控屏/monitor_screen_off.png')
full=wall(480,270); ImageDraw.Draw(full).rectangle([0,198,479,269],fill=(92,72,80,255)); ImageDraw.Draw(full).line([0,198,479,198],fill=(116,92,100,255))
full.alpha_composite(mo,(25,24)); full.alpha_composite(mf,(10,9)); full.alpha_composite(lp,(204+HX,9+HY)); full.alpha_composite(img,(204,9))
full.alpha_composite(lp_on,(204+116,9+cy+1))
full.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_桌面占位_3x.png')
print('screen',HW,HH,'chin y',cy)
