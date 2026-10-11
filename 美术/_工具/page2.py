"""第二页（仪器页）：墙上大软木板 / 夹子条 / 搁板（扫描仪、拍立得、硬币罐），前排传送抽屉（盒顶放测温枪、放大镜）+ 电话。
正面堆叠，无边缘。坐标写进 _第二页坐标.json。"""
import os, sys, math, random, json
from PIL import Image, ImageDraw
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from oscar_shade import facet
HERE=os.path.dirname(os.path.abspath(__file__)); ART=os.path.dirname(HERE)
CW,CH=480,270
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
POS={}
# ---------------- boards (wood frame + cork), edge = lighting bevel only ----------------
WD=[(145,110,117),(133,99,106),(124,91,98),(115,84,91),(102,74,83),(88,64,74),(78,58,68)]
CK=[(196,160,120),(184,148,108),(172,136,98),(160,124,88),(146,110,78),(128,94,66),(112,82,60)]
def board(w,h,fw,seed):
    random.seed(seed); im=new(w,h); q=im.load()
    for y in range(h):
        for x in range(w):
            if x<fw or x>=w-fw or y<fw or y>=h-fw:
                if y<fw and y<=x<=w-1-y: c=WD[1]                    # top rail: lit
                elif y>=h-fw and h-1-y<=x<=w-1-(h-1-y): c=WD[4]     # bottom rail: shade
                elif x<fw: c=WD[2]
                else: c=WD[4]
            else:
                r=random.random(); c=CK[2]
                if r<0.18: c=CK[3]
                elif r<0.30: c=CK[1]
                elif r<0.36: c=CK[4]
                elif r<0.39: c=CK[0]
            q[x,y]=c+(255,)
    for _ in range(int(w*h*0.02)):                                  # wood grain on rails
        x=random.randrange(w); y=random.randrange(h)
        if not (x<fw or x>=w-fw or y<fw or y>=h-fw): continue
        L_=random.randint(3,10); c=random.choice([WD[3],WD[5],WD[0]])
        for k in range(L_):
            xx,yy=(x+k,y) if (y<fw or y>=h-fw) else (x,y+k)
            if 0<=xx<w and 0<=yy<h and (xx<fw or xx>=w-fw or yy<fw or yy>=h-fw): q[xx,yy]=c+(255,)
    for _ in range(int((w-2*fw)*(h-2*fw)*0.03)):                    # cork granules
        x=random.randrange(fw+1,w-fw-1); y=random.randrange(fw+1,h-fw-1); c=random.choice([CK[4],CK[5],CK[1]])
        q[x,y]=c+(255,)
        if random.random()<0.5: q[x+1,y]=c+(255,)
    for _ in range(int((w-2*fw)*(h-2*fw)*0.004)):                   # old pin holes
        x=random.randrange(fw+2,w-fw-2); y=random.randrange(fw+2,h-fw-2); q[x,y]=CK[6]+(255,); q[x+1,y+1]=CK[0]+(255,)
    for x in range(fw,w-fw): q[x,fw]=CK[5]+(255,); q[x,fw+1]=CK[4]+(255,)   # cork in the frame's shadow (top)
    for y in range(fw,h-fw): q[fw,y]=CK[4]+(255,)                         # (left)
    for x in range(1,w-1): q[x,1]=WD[0]+(255,)                             # top bevel catches light
    for (x,y) in [(2,2),(w-4,2),(2,h-4),(w-4,h-4)]:
        q[x,y]=(200,196,190,255); q[x+1,y]=(150,144,140,255); q[x,y+1]=(150,144,140,255); q[x+1,y+1]=(124,118,118,255)
    return im
def shadow(w,h,d=3,a=48):
    im=new(w+d,h+d); q=im.load()
    for y in range(d,h+d):
        for x in range(d,w+d): q[x,y]=(46,34,56,a)
    return im
B3=ART+'/03_便利贴板'
CORK=(12,12,212,104); cork=board(CORK[2],CORK[3],7,31); cork.save(B3+'/board_cork_big.png'); shadow(CORK[2],CORK[3]).save(B3+'/board_cork_big_shadow.png')
# clip rail: plank + screws; slips hang below (transparent)
RAIL=(238,14,230,30)
random.seed(33); rail=new(RAIL[2],RAIL[3]); rq=rail.load(); rd=ImageDraw.Draw(rail)
rd.rectangle([0,4,RAIL[2]-1,15],fill=WD[2]+(255,)); rd.rectangle([0,4,RAIL[2]-1,5],fill=WD[0]+(255,)); rd.rectangle([0,13,RAIL[2]-1,15],fill=WD[4]+(255,))
for _ in range(90):
    x=random.randrange(2,RAIL[2]-2); y=random.randrange(6,13); L_=random.randint(3,12)
    for k in range(L_):
        if x+k<RAIL[2]-1: rq[x+k,y]=random.choice([WD[3],WD[1]])+(255,)
for (x,y) in [(4,9),(RAIL[2]-6,9)]: rq[x,y]=(200,196,190,255); rq[x+1,y]=(150,144,140,255); rq[x,y+1]=(150,144,140,255); rq[x+1,y+1]=(124,118,118,255)
rail.save(B3+'/board_clip_rail.png'); shadow(RAIL[2],16,2).save(B3+'/board_clip_rail_shadow.png')
# wall shelf
SHELF=(250,136,220,14)
random.seed(35); sh=new(SHELF[2],SHELF[3]); sd=ImageDraw.Draw(sh); sq=sh.load()
sd.rectangle([0,0,SHELF[2]-1,3],fill=WD[0]+(255,)); sd.rectangle([0,4,SHELF[2]-1,8],fill=WD[2]+(255,)); sd.rectangle([0,9,SHELF[2]-1,9],fill=WD[4]+(255,))
for bx in (16,SHELF[2]-24):
    sd.polygon([(bx,10),(bx+8,10),(bx+8,13),(bx+4,13)],fill=WD[3]+(255,)); sd.rectangle([bx,10,bx+1,13],fill=WD[2]+(255,))
for _ in range(80):
    x=random.randrange(1,SHELF[2]-2); y=random.randrange(4,9); sq[x,y]=random.choice([WD[1],WD[3]])+(255,)
sh.save(B3+'/wall_shelf.png'); shadow(SHELF[2],10,2).save(B3+'/wall_shelf_shadow.png')
POS.update(board_cork_big=CORK, board_clip_rail=RAIL, wall_shelf=SHELF)
# pegboard under the cork board: warm hardboard with a hole grid; tools hang on it (frontal = correct perspective)
PEG=(12,122,212,58)
PB=[(176,152,122),(164,140,112),(152,128,102),(138,114,90),(122,100,80),(104,84,68)]
random.seed(39); pg=new(PEG[2],PEG[3]); pq=pg.load()
for y in range(PEG[3]):
    for x in range(PEG[2]):
        c=PB[1]
        if y<2: c=PB[0]
        elif y>=PEG[3]-3: c=PB[3]
        elif x>=PEG[2]-3: c=PB[2]
        if random.random()<0.03: c=PB[2] if random.random()<0.6 else PB[0]
        pq[x,y]=c+(255,)
for y in range(6,PEG[3]-4,8):
    for x in range(6,PEG[2]-4,8):
        pq[x,y]=PB[5]+(255,); pq[x+1,y]=PB[5]+(255,); pq[x,y+1]=PB[4]+(255,); pq[x+1,y+1]=PB[0]+(255,)
pg.save(B3+'/pegboard.png'); shadow(PEG[2],PEG[3]).save(B3+'/pegboard_shadow.png')
POS['pegboard']=PEG

# ---------------- drawer (front-left, big; body runs off the bottom) ----------------
ST=[(214,210,202),(196,192,186),(178,174,170),(160,156,154),(140,136,136),(120,116,118),(100,96,100)]
DX,DY,DW,DH=16,186,196,84
random.seed(71); hs=new(DW,DH); hq=hs.load()
def r2(x0,y0,x1,y1,c,im=hs): ImageDraw.Draw(im).rectangle([x0,y0,x1,y1],fill=c+(255,))
r2(1,0,DW-2,8,ST[0]); r2(0,9,DW-1,DH-1,ST[2]); r2(0,9,DW-1,10,ST[1]); r2(DW-8,9,DW-1,DH-1,ST[3]); r2(0,DH-18,DW-1,DH-1,ST[3])
for y in range(1,DH-1):
    for x in range(1,DW-1):
        if random.random()<0.025: hq[x,y]=(ST[1] if random.random()<0.5 else ST[3])+(255,)
OX0,OY0,OX1,OY1=34,18,DW-18,44
r2(OX0,OY0-1,OX1,OY0-1,ST[4])
for y in range(OY0,OY1+1):
    for x in range(OX0,OX1+1): hq[x,y]=(0,0,0,0)
r2(9,17,25,26,ST[4]); r2(10,18,24,25,(150,120,80)); r2(10,18,24,18,(170,140,100))       # lamp (off)
r2(9,31,25,37,ST[1])                                                                   # label plate
for y in range(54,74,5): r2(38,y,DW-22,y,ST[4]); r2(38,y+1,DW-22,y+1,ST[1])            # grille grooves
for (x,y) in [(5,4),(DW-9,4)]: hq[x,y]=ST[0]+(255,); hq[x+1,y+1]=ST[4]+(255,)
D7=ART+'/07_传送抽屉'
hs.save(D7+'/drawer_housing.png')
lamp=new(DW,DH); r2(10,18,24,25,(250,196,96),lamp); r2(10,18,24,18,(255,232,170),lamp); lamp.save(D7+'/drawer_lamp_on.png')
TW=OX1-OX0+1; PH=OY1-OY0+1; FLOOR=28; TH=FLOOR+PH; SLIDE=28
tr=new(TW,TH); tq=tr.load()
r2(0,0,TW-1,FLOOR-1,ST[1],tr)
for _ in range(80):
    x=random.randrange(TW); y=random.randrange(3,FLOOR); L_=random.randint(3,12); c=random.choice([ST[0],ST[2]])
    for k in range(L_):
        if x+k<TW: tq[x+k,y]=c+(255,)
r2(0,0,TW-1,3,ST[3],tr); r2(0,0,1,FLOOR-1,ST[2],tr); r2(TW-2,0,TW-1,FLOOR-1,ST[3],tr)
r2(0,FLOOR,TW-1,TH-1,ST[2],tr); r2(0,FLOOR,TW-1,FLOOR+1,ST[0],tr); r2(0,TH-3,TW-1,TH-1,ST[3],tr)
cxh=TW//2; hy_=FLOOR+PH//2-1
r2(cxh-28,hy_-1,cxh+27,hy_,ST[0],tr); r2(cxh-28,hy_+1,cxh+27,hy_+2,ST[4],tr); r2(cxh-30,hy_-1,cxh-29,hy_+2,ST[3],tr); r2(cxh+28,hy_-1,cxh+29,hy_+2,ST[3],tr)
tr.save(D7+'/drawer_tray.png')
def dstate(off):
    lay=new(DW,DH); lay.alpha_composite(tr,(OX0,OY0-FLOOR+off)); lq=lay.load()
    for y in range(0,OY0):
        for x in range(DW): lq[x,y]=(0,0,0,0)
    out=new(DW,DH)
    if off: out.alpha_composite(hs); out.alpha_composite(lay)
    else: out.alpha_composite(lay); out.alpha_composite(hs)
    return out
hs=facet(hs,cell=12,min_area=60,seed=71); hs.save(D7+'/drawer_housing.png')
tr=facet(tr,cell=12,min_area=60,seed=72); tr.save(D7+'/drawer_tray.png')
dstate(0).save(D7+'/drawer_closed.png'); dstate(SLIDE).save(D7+'/drawer_open.png')
POS['drawer']=dict(pos=(DX,DY),size=(DW,DH),opening=(OX0,OY0,OX1,OY1),tray=(TW,TH),floor=FLOOR,slide=SLIDE,lamp=(10,18,24,25))
# ---------------- phone (front-right, big; same shape definition) ----------------
src=open(HERE+'/phone_v2.py').read(); src=src[:src.index('# ---------------- desk version')]
g={'__file__':HERE+'/phone_v2.py'}; exec(src,g)
ph=g['render'](0.8); PX,PY=300,172
ph=ph.crop((0,0,min(ph.width,CW-PX),min(ph.height,CH-PY))); ph=facet(ph,cell=11,min_area=50,seed=61,grad=0.6); ph.save(ART+'/06_电话/phone_desk.png')
POS['phone']=dict(pos=(PX,PY),size=ph.size)
# ---------------- tools ----------------
D8=ART+'/08_小仪器'
mag=Image.open(D8+'/tool_magnifier.png').transpose(Image.ROTATE_90)        # handle up, lens down (lossless 90° turn)
mag.save(D8+'/tool_magnifier_hanging.png')
fix={}
for n,x in [('tool_emotion_scanner',256),('tool_polaroid_camera',344),('tool_coin_jar',412)]:
    w,h=Image.open(D8+f'/{n}.png').size; fix[n]=(x,SHELF[1]-h+1)
th=Image.open(D8+'/tool_thermometer.png'); tw,thh=th.size
fix['tool_thermometer']=(PEG[0]+30,PEG[1]+12)
fix['tool_magnifier_hanging']=(PEG[0]+140,PEG[1]+3)
sx_,sy_=fix['tool_emotion_scanner']; fix['tool_emotion_scanner_cable']=(sx_+75,sy_+36)
POS['tools']=fix
# hooks (metal J-hooks): shank + bend behind the tool, tip in front of its lower edge
hk=new(CW,CH); hq_=hk.load(); hf=new(CW,CH); hfq=hf.load()
MET=[(226,226,232),(188,188,198),(146,146,160)]
def jhook(x,ybot):
    """x: hook column, ybot: the y where the tool's lower edge rests"""
    for y in range(ybot-8,ybot+2):            # shank coming out of a hole (behind)
        hq_[x,y]=MET[1]+(255,); hq_[x+1,y]=MET[2]+(255,)
    for k in range(5):                         # bend under the tool (visible below it)
        hq_[x+k,ybot+2]=MET[2]+(255,); hq_[x+k,ybot+1]=MET[1]+(255,)
    for y in range(ybot-1,ybot+2):             # tip curling up in front of the tool
        hfq[x+4,y]=MET[0]+(255,); hfq[x+5,y]=MET[1]+(255,)
ta=th.split()[3].load()
def bottom_at(cx):
    ys=[y for y in range(min(thh,24)) if ta[cx,y]>0]; return max(ys) if ys else 20
tx,ty=fix['tool_thermometer']
for cx_ in (10,20): jhook(tx+cx_,ty+bottom_at(cx_))
mx,my=fix['tool_magnifier_hanging']
for y in range(my-2,my+4): hq_[mx+12,y]=MET[1]+(255,); hq_[mx+13,y]=MET[2]+(255,)    # peg through the handle hole
hfq[mx+12,my+2]=MET[0]+(255,); hfq[mx+13,my+2]=MET[1]+(255,); hfq[mx+12,my+3]=MET[1]+(255,)
hk.save(B3+'/pegboard_hooks.png'); hf.save(B3+'/pegboard_hooks_front.png')
# small drop shadows of the hung tools on the pegboard
ts=new(CW,CH); tsq=ts.load()
for n,xy in (('tool_thermometer',fix['tool_thermometer']),('tool_magnifier_hanging',fix['tool_magnifier_hanging'])):
    im=Image.open(D8+f'/{n}.png'); a=im.split()[3].load(); w,h=im.size
    for y in range(h):
        for x in range(w):
            if a[x,y]>0 and 0<=xy[0]+x+2<CW and 0<=xy[1]+y+2<CH: tsq[xy[0]+x+2,xy[1]+y+2]=(46,34,56,48)
ts.save(B3+'/pegboard_tool_shadows.png')
with open(D8+'/_positions_page2.txt','w') as f:
    for n,(x,y) in fix.items(): f.write(f'{n} {(x,y)}\n')
# ---------------- occlusion / contact shadows for page 2 ----------------
occ=new(CW,CH); oq=occ.load()
def band(x0,x1,y,rows=3,a=48):
    for i in range(rows):
        yy=y-1-i
        for x in range(max(0,x0),min(CW,x1)):
            if 0<=yy<CH: oq[x,yy]=(46,34,56,max(10,a-i*14))
band(DX,DX+DW,DY); band(PX+8,PX+ph.width-8,PY+6)
for n in ('tool_emotion_scanner','tool_polaroid_camera','tool_coin_jar'):
    x,y=fix[n]; im=Image.open(ART+f'/08_小仪器/{n}.png'); w,h=im.size
    for xx in range(x+2,x+w-2):
        yy=y+h-1
        if 0<=yy<CH and oq[xx,yy][3]==0: oq[xx,yy]=(46,34,56,40)
occ.save(ART+'/09_桌面/page2_occlusion.png')

# =====================================================================================
# connections: junction box, cable bundle from page 1, phone line, power cords, drawer hose, red strings
# =====================================================================================
def bez(pts,n=260):
    m=len(pts)-1
    return [(sum(math.comb(m,k)*(1-i/n)**(m-k)*(i/n)**k*pts[k][0] for k in range(m+1)),sum(math.comb(m,k)*(1-i/n)**(m-k)*(i/n)**k*pts[k][1] for k in range(m+1))) for i in range(n+1)]
CAB={'plum':((92,80,98),(72,62,82),(132,120,140)),'grey':((154,150,162),(120,116,132),(198,194,206)),'beige':((210,200,174),(176,166,142),(236,228,206))}
def cable(layer,pts,width,kind):
    base,dark,light=CAB[kind]; dd=ImageDraw.Draw(layer); P_=bez(pts)
    tmp=new(CW,CH); td=ImageDraw.Draw(tmp)
    td.line(P_,fill=dark+(255,),width=width,joint='curve')
    if width>=3: td.line([(x,y-0.5) for x,y in P_],fill=base+(255,),width=width-1,joint='curve')
    td.line([(x-0.6,y-0.8) for x,y in P_],fill=light+(255,),width=1)
    a=Image.new('L',(CW,CH),0); ImageDraw.Draw(a).line(P_,fill=255,width=width,joint='curve')
    tmp.putalpha(Image.composite(tmp.split()[3],Image.new('L',(CW,CH),0),a))
    layer.alpha_composite(tmp)
# junction box on the wall (between pegboard and shelf)
BOX=(230,158,32,27)
bx=new(BOX[2],BOX[3]); bd=ImageDraw.Draw(bx)
bd.rectangle([0,0,BOX[2]-1,BOX[3]-1],fill=ST[2]+(255,)); bd.rectangle([0,0,BOX[2]-1,2],fill=ST[0]+(255,)); bd.rectangle([BOX[2]-3,0,BOX[2]-1,BOX[3]-1],fill=ST[3]+(255,)); bd.rectangle([0,BOX[3]-3,BOX[2]-1,BOX[3]-1],fill=ST[3]+(255,))
SOCK=[(4,9),(14,9)]
for (sx,sy) in SOCK:                                   # two power sockets: recessed face + two slots
    bd.rectangle([sx,sy,sx+8,sy+12],fill=ST[4]+(255,)); bd.rectangle([sx+1,sy+1,sx+7,sy+11],fill=(226,222,212,255)); bd.rectangle([sx+1,sy+1,sx+7,sy+1],fill=(240,238,230,255))
    bd.rectangle([sx+2,sy+4,sx+2,sy+7],fill=(110,104,112,255)); bd.rectangle([sx+6,sy+4,sx+6,sy+7],fill=(110,104,112,255))
PJ=(25,12)
bd.rectangle([PJ[0],PJ[1],PJ[0]+4,PJ[1]+5],fill=(206,198,176,255)); bd.rectangle([PJ[0]+1,PJ[1]+2,PJ[0]+3,PJ[1]+4],fill=(120,112,104,255))   # phone jack
for (x,y) in [(2,2),(BOX[2]-4,2),(2,BOX[3]-5),(BOX[2]-4,BOX[3]-5)]: bx.putpixel((x,y),ST[0]+(255,)); bx.putpixel((x+1,y+1),ST[4]+(255,))
bd.rectangle([8,3,23,6],fill=(224,214,180,255)); bd.rectangle([10,4,21,4],fill=(196,92,104,255))     # warning label
bx=facet(bx,cell=8,min_area=30,seed=81); bx.save(B3+'/wall_junction_box.png')
POS['junction_box']=BOX
back=new(CW,CH); front=new(CW,CH)
# cable bundle coming down from page 1 (top edge) into the box, held by wall clips
for i,(kind,xo) in enumerate([('plum',0),('grey',3),('beige',6)]):
    x=228+xo
    cable(back,[(x,-6),(x+1,60),(x-1,120),(x+2+i,BOX[1]+2)],3,kind)
CLIPS=[46,96,140]
fq=front.load()
for cy_ in CLIPS:
    for xx in range(226,239):
        for yy in range(cy_,cy_+3): fq[xx,yy]=((214,210,200) if yy==cy_ else (190,186,176))+(255,)
    fq[227,cy_+1]=(150,146,140,255); fq[237,cy_+1]=(150,146,140,255)
# phone line: from the jack down and behind the phone
jx,jy=BOX[0]+PJ[0]+2,BOX[1]+PJ[1]+5
cable(back,[(jx,jy),(jx+6,jy+30),(290,214),(314,198)],2,'beige')
# scanner power: from the scanner's left side, over the shelf end, into the left socket
scx,scy=fix['tool_emotion_scanner']
s1=(BOX[0]+SOCK[0][0]+4,BOX[1]+SOCK[0][1]+12)
cable(front,[(scx+2,scy+48),(scx-10,scy+58),(s1[0]-2,s1[1]-26),(s1[0],s1[1]+2)],3,'plum')
# drawer power: from the drawer's top-right into the right socket (from below)
s2=(BOX[0]+SOCK[1][0]+4,BOX[1]+SOCK[1][1]+12)
cable(front,[(DX+DW-12,DY+4),(DX+DW+10,DY+14),(s2[0]+4,s2[1]+18),(s2[0],s2[1]+2)],3,'grey')
for (px_,py_) in (s1,s2):                                 # plug heads in the sockets
    for yy in range(py_-6,py_+2):
        for xx in range(px_-3,px_+4): fq[xx,yy]=((176,172,182) if yy>py_-5 else (204,200,210))+(255,)
    fq[px_+3,py_-3]=(140,136,150,255)
fq[jx-1,jy-1]=(236,228,206,255); fq[jx,jy-1]=(236,228,206,255)
# drawer hose to the corridor (off the left edge), ribbed metal, behind the drawer
hose=bez([(DX+20,DY+30),(DX-2,DY+32),(-6,DY+40)],120)
hd=ImageDraw.Draw(back); hd.line(hose,fill=(150,146,154,255),width=9,joint='curve'); hd.line([(x,y-2) for x,y in hose],fill=(186,182,190,255),width=3)
hq=back.load()
for i,(x,y) in enumerate(hose):
    if i%7==0:
        for k in range(-4,5):
            X,Y=round(x),round(y+k)
            if 0<=X<CW and 0<=Y<CH and hq[X,Y][3]: hq[X,Y]=(124,120,132,255)
back.save(ART+'/09_桌面/page2_cables_back.png'); front.save(ART+'/09_桌面/page2_cables_front.png')
# red string web on the cork board (detective style)
PINS=[(43,25),(85,23),(129,29),(177,25),(45,69),(93,73),(141,67),(185,71)]
LINKS=[(1,4),(4,5),(5,6),(6,1),(3,6),(2,7),(0,1)]
st_=new(CW,CH); sd_=ImageDraw.Draw(st_)
for a_,b_ in LINKS:
    (x0,y0),(x1,y1)=PINS[a_],PINS[b_]
    mid=((x0+x1)/2,(y0+y1)/2+2)
    sd_.line(bez([(x0,y0),mid,(x1,y1)],60),fill=(196,70,84,255),width=1)
st_.save(B3+'/cork_red_strings.png')
POS['red_string_pins']=PINS

json.dump(POS,open(ART+'/_第二页坐标.json','w'),ensure_ascii=False,indent=1)
print(json.dumps(POS,ensure_ascii=False)[:700])
