import sys, random
from PIL import Image, ImageDraw
OUT=sys.argv[1]
W=H=186; SX=SY=15; SW=SH=156   # screen hole
# palette: warm cream plastic, Oscar-like
L0=(242,238,220); L1=(232,224,206); L2=(220,208,192); L3=(204,188,176); L4=(184,160,156); L5=(158,122,128); L6=(126,94,106)
R0=(132,106,120); R1=(108,86,104); R2=(86,68,88)   # recess
def rr_mask(w,h,r,inset=0):
    m=Image.new('L',(w,h),0); d=ImageDraw.Draw(m)
    d.rounded_rectangle([inset,inset,w-1-inset,h-1-inset],radius=max(0,r-inset),fill=255); return m
img=Image.new('RGBA',(W,H),(0,0,0,0))
body=rr_mask(W,H,12)
# base fill
img.paste(L1,(0,0),body)
# low-poly facets clipped to body
fac=Image.new('RGBA',(W,H),(0,0,0,0)); fd=ImageDraw.Draw(fac)
polys=[([(0,0),(120,0),(40,60),(0,40)],L0),([(120,0),(186,0),(186,30),(90,22)],L2),
       ([(0,110),(30,80),(60,186),(0,186)],L2),([(150,120),(186,90),(186,186),(120,186)],L3),
       ([(60,186),(100,160),(140,186)],L2),([(186,30),(186,90),(150,60)],L2)]
for p,c in polys: fd.polygon(p,fill=c+(255,))
img.paste(fac,(0,0),Image.composite(fac.split()[3],Image.new('L',(W,H),0),body))
px=img.load(); bm=body.load()
# edge shading: 1px outline darker, top/left highlight
def inside(x,y): return 0<=x<W and 0<=y<H and bm[x,y]>0
for y in range(H):
    for x in range(W):
        if not inside(x,y): continue
        if not inside(x+1,y) or not inside(x,y+1): px[x,y]=L6+(255,)
        elif not inside(x-1,y) or not inside(x,y-1): px[x,y]=L5+(255,)
        elif not inside(x-2,y) or not inside(x,y-2): px[x,y]=L0+(255,)
        elif not inside(x+2,y) or not inside(x,y+2): px[x,y]=L4+(255,)
# bottom lip darker band (front face thickness)
for y in range(H-6,H-2):
    for x in range(3,W-3):
        if inside(x,y) and inside(x,y+2): px[x,y]=L3+(255,)
# recess ring around screen (4px), shadow top/left, light bottom/right
d=ImageDraw.Draw(img)
rx0,ry0,rx1,ry1=SX-4,SY-4,SX+SW+3,SY+SH+3
d.rounded_rectangle([rx0,ry0,rx1,ry1],radius=11,fill=R1+(255,))
ring=rr_mask(rx1-rx0+1,ry1-ry0+1,11); rm=ring.load()
for y in range(ry1-ry0+1):
    for x in range(rx1-rx0+1):
        if rm[x,y]==0: continue
        X,Y=x+rx0,y+ry0
        t=(x+y)/(rx1-rx0+ry1-ry0)
        if x<2 or y<2: px[X,Y]=R2+(255,)
        elif x>rx1-rx0-2 or y>ry1-ry0-2: px[X,Y]=L3+(255,)
        else: px[X,Y]=(R0 if t>0.55 else R1)+(255,)
# cut the screen hole (rounded, CRT-like)
hole=rr_mask(SW,SH,8); hm=hole.load()
for y in range(SH):
    for x in range(SW):
        if hm[x,y]: px[SX+x,SY+y]=(0,0,0,0)
# top vents
for i in range(8):
    x=W//2-28+i*8
    d.rectangle([x,4,x+4,6],fill=L4+(255,)); d.line([x,7,x+4,7],fill=L0+(255,))
# corner screws
for cx,cy in [(6,6),(W-8,6),(6,H-10),(W-8,H-10)]:
    d.rectangle([cx,cy,cx+1,cy+1],fill=L4+(255,)); px[cx,cy]=L5+(255,)
# bottom-right: power LED (off) + tiny button
d.rectangle([W-22,H-11,W-20,H-9],fill=(118,96,96,255)); px[W-22,H-11]=(150,128,126,255)
d.rectangle([W-16,H-11,W-11,H-9],fill=L3+(255,)); d.line([W-16,H-12,W-11,H-12],fill=L0+(255,)); d.line([W-16,H-8,W-11,H-8],fill=L5+(255,))
# bottom-left: blank label plate
d.rectangle([12,H-12,40,H-8],fill=L2+(255,)); d.rectangle([12,H-12,40,H-8],outline=L4+(255,))
# two small knobs bottom center
for kx in [W//2-10,W//2+6]:
    d.rectangle([kx,H-12,kx+4,H-8],fill=L4+(255,)); d.line([kx,H-12,kx+4,H-12],fill=L1+(255,)); px[kx+2,H-11]=L6+(255,)
img.save(OUT+'/monitor_frame.png')
# LED on sprite
led=Image.new('RGBA',(3,3),(126,214,152,255)); led.putpixel((0,0),(196,245,206,255)); led.save(OUT+'/monitor_led_on.png')
# screen OFF glass
g=Image.new('RGBA',(SW,SH),(0,0,0,0)); gp=g.load()
G=[(46,44,60),(52,50,68),(58,57,76),(66,66,86)]
for y in range(SH):
    for x in range(SW):
        if not hm[x,y]: continue
        dx=abs(x-SW/2)/(SW/2); dy=abs(y-SH/2)/(SH/2); r=max(dx,dy)**3*0.6+ (dx*dx+dy*dy)*0.25
        c=G[3] if r<0.18 else G[2] if r<0.35 else G[1] if r<0.6 else G[0]
        gp[x,y]=c+(255,)
gd=ImageDraw.Draw(g)
# diagonal reflection streaks (top-left), clean pixel lines
for y in range(SH):
    for x in range(SW):
        if not hm[x,y] or x>70 or y>70: continue
        s=x+y
        if 22<=s<=25 and x>5 and y>5: gp[x,y]=(92,92,116,255)
        elif 30<=s<=31 and x>5 and y>5: gp[x,y]=(80,80,104,255)
        elif 26<=s<=29 and x>5 and y>5 and (x>8 and y>8): gp[x,y]=(70,70,92,255)
for y in range(SH):
    for x in range(SW):
        if not hm[x,y]: gp[x,y]=(0,0,0,0)
g.save(OUT+'/monitor_screen_off.png')
# previews (4x) on dark room bg
def prev(on, name):
    bg=Image.new('RGBA',(W+20,H+20),(40,34,48,255))
    if on:
        s=Image.new('RGBA',(SW,SH),(150,190,170,255)); s.putalpha(hole); bg.alpha_composite(s,(10+SX,10+SY))
    else: bg.alpha_composite(g,(10+SX,10+SY))
    bg.alpha_composite(img,(10,10))
    if on: bg.alpha_composite(led,(10+W-22,10+H-11))
    bg.resize((bg.width*4,bg.height*4),Image.NEAREST).convert('RGB').save(OUT+'/'+name)
prev(False,'预览_关机_4x.png'); prev(True,'预览_开机_4x.png')
print('ok')
