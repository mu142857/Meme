"""04 主机：卧式机箱，档案电脑坐在上面。冷灰紫，和档案电脑一套。"""
import sys, os, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from pixkit import RC
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import Delaunay
ART=os.path.dirname(HERE); D=ART+'/04_主机'
C=[(186,182,192),(174,169,182),(162,155,171),(148,140,158),(128,118,140),(106,86,104),(80,62,82)]
CS=set(C[:4])
W,H=149,30; TOP=3            # 3px top face seen from above
POS=(204,165)
random.seed(41); np.random.seed(41)
img=Image.new('RGBA',(W,H),(0,0,0,0)); px=img.load()
def put(x,y,c,a=255):
    if 0<=x<W and 0<=y<H: px[x,y]=c+(a,)
# top face (lighter, receding: back edge inset 1)
for y in range(TOP):
    for x in range(1 if y==0 else 0, W-(1 if y==0 else 0)): put(x,y,C[0] if y>0 else C[1])
for x in range(1,W-1): put(x,0,C[5])
# front face
for y in range(TOP,H-2):
    for x in range(W): put(x,y,C[1] if y<H-6 else C[2])
for x in range(W): put(x,TOP,C[4]); put(x,TOP+1,C[0])     # edge between top and front
for y in range(TOP,H-2): put(0,y,C[5]); put(1,y,C[0]); put(W-1,y,C[6]); put(W-2,y,C[4])
for x in range(W): put(x,H-3,C[6])
# feet
for fx in (6,W-14):
    for x in range(fx,fx+8): put(x,H-2,RC[1]); put(x,H-1,(30,26,40))
# soft facets + light grain on front face
step=12
pts=[(gx+random.uniform(-3,3),gy+random.uniform(-3,3)) for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
sh={i:random.choice([-1,0,0,0,0,1]) for i in range(len(tri.simplices))}
src=img.copy().load()
for y in range(TOP+2,H-3):
    for x in range(2,W-2):
        c=src[x,y][:3]
        if c in CS and src[x,y][3]:
            i=C.index(c); put(x,y,C[max(0,min(3,i+sh[simp[y,x]]))])
for y in range(TOP+2,H-3):
    for x in range(2,W-2):
        c=px[x,y][:3]
        if c in CS:
            i=C.index(c); r=random.random()
            if r<0.02 and i<3: put(x,y,C[i+1])
            elif r<0.03 and i>0: put(x,y,C[i-1])
d=ImageDraw.Draw(img)
def rect(x0,y0,x1,y1,c): d.rectangle([x0,y0,x1,y1],fill=c+(255,))
def bay(x0,y0,x1,y1):          # recessed drive bay
    rect(x0,y0,x1,y1,C[2]); d.line([x0,y0,x1,y0],fill=C[5]+(255,)); d.line([x0,y0,x0,y1],fill=C[5]+(255,))
    d.line([x0,y1,x1,y1],fill=C[0]+(255,)); d.line([x1,y0,x1,y1],fill=C[0]+(255,))
# left: 5.25" bay (blank cover) + 3.5" floppy
bay(5,7,46,13)
for x in range(8,44,4): put(x,10,C[4])
bay(5,15,46,22)
d.line([12,18,38,18],fill=C[6]+(255,)); d.line([12,19,38,19],fill=RC[0]+(255,)); d.line([12,20,38,20],fill=C[0]+(255,))
rect(40,17,43,18,C[3]); put(40,17,C[0]); put(9,17,(82,63,63))       # eject + floppy LED (off)
# center: logo badge + 7-seg "66" display + turbo button
for i,col in enumerate([(196,132,140),(206,170,112),(150,176,140),(132,140,190)]):
    for x in range(56,62): put(x,8+i,col)
for x in range(64,82,2): put(x,9,C[4]); put(x,10,C[0])
rect(56,14,74,22,(34,30,40))                                   # display window
d.rectangle([56,14,74,22],outline=C[5]+(255,)); d.line([57,23,75,23],fill=C[0]+(255,))
SEG_OFF=(58,44,48)
def seg_digit(ox,oy,col,on=None):
    segs={'a':[(1,0),(2,0),(3,0)],'b':[(4,1),(4,2)],'c':[(4,4),(4,5)],'d':[(1,6),(2,6),(3,6)],'e':[(0,4),(0,5)],'f':[(0,1),(0,2)],'g':[(1,3),(2,3),(3,3)]}
    for k,pts_ in segs.items():
        c=col if (on and k in on) else SEG_OFF
        for (a,b) in pts_: put(ox+a,oy+b,c)
seg_digit(59,15,None); seg_digit(66,15,None)
# turbo button + lock
rect(78,15,85,20,C[2]); d.line([78,15,85,15],fill=C[0]+(255,)); d.line([78,20,85,20],fill=C[5]+(255,)); d.line([85,15,85,20],fill=C[5]+(255,))
for (x,y) in [(90,15),(91,15),(92,15),(89,16),(93,16),(89,17),(93,17),(89,18),(93,18),(90,19),(91,19),(92,19)]: put(x,y,C[5])
for (x,y) in [(90,16),(91,16),(92,16),(90,17),(92,17),(90,18),(91,18),(92,18)]: put(x,y,(176,170,160))
put(91,17,C[6]); put(91,18,C[6])                                 # keyhole
# vents grille
for y in range(8,23,3):
    for x in range(100,118): put(x,y,C[4]); put(x,y+1,C[0])
# right: LEDs + reset (small) + power (big)
for lx in (123,128):
    rect(lx-1,8,lx+2,11,C[4])
put(123,9,(82,63,63)); put(124,9,(82,63,63)); put(123,10,(70,56,56)); put(124,10,(70,56,56))
put(128,9,(96,74,60)); put(129,9,(96,74,60)); put(128,10,(84,64,52)); put(129,10,(84,64,52))
rect(122,15,127,19,C[2]); d.line([122,15,127,15],fill=C[0]+(255,)); d.line([122,19,127,19],fill=C[5]+(255,)); d.line([127,15,127,19],fill=C[5]+(255,))
rect(131,13,143,22,C[5]); rect(132,14,142,21,C[3]); rect(132,14,141,20,C[2])
d.line([132,14,141,14],fill=C[0]+(255,)); d.line([132,14,132,20],fill=C[0]+(255,))
for (x,y) in [(137,16),(137,17),(136,16),(138,16),(135,17),(139,17),(135,18),(139,18),(136,19),(137,19),(138,19)]: put(x,y,C[5])  # power glyph
# scuffs
for (sx,sy,l) in [(20,25,3),(70,24,4),(110,25,3)]:
    for k in range(l): put(sx+k,sy,C[0])
img.save(D+'/pc_case.png')
# lit states
on=Image.new('RGBA',(W,H),(0,0,0,0)); po=on.load()
for (x,y) in [(123,9),(124,9),(123,10),(124,10)]: po[x,y]=(126,214,152,255)
for (x,y) in [(128,9),(129,9),(128,10),(129,10)]: po[x,y]=(232,178,96,255)
on.save(D+'/pc_case_leds_on.png')
dg=Image.new('RGBA',(W,H),(0,0,0,0)); px_bak=px
px=dg.load()
seg_digit(59,15,(246,108,96),on='acdefg'); seg_digit(66,15,(246,108,96),on='acdefg')   # "66"
dg.save(D+'/pc_case_display_66.png')
px=px_bak
# shadow on wall
sh_=Image.new('RGBA',(W+4,H+3),(0,0,0,0)); sp=sh_.load()
for y in range(3,H):
    for x in range(4,W+4): sp[x,y]=(20,14,26,95)
sh_.save(D+'/pc_case_shadow.png')

# ---------- preview: full scene ----------
M1=ART+'/01_监控屏'; M2=ART+'/02_档案电脑'; B3=ART+'/03_便利贴板'
CW,CH=480,270
s=Image.new('RGBA',(CW,CH),(58,50,66,255)); spx=s.load()
for y in range(CH):
    for x in range(CW):
        if (x*7+y*3)%23==0: spx[x,y]=(62,54,71,255)
dd=ImageDraw.Draw(s)
dd.rectangle([0,198,CW-1,CH-1],fill=(92,72,80,255)); dd.line([0,198,CW-1,198],fill=(116,92,100,255))   # desk (placeholder)
for f in [M1+'/monitor_shadow.png',M2+'/archive_shadow.png',M1+'/cable_monitor_power.png',M1+'/cable_monitor_video.png',
          M2+'/cable_archive_power.png',M2+'/cable_archive_data.png',M1+'/monitor_back.png',M2+'/archive_back.png',M1+'/monitor_feet.png']:
    s.alpha_composite(Image.open(f))
s.alpha_composite(sh_,POS); s.alpha_composite(img,POS); s.alpha_composite(on,POS); s.alpha_composite(dg,POS)
s.alpha_composite(Image.open(M2+'/archive_stand.png'))
s.alpha_composite(Image.open(M1+'/monitor_screen_off.png'),(25,24)); s.alpha_composite(Image.open(M1+'/monitor_frame_v2.png'),(10,9))
s.alpha_composite(Image.open(M2+'/archive_ui_list.png'),(212,17)); s.alpha_composite(Image.open(M2+'/archive_frame.png'),(204,9))
for f,p_ in [('board_cork_strip_shadow.png',(367,16)),('board_cork_strip.png',(367,16)),('board_clip_rail_bg.png',(367,53)),
             ('board_cork_tall_shadow.png',(367,91)),('board_cork_tall.png',(367,91))]:
    s.alpha_composite(Image.open(B3+'/'+f),p_)
s.resize((CW*3,CH*3),Image.NEAREST).convert('RGB').save(D+'/预览_桌面_3x.png')
s.crop((196,150,360,200)).resize((164*6,50*6),Image.NEAREST).convert('RGB').save(D+'/预览_细节_6x.png')
print('ok')
