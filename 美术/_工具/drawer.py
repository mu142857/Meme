"""07 传送抽屉：桌上（盒子+可滑出的托盘+到件灯）与特写（俯视大托盘+前挡板）。无边缘：只用受光面。"""
import os, random, math
from PIL import Image, ImageDraw
ART=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D=ART+'/07_传送抽屉'
random.seed(71)
ST=[(214,210,202),(196,192,186),(178,174,170),(160,156,154),(140,136,136),(120,116,118),(100,96,100)]   # warm old steel light->dark
DARK=(92,86,94)       # inside of openings (dark, not black)
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
def fill(im,box,c):
    ImageDraw.Draw(im).rectangle(box,fill=c+(255,))
def grain(im,box,cols,rate=0.05,horizontal=False):
    q=im.load(); x0,y0,x1,y1=box
    for y in range(y0,y1+1):
        for x in range(x0,x1+1):
            if q[x,y][3]==0: continue
            if horizontal and random.random()<0.035:
                L=random.randint(3,9)
                c=random.choice(cols)
                for k in range(L):
                    if x+k<=x1 and q[x+k,y][3]: q[x+k,y]=c+(255,)
            elif not horizontal and random.random()<rate: q[x,y]=random.choice(cols)+(255,)
# ================= desk: housing =================
HX,HY,HW,HH=272,232,112,26
hs=new(HW,HH)
fill(hs,(1,0,HW-2,4),ST[0])               # top face (light)
fill(hs,(0,5,HW-1,HH-1),ST[2])            # front face
fill(hs,(0,5,HW-1,6),ST[1])               # front face top band (catches light: bevel)
fill(hs,(HW-6,5,HW-1,HH-1),ST[3])         # right end in shade
fill(hs,(0,HH-3,HW-1,HH-1),ST[3])         # lower band
OX0,OY0,OX1,OY1=6,8,HW-13,HH-4                     # opening for the tray plate
grain(hs,(1,1,HW-2,HH-2),[ST[1],ST[3]],rate=0.025)
q_=hs.load()
for y in range(OY0,OY1+1):
    for x in range(OX0,OX1+1): q_[x,y]=(0,0,0,0)
fill(hs,(OX0,OY0-1,OX1,OY0-1),ST[3])   # lip above the opening in shade
# label plate + lamp housing on the right
fill(hs,(HW-11,8,HW-3,13),ST[4]); fill(hs,(HW-10,9,HW-4,12),(150,120,80))   # lamp (off, amber glass)
fill(hs,(HW-10,9,HW-4,9),(170,140,100))
fill(hs,(HW-11,16,HW-3,19),ST[1])         # tiny plate
hs.save(D+'/drawer_housing.png')
lamp=new(HW,HH); fill(lamp,(HW-10,9,HW-4,12),(250,196,96)); fill(lamp,(HW-10,9,HW-4,9),(255,232,170)); lamp.save(D+'/drawer_lamp_on.png')
# ================= desk: tray (slides toward the viewer = downward on screen) =================
TW=OX1-OX0+1; PH=OY1-OY0+1; FLOOR=18; TH=FLOOR+PH
tr=new(TW,TH)
fill(tr,(0,0,TW-1,FLOOR-1),ST[1])          # floor (seen from above when pulled out)
grain(tr,(0,0,TW-1,FLOOR-1),[ST[0],ST[2]],horizontal=True)
fill(tr,(0,0,TW-1,2),ST[3])                # floor still in the housing's shadow
fill(tr,(0,0,1,FLOOR-1),ST[2]); fill(tr,(TW-2,0,TW-1,FLOOR-1),ST[3])
fill(tr,(0,FLOOR,TW-1,TH-1),ST[2])         # front plate
fill(tr,(0,FLOOR,TW-1,FLOOR+1),ST[0])      # top edge catches light
fill(tr,(0,TH-2,TW-1,TH-1),ST[3])
cx=TW//2; hy_=FLOOR+PH//2-1
fill(tr,(cx-16,hy_-1,cx+15,hy_),ST[0]); fill(tr,(cx-16,hy_+1,cx+15,hy_+1),ST[4])   # pull bar
fill(tr,(cx-17,hy_-1,cx-16,hy_+1),ST[3]); fill(tr,(cx+15,hy_-1,cx+16,hy_+1),ST[3])
tr.save(D+'/drawer_tray.png')
TRAY_CLOSED=(HX+OX0,HY+OY0-FLOOR)          # plate exactly fills the opening
SLIDE=16
TRAY_OPEN=(HX+OX0,HY+OY0-FLOOR+SLIDE)
def state(off):
    im=new(HW,HH+SLIDE+2); im.alpha_composite(hs,(0,0))
    tray_layer=new(HW,HH+SLIDE+2); tray_layer.alpha_composite(tr,(OX0,OY0-FLOOR+off))
    q=tray_layer.load()
    for y in range(0,OY0):                      # clip: nothing of the tray above the opening
        for x in range(HW): q[x,y]=(0,0,0,0)
    out=new(HW,HH+SLIDE+2); out.alpha_composite(tray_layer); out.alpha_composite(hs,(0,0))
    return out
state(0).save(D+'/drawer_closed.png'); state(SLIDE).save(D+'/drawer_open.png')
# ================= close-up tray (seen from above) =================
CW_,CH_=264,140; CX,CY=(480-CW_)//2,(270-CH_)//2+8
cu=new(CW_,CH_)
fill(cu,(0,0,CW_-1,CH_-1),ST[2])                      # outer body
fill(cu,(0,0,CW_-1,5),ST[1])                          # top rim of the back wall (light)
fill(cu,(10,8,CW_-11,22),ST[4])                       # back wall (inner, in shade)
fill(cu,(40,10,CW_-41,18),DARK)                       # delivery slot (dark opening)
fill(cu,(40,10,CW_-41,11),(76,70,80))
fill(cu,(40,19,CW_-41,20),ST[5])                      # slot lower lip shadow
fill(cu,(10,22,CW_-11,CH_-26),ST[1])                  # floor
grain(cu,(10,22,CW_-11,CH_-26),[ST[0],ST[2]],horizontal=True)
fill(cu,(10,22,CW_-11,26),ST[3])                      # floor near back wall: shadow
fill(cu,(4,8,9,CH_-26),ST[3]); fill(cu,(CW_-10,8,CW_-5,CH_-26),ST[4])   # side walls (left lit less, right shade)
fill(cu,(0,8,3,CH_-1),ST[2]); fill(cu,(CW_-4,8,CW_-1,CH_-1),ST[3])
# rivets along the top rim (lighting only: light dot + shade dot)
for x in range(14,CW_-14,24):
    q=cu.load(); q[x,2]=ST[0]+(255,); q[x+1,3]=ST[4]+(255,)
cu.save(D+'/drawer_closeup_tray.png')
# front lip (separate top layer so items look like they sit inside)
lip=new(CW_,CH_)
fill(lip,(0,CH_-26,CW_-1,CH_-1),ST[2])
fill(lip,(0,CH_-26,CW_-1,CH_-24),ST[0])               # top edge of the lip catches light
fill(lip,(0,CH_-6,CW_-1,CH_-1),ST[3])
grain(lip,(0,CH_-23,CW_-1,CH_-7),[ST[1],ST[3]],rate=0.03)
cx=CW_//2
fill(lip,(cx-34,CH_-17,cx+33,CH_-13),ST[0]); fill(lip,(cx-34,CH_-12,cx+33,CH_-11),ST[4])      # handle
fill(lip,(cx-36,CH_-17,cx-35,CH_-11),ST[3]); fill(lip,(cx+34,CH_-17,cx+35,CH_-11),ST[3])
lip.save(D+'/drawer_closeup_lip.png')
# ================= prop: blank application form (入馆申请单) =================
FW,FH=78,96
fm=new(FW,FH)
PAPER=(234,230,218); PAPER2=(222,218,204); INK=(120,110,140); RED=(196,120,124)
fill(fm,(0,0,FW-1,FH-1),PAPER)
fill(fm,(FW-4,0,FW-1,FH-1),PAPER2); fill(fm,(0,FH-3,FW-1,FH-1),PAPER2)   # light falloff, no outline
fill(fm,(5,5,FW-6,14),(196,200,214))                 # header band (title by Godot)
fill(fm,(5,19,30,50),(214,212,204))                  # photo box (photo by Godot)
for y in (23,31,39,47):                              # field rules to the right of the photo
    fill(fm,(35,y,FW-7,y),(206,202,190))
for y in (58,66,74):                                 # remark rules
    fill(fm,(5,y,FW-7,y),(206,202,190))
fill(fm,(5,86,44,86),(206,202,190))                  # 前往单元（左下，章的左边）
fill(fm,(FW-30,FH-20,FW-7,FH-8),(232,214,210))       # stamp area (faint pink)
q=fm.load()
for _ in range(80):
    x=random.randrange(FW); y=random.randrange(FH)
    if q[x,y][:3]==PAPER: q[x,y]=PAPER2+(255,)
fm.save(D+'/prop_application_form.png')
# ================= previews =================
def scene():
    return Image.open(ART+'/预览_整张桌面_3x.png').resize((480,270),Image.NEAREST).convert('RGBA')
s1=scene(); s1.alpha_composite(Image.open(D+'/drawer_closed.png'),(HX,HY))
s2=scene(); op=Image.open(D+'/drawer_open.png').copy()
op.alpha_composite(fm.resize((20,24),Image.NEAREST).crop((0,0,20,OY1-OY0)),(36,OY0+1))
op.alpha_composite(state(SLIDE).crop((0,OY0+SLIDE+FLOOR- FLOOR,HW,HH+SLIDE+2)),(0,OY0+SLIDE)) if False else None
s2.alpha_composite(op,(HX,HY)); s2.alpha_composite(lamp,(HX,HY))
row=Image.new('RGBA',(240,70),(20,16,26,255))
row.alpha_composite(s1.crop((262,214,382,270)),(0,4)); row.alpha_composite(s2.crop((262,214,382,270)),(120,4))
row.resize((240*6,70*6),Image.NEAREST).convert('RGB').save(D+'/预览_桌上_关与开_6x.png')
s1.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_桌面_3x.png')
s3=s2.copy(); s3.alpha_composite(Image.new('RGBA',(480,270),(16,12,22,190)))
s3.alpha_composite(cu,(CX,CY))
s3.alpha_composite(fm,(CX+40,CY+30))
s3.alpha_composite(lip,(CX,CY))
s3.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_特写_3x.png')
print('opening',(OX0,OY0,OX1,OY1),'housing',(HX,HY),(HW,HH),'tray',(TW,TH),'closed',TRAY_CLOSED,'open',TRAY_OPEN,'closeup',(CX,CY),(CW_,CH_))
