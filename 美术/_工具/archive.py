import sys, random
sys.path.insert(0, sys.argv[2])
from pixkit import *
from PIL import Image, ImageDraw
D=sys.argv[1]; S=sys.argv[2]
W=H=149; HX=HY=15; HW=HH=119; HR=3
img,hole=flat_frame(W,H,HX,HY,HW,HH,HR)
texture(img, seed=11)
groove(img)
px=img.load(); d=ImageDraw.Draw(img)
def put(x,y,c): px[x,y]=c+(255,)
for (cx,cy) in [(8,8),(W-11,8),(8,H-14),(W-11,H-14)]: screw(img,cx,cy)
# top: brand badge (debossed plate) + vents
d.rectangle([16,7,38,11],fill=P[2]+(255,)); d.line([16,7,38,7],fill=P[4]+(255,)); d.line([16,7,16,11],fill=P[4]+(255,))
d.line([17,12,39,12],fill=P[0]+(255,)); d.line([39,8,39,12],fill=P[0]+(255,))
for x in (19,21): put(x,9,P[5])
for x in range(24,36,2): put(x,9,P[4])
for i in range(5):
    x=96+i*7
    for xx in range(x,x+4): put(xx,7,P[5]); put(xx,8,P[6]); put(xx,9,P[0])
# bottom row y=139..143
by=H-10
# floppy slot
d.line([46,by+1,92,by+1],fill=P[6]+(255,)); d.line([46,by+2,92,by+2],fill=RC[0]+(255,)); d.line([46,by+3,92,by+3],fill=P[0]+(255,))
put(45,by+1,P[5]); put(45,by+2,P[5]); put(93,by+2,P[0])
d.line([46,by,92,by],fill=P[3]+(255,))
# eject button
d.rectangle([96,by+1,100,by+3],fill=P[2]+(255,)); d.line([96,by+1,100,by+1],fill=P[0]+(255,)); d.line([96,by+3,100,by+3],fill=P[5]+(255,)); put(101,by+2,P[5])
# LEDs (off): power + disk
for lx in (110,116):
    d.rectangle([lx-1,by+1,lx+2,by+4],fill=P[4]+(255,))
put(110,by+2,(82,63,63)); put(111,by+2,(82,63,63)); put(110,by+3,(70,56,56)); put(111,by+3,(70,56,56)); put(110,by+2,(109,91,89))
put(116,by+2,(96,74,60)); put(117,by+2,(96,74,60)); put(116,by+3,(84,64,52)); put(117,by+3,(84,64,52)); put(116,by+2,(120,98,84))
# rocker power switch
d.rectangle([124,by,132,by+4],fill=P[5]+(255,)); d.rectangle([125,by+1,131,by+3],fill=P[3]+(255,))
d.rectangle([125,by+1,127,by+3],fill=P[1]+(255,)); put(125,by+1,P[0])
scuffs(img,[(18,120,3),(130,140,3),(140,50,2),(6,90,2),(60,144,3)])
for (x,y) in [(13,13),(14,12),(134,13)]:
    if px[x,y][3]: put(x,y,(30,33,44))
img.save(D+'/archive_frame.png')
# LED-on sprites
Image.new('RGBA',(2,2),(126,214,152,255)).save(D+'/archive_led_power_on.png')
Image.new('RGBA',(2,2),(232,178,96,255)).save(D+'/archive_led_disk_on.png')
off=screen_off(hole); off.save(D+'/archive_screen_off.png')

# ---------- screen-on UI skin (119x119) ----------
ui=Image.new('RGBA',(HW,HH),(0,0,0,0)); up=ui.load(); u=ImageDraw.Draw(ui)
DESK=(52,56,92); DESK2=(48,52,86)
CARD=(104,120,196); CARD2=(99,114,188); CARDL=(138,152,214); CARDS=(84,96,168); NAVY=(64,60,110)
PAN=(150,160,168); PAN2=(145,155,163); PANL=(176,184,190); PANS=(122,132,142)
for y in range(HH):
    for x in range(HW):
        up[x,y]=(DESK if y%2==0 else DESK2)+(255,)
# document card y0..73 with dog-ear 14px at top-right
DE=14
for y in range(0,74):
    for x in range(0,HW):
        if x>HW-1-DE+y and y<DE: continue      # cut corner
        up[x,y]=(CARD if y%2==0 else CARD2)+(255,)
# card edges
for x in range(0,HW-DE): up[x,0]=CARDL+(255,)
for y in range(0,74): up[0,y]=CARDL+(255,)
for x in range(0,HW): up[x,73]=CARDS+(255,)
for y in range(DE,74): up[HW-1,y]=CARDS+(255,)
# folded flap (triangle) lighter, with crease shadow
for y in range(0,DE):
    for x in range(HW-DE,HW-DE+y+1):
        up[x,y]=CARDL+(255,)
    up[HW-DE+y,y]=CARDS+(255,)          # diagonal crease
    if y+1<DE: up[HW-DE-1+0,y]=CARDS+(255,) if y==0 else up[HW-DE-1,y]
for x in range(HW-DE,HW): up[x,DE]=CARDS+(255,)
# paper grain on card
random.seed(3)
for y in range(1,73):
    for x in range(1,HW-1):
        if up[x,y][:3] in (CARD,CARD2) and random.random()<0.04: up[x,y]=CARDS+(255,) if random.random()<0.6 else CARDL+(255,)
# photo slot 7..44 x 7..66 (inset) with photo-mount corners
u.rectangle([7,7,44,66],fill=(150,162,172,255)); u.rectangle([7,7,44,66],outline=NAVY+(255,))
u.line([8,8,43,8],fill=(122,132,146,255)); u.line([8,8,8,65],fill=(122,132,146,255))
for (cx,cy,dx,dy) in [(8,9,1,1),(43,9,-1,1),(8,64,1,-1),(43,64,-1,-1)]:
    for k in range(4):
        for j in range(4-k): up[cx+dx*j,cy+dy*k-dy]=(214,220,232,255)
# seal box 52..67 x 7..37 dashed
for x in range(52,68):
    if x%2==0: up[x,7]=NAVY+(255,); up[x,37]=NAVY+(255,)
for y in range(7,38):
    if y%2==0: up[52,y]=NAVY+(255,); up[67,y]=NAVY+(255,)
# text rows: dotted base rules
for (x0,x1,yb) in [(74,97,22),(74,112,37),(52,112,52),(52,112,67)]:
    for x in range(x0,x1+1):
        if x%2==0: up[x,yb]=CARDS+(255,)
    up[x0,yb-6]=CARDL+(255,)   # tiny tick marking field start
# lower grey panel y74..118
for y in range(74,HH):
    for x in range(HW):
        up[x,y]=(PAN if y%2==0 else PAN2)+(255,)
for x in range(HW): up[x,74]=PANL+(255,); up[x,HH-1]=PANS+(255,)
for y in range(74,HH): up[0,y]=PANL+(255,); up[HW-1,y]=PANS+(255,)
# search box
u.rectangle([5,80,80,90],fill=(206,212,216,255)); u.line([5,80,80,80],fill=PANS+(255,)); u.line([5,80,5,90],fill=PANS+(255,))
u.line([6,91,81,91],fill=PANL+(255,)); u.line([81,81,81,91],fill=PANL+(255,))
# magnifier icon
for (x,y) in [(9,83),(10,82),(11,82),(12,83),(12,84),(11,85),(10,85),(9,84)]: up[x,y]=NAVY+(255,)
up[13,86]=NAVY+(255,); up[14,87]=NAVY+(255,)
# prev / next buttons
def btn(x0,arrow):
    u.rectangle([x0,80,x0+14,90],fill=PAN+(255,)); u.line([x0,80,x0+14,80],fill=PANL+(255,)); u.line([x0,80,x0,90],fill=PANL+(255,))
    u.line([x0,90,x0+14,90],fill=PANS+(255,)); u.line([x0+14,80,x0+14,90],fill=PANS+(255,))
    cx=x0+7
    pts=[(cx-2,85),(cx+1,82),(cx+1,88)] if arrow<0 else [(cx+2,85),(cx-1,82),(cx-1,88)]
    u.polygon(pts,fill=NAVY+(255,))
btn(85,-1); btn(102,1)
# status strip
u.rectangle([5,97,113,112],fill=(136,146,156,255)); u.line([5,97,113,97],fill=PANS+(255,)); u.line([5,112,113,112],fill=PANL+(255,))
for y in (101,106):
    for x in range(8,60,3): up[x,y]=PANS+(255,)
u.rectangle([108,106,110,109],fill=NAVY+(255,))   # cursor block
# mask to hole
hm=hole.load()
for y in range(HH):
    for x in range(HW):
        if not hm[x,y]: up[x,y]=(0,0,0,0)
ui.save(D+'/archive_ui_bg.png')

# ---------- previews ----------
preview([(off,(HX,HY)),(img,(0,0))],(W,H),4,D+'/预览_关机_4x.png')
demo=ui.copy(); dd=ImageDraw.Draw(demo)
try:
    ph=Image.open(S+'/c_daodun.png').crop((95,20,215,140)).convert('RGBA').resize((36,58))
    demo.alpha_composite(ph,(8,8))
except Exception as e: print(e)
for (x0,x1,yb) in [(74,97,22),(74,112,37),(52,112,52),(52,112,67)]:
    dd.rectangle([x0,yb-6,x1,yb-2],fill=NAVY+(255,))
dd.rectangle([54,9,65,35],fill=(150,70,90,255))
for y in (101,106): dd.line([8,y,60,y],fill=(64,60,110,255))
lp=Image.open(D+'/archive_led_power_on.png'); ld=Image.open(D+'/archive_led_disk_on.png')
preview([(demo,(HX,HY)),(img,(0,0)),(lp,(110,by+2)),(ld,(116,by+2))],(W,H),4,D+'/预览_开机_4x.png')
print('ok')
