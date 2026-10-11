"""给两台显示器加体积：后壳+顶面、脚/支架、线（每根单独一张）、墙上阴影。批准过的外壳不动。"""
import sys, os, math
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from pixkit import P, RC
from PIL import Image, ImageDraw
ART=os.path.dirname(HERE); M1=ART+'/01_监控屏'; M2=ART+'/02_档案电脑'
C=[(186,182,192),(174,169,182),(162,155,171),(148,140,158),(128,118,140),(106,86,104),(80,62,82)]
CW,CH=480,270
MON=(10,9,186,186); ARC=(204,9,149,149)
def canvas(): return Image.new('RGBA',(CW,CH),(0,0,0,0))
def put(px,x,y,c,a=255):
    if 0<=x<CW and 0<=y<CH: px[x,y]=c+(a,)

def back_layer(box,pal,hump_inset,hump_h,top_h=4,vents=6):
    """Top face (thin strip seen from slightly above) + rear tube housing behind it."""
    x0,y0,w,h=box; im=canvas(); px=im.load()
    # rear housing (trapezoid, narrower, darker), sits behind top face
    hb=y0-top_h            # bottom of hump = top of top-face
    for k in range(hump_h):
        y=hb-1-k; inset=hump_inset+k*2
        for x in range(x0+inset, x0+w-inset):
            c=pal[3] if k<hump_h-1 else pal[2]
            put(px,x,y,c)
        put(px,x0+inset,y,pal[5]); put(px,x0+w-inset-1,y,pal[6])
    yt=hb-hump_h
    for x in range(x0+hump_inset+hump_h*2-2, x0+w-hump_inset-hump_h*2+2): put(px,x,yt,pal[5])
    # vents on the hump
    mid=x0+w//2
    for i in range(vents):
        vx=mid-(vents*6)//2+i*6
        for x in range(vx,vx+3): put(px,x,hb-2,pal[6]); put(px,x,hb-3,pal[5])
    # top face: lighter, back edge inset 2px each side (perspective)
    for k in range(top_h):
        y=y0-1-k; inset=1+ (k*2)//top_h*1 + (1 if k==top_h-1 else 0)
        for x in range(x0+inset, x0+w-inset):
            c=pal[0] if k<top_h-1 else pal[1]
            put(px,x,y,c)
        put(px,x0+inset,y,pal[5]); put(px,x0+w-inset-1,y,pal[6])
    for x in range(x0+2,x0+w-2): put(px,x,y0-top_h,pal[5])
    # faint seam on top face (casing split line)
    for x in range(x0+6,x0+w-6,1):
        if px[x,y0-2][3]: put(px,x,y0-2,pal[1])
    return im

def shadow_layer(box,dx=6,dy=5,extra_top=9,alpha=95):
    x0,y0,w,h=box; im=canvas(); px=im.load()
    for y in range(y0-extra_top+dy, y0+h+dy):
        for x in range(x0+dx, x0+w+dx): put(px,x,y,(20,14,26),alpha)
    # soften edge: lighter outer ring
    for y in range(y0-extra_top+dy, y0+h+dy):
        put(px,x0+w+dx-1,y,(20,14,26),alpha//2)
    for x in range(x0+dx,x0+w+dx): put(px,x,y0+h+dy-1,(20,14,26),alpha//2)
    return im

def bez(pts,n=300):
    out=[]
    for i in range(n+1):
        t=i/n; m=len(pts)-1
        x=sum(math.comb(m,k)*(1-t)**(m-k)*t**k*pts[k][0] for k in range(m+1))
        y=sum(math.comb(m,k)*(1-t)**(m-k)*t**k*pts[k][1] for k in range(m+1))
        out.append((x,y))
    return out
def cable(path_pts, width, base, dark, light):
    im=canvas(); d=ImageDraw.Draw(im)
    pts=bez(path_pts)
    d.line(pts,fill=dark+(255,),width=width,joint='curve')
    if width>=3:
        d.line(pts,fill=base+(255,),width=width-2,joint='curve')
    hp=[(x-0.6,y-0.6) for x,y in pts]
    hl=Image.new('RGBA',(CW,CH),(0,0,0,0)); ImageDraw.Draw(hl).line(hp,fill=light+(255,),width=1)
    # keep highlight only where cable exists
    a=im.split()[3]; hl.putalpha(Image.composite(hl.split()[3],Image.new('L',(CW,CH),0),a))
    im.alpha_composite(hl)
    return im

# ---------- 01 监控屏 ----------
mback=back_layer(MON,P,hump_inset=28,hump_h=5,top_h=4,vents=8)
mback.save(M1+'/monitor_back.png')
# rubber feet + contact shadow under the monitor
feet=canvas(); fp=feet.load(); x0,y0,w,h=MON; by=y0+h
for fx in (x0+14, x0+w-30):
    for x in range(fx,fx+16):
        put(fp,x,by,RC[1]); put(fp,x,by+1,RC[0]); put(fp,x,by+2,(30,26,40))
    put(fp,fx,by,RC[2]); put(fp,fx+1,by,RC[2])
feet.save(M1+'/monitor_feet.png')
shadow_layer(MON).save(M1+'/monitor_shadow.png')
# cables: video (thin, dark) + power (thicker, plum-grey) from behind right side, drooping into the gap
cable([(188,148),(214,144),(204,168),(232,166)],3,(40,34,48),(22,18,28),(108,98,122)).save(M1+'/cable_monitor_video.png')
cable([(14,150),(-3,152),(10,182),(3,206)],4,(40,34,48),(22,18,28),(108,98,122)).save(M1+'/cable_monitor_power.png')

# ---------- 02 档案电脑 ----------
aback=back_layer(ARC,C,hump_inset=20,hump_h=4,top_h=3,vents=5)
aback.save(M2+'/archive_back.png')
# tilt-swivel stand: neck + trapezoid base resting on the shelf below (y~165)
st=canvas(); sp=st.load(); x0,y0,w,h=ARC; cx=x0+w//2; yb=y0+h
for y in range(yb,yb+6):                      # neck
    for x in range(cx-12,cx+12): put(sp,x,y,C[3] if y>yb+1 else C[4])
    put(sp,cx-12,y,C[5]); put(sp,cx+11,y,C[6])
for x in range(cx-12,cx+12): put(sp,x,yb,C[5])
for x in range(cx-9,cx+9): put(sp,x,yb+2,C[2])      # swivel joint ring
for k,y in enumerate(range(yb+6,yb+11)):              # base: top face then front face
    half=30+k
    for x in range(cx-half,cx+half):
        c=C[0] if k<2 else (C[2] if k<4 else C[3])
        put(sp,x,y,c)
    put(sp,cx-half,y,C[5]); put(sp,cx+half-1,y,C[6])
for x in range(cx-30,cx+30): put(sp,x,yb+6,C[5])
for x in range(cx-34,cx+34): put(sp,x,yb+11,C[6]); put(sp,x,yb+12,(30,26,40))
st.save(M2+'/archive_stand.png')
shadow_layer(ARC).save(M2+'/archive_shadow.png')
# cables: power from behind left into the gap; keyboard/data from behind right, down beside the stand
cable([(345,138),(366,140),(370,162),(358,168)],3,(40,34,48),(22,18,28),(108,98,122)).save(M2+'/cable_archive_power.png')
cable([(300,154),(322,154),(320,168),(334,167)],3,(166,158,174),(96,88,106),(216,210,222)).save(M2+'/cable_archive_data.png')

# ---------- preview on placeholder wall/desk ----------
def wall():
    bg=Image.new('RGBA',(CW,CH),(58,50,66,255)); bp=bg.load()
    for y in range(CH):
        for x in range(CW):
            if (x*7+y*3)%23==0: bp[x,y]=(62,54,71,255)
    d=ImageDraw.Draw(bg)
    d.rectangle([203,165,352,194],fill=(96,74,84,255)); d.line([203,165,352,165],fill=(122,96,106,255))   # shelf (placeholder)
    d.rectangle([0,198,CW-1,CH-1],fill=(92,72,80,255)); d.line([0,198,CW-1,198],fill=(116,92,100,255))
    return bg
mf=Image.open(M1+'/monitor_frame_v2.png'); mo=Image.open(M1+'/monitor_screen_off.png')
af=Image.open(M2+'/archive_frame.png'); al=Image.open(M2+'/archive_ui_list.png')
def scene():
    s=wall()
    for f in [M1+'/monitor_shadow.png',M2+'/archive_shadow.png',M1+'/cable_monitor_power.png',M1+'/cable_monitor_video.png',
              M2+'/cable_archive_power.png',M2+'/cable_archive_data.png',M1+'/monitor_back.png',M2+'/archive_back.png',M2+'/archive_stand.png',M1+'/monitor_feet.png']:
        s.alpha_composite(Image.open(f))
    s.alpha_composite(mo,(25,24)); s.alpha_composite(mf,(10,9))
    s.alpha_composite(al,(212,17)); s.alpha_composite(af,(204,9))
    # desk front covers cable ends below the desk line
    ImageDraw.Draw(s).rectangle([0,206,CW-1,CH-1],fill=(92,72,80,255))
    return s
s=scene(); s.resize((CW*3,CH*3),Image.NEAREST).convert('RGB').save(M2+'/预览_桌面_立体_3x.png')
s.crop((150,0,370,215)).resize((220*5,215*5),Image.NEAREST).convert('RGB').save(M2+'/预览_桌面_立体_细节_5x.png')
print('ok')
