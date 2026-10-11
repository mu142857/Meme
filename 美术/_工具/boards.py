"""03 便利贴板：右侧三块板（软木板、软木条、夹子条）+ 便利贴/图钉/拍立得/夹子/纸条。"""
import sys, os, random
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from PIL import Image, ImageDraw
ART=os.path.dirname(HERE); D=ART+'/03_便利贴板'
random.seed(31)
# wood frame (Oscar book_table family, plum-brown), light -> dark
WD=[(145,110,117),(133,99,106),(124,91,98),(115,84,91),(102,74,83),(84,58,69),(73,50,62),(58,40,52)]
# cork, warm tan, light -> dark
CK=[(196,160,120),(184,148,108),(172,136,98),(160,124,88),(146,110,78),(128,94,66),(104,76,56)]
def put(px,x,y,c,a=255): px[x,y]=c+(a,)

def wood_frame(im,fw):
    W,H=im.size; px=im.load()
    for y in range(H):
        for x in range(W):
            if x<fw or x>=W-fw or y<fw or y>=H-fw:
                # bevel: top/left lighter, bottom/right darker; wood grain streaks
                side = 'T' if y<fw and x>=y and x<W-y else 'B' if y>=H-fw and x>=W-1-y and x<=y-(H-W) + (W-1) else None
                if y<fw and x>=y and x<=W-1-y: c=WD[1]
                elif y>=H-fw and x>=H-1-y and x<=W-1-(H-1-y): c=WD[4]
                elif x<fw: c=WD[2]
                else: c=WD[4]
                put(px,x,y,c)
    # grain: horizontal streaks on top/bottom, vertical on sides
    for _ in range(int(W*H*0.02)):
        x=random.randrange(W); y=random.randrange(H)
        if not (x<fw or x>=W-fw or y<fw or y>=H-fw): continue
        L=random.randint(3,8); c=random.choice([WD[3],WD[5],WD[0]])
        for k in range(L):
            xx,yy=(x+k,y) if (y<fw or y>=H-fw) else (x,y+k)
            if 0<=xx<W and 0<=yy<H and (xx<fw or xx>=W-fw or yy<fw or yy>=H-fw) and px[xx,yy][3]: put(px,xx,yy,c)
    # outer outline + inner lip
    for x in range(W): put(px,x,0,WD[5]); put(px,x,H-1,WD[7])
    for y in range(H): put(px,0,y,WD[5]); put(px,W-1,y,WD[7])
    for x in range(1,W-1): put(px,x,1,WD[0])
    for y in range(1,H-1): put(px,1,y,WD[0])
    for x in range(fw-1,W-fw+1): put(px,x,fw-1,WD[6]); put(px,x,H-fw,WD[0])
    for y in range(fw-1,H-fw+1): put(px,fw-1,y,WD[6]); put(px,W-fw,y,WD[0])

def cork(im,fw):
    W,H=im.size; px=im.load()
    for y in range(fw,H-fw):
        for x in range(fw,W-fw):
            r=random.random()
            c=CK[2]
            if r<0.18: c=CK[3]
            elif r<0.30: c=CK[1]
            elif r<0.36: c=CK[4]
            elif r<0.39: c=CK[0]
            put(px,x,y,c)
    # clumps (cork granules)
    for _ in range(int((W-2*fw)*(H-2*fw)*0.03)):
        x=random.randrange(fw+1,W-fw-1); y=random.randrange(fw+1,H-fw-1)
        c=random.choice([CK[4],CK[5],CK[1]])
        put(px,x,y,c); put(px,x+1,y,c) if random.random()<0.5 else put(px,x,y+1,c)
    # old pin holes
    for _ in range(int((W-2*fw)*(H-2*fw)*0.004)):
        x=random.randrange(fw+2,W-fw-2); y=random.randrange(fw+2,H-fw-2)
        put(px,x,y,CK[6]); put(px,x+1,y+1,CK[0])
    # inner shadow under top frame lip
    for x in range(fw,W-fw): put(px,x,fw,CK[5]); 
    for y in range(fw,H-fw): put(px,fw,y,CK[4])

def screw(px,x,y):
    put(px,x,y,(200,196,190)); put(px,x+1,y,(150,144,140)); put(px,x,y+1,(150,144,140)); put(px,x+1,y+1,(110,104,104))

# ---------- tall cork board 97x112 at (367,91) ----------
TB=Image.new('RGBA',(97,112)); wood_frame(TB,5); cork(TB,5)
p=TB.load()
for (x,y) in [(2,2),(93,2),(2,108),(93,108)]: screw(p,x,y)
TB.save(D+'/board_cork_tall.png')
# ---------- small cork strip 97x30 at (367,16) ----------
SB=Image.new('RGBA',(97,30)); wood_frame(SB,4); cork(SB,4)
p=SB.load()
for (x,y) in [(1,13),(94,13)]: screw(p,x,y)
SB.save(D+'/board_cork_strip.png')
# ---------- clip rail 97x30 at (367,53): wooden plank + 3 bulldog clips ----------
CR=Image.new('RGBA',(97,30),(0,0,0,0)); p=CR.load()
for y in range(4,14):
    for x in range(0,97):
        c=WD[2] if y>5 else WD[1]
        if y>=12: c=WD[4]
        put(p,x,y,c)
for _ in range(60):
    x=random.randrange(2,95); y=random.randrange(5,12); L=random.randint(3,9)
    for k in range(L):
        if x+k<96: put(p,x+k,y,random.choice([WD[3],WD[0]]))
for x in range(97): put(p,x,4,WD[5]); put(p,x,13,WD[6]); put(p,x,14,(30,24,34),120)
for y in range(4,14): put(p,0,y,WD[5]); put(p,96,y,WD[6])
for (x,y) in [(3,8),(92,8)]: screw(p,x,y)
CR.save(D+'/board_clip_rail_bg.png')

# ---------- small props ----------
def bulldog():
    im=Image.new('RGBA',(9,9),(0,0,0,0)); q=im.load()
    MET=[(214,214,220),(186,186,196),(150,150,164),(108,108,124),(76,76,92)]
    for y in range(2,7):
        for x in range(0,9): put(q,x,y,MET[1] if y<4 else MET[2])
    for x in range(9): put(q,x,2,MET[0]); put(q,x,6,MET[3])
    put(q,0,2,MET[3]); put(q,8,2,MET[4])
    for (x,y) in [(2,0),(2,1),(6,0),(6,1),(3,0),(5,0)]: put(q,x,y,MET[3])   # wire handles
    put(q,4,0,MET[0])
    for x in range(1,8): put(q,x,7,(30,24,34),110)
    return im
bulldog().save(D+'/prop_bulldog_clip.png')
def pin(col):
    im=Image.new('RGBA',(5,6),(0,0,0,0)); q=im.load()
    base,light,dark=col
    for (x,y) in [(1,0),(2,0),(3,0),(0,1),(1,1),(2,1),(3,1),(4,1),(0,2),(1,2),(2,2),(3,2),(4,2),(1,3),(2,3),(3,3)]: put(q,x,y,base)
    put(q,1,1,light); put(q,2,0,light); put(q,3,3,dark); put(q,4,2,dark)
    put(q,2,4,(60,56,70)); put(q,3,4,(30,24,34),120); put(q,3,5,(30,24,34),80)
    return im
PINS={'red':((206,92,104),(240,150,156),(150,58,74)),'blue':((96,126,196),(150,176,226),(64,84,140)),
      'green':((116,170,120),(170,212,166),(76,122,86)),'yellow':((226,196,92),(248,230,150),(170,140,60))}
for n,c in PINS.items(): pin(c).save(D+f'/prop_pin_{n}.png')
def sticky(base,shade,light,size=22):
    im=Image.new('RGBA',(size+1,size+1),(0,0,0,0)); q=im.load()
    for y in range(size):
        for x in range(size):
            c=base
            if y<4: c=shade                                  # adhesive band
            if x+y>=2*size-7: continue                        # curled corner cut
            put(q,x,y,c)
    for k in range(6):                                        # curl: lighter triangle
        for j in range(k+1): put(q,size-1-j,size-7+k- (k-j) ,light) if size-7+k-(k-j)>=0 else None
    for x in range(size-6): put(q,x,size-1,shade)
    for y in range(size-6): put(q,size-1,y,shade)
    for x in range(1,size-5): put(q,x,size,(30,24,34),90)     # drop shadow
    for y in range(1,size-5): put(q,size,y,(30,24,34),90)
    # faint ruled lines
    for yy in range(8,size-3,4):
        for x in range(3,size-4):
            if q[x,yy][3] and (x%2==0): put(q,x,yy,shade)
    return im
STK={'yellow':((236,214,122),(220,194,100),(250,238,170)),'pink':((234,178,188),(214,152,166),(248,214,220)),
     'blue':((170,196,226),(146,172,208),(212,228,244)),'green':((188,214,160),(164,192,136),(222,238,200))}
for n,(b,s,l) in STK.items(): sticky(b,s,l).save(D+f'/prop_sticky_{n}.png')
def polaroid():
    im=Image.new('RGBA',(21,25),(0,0,0,0)); q=im.load()
    for y in range(24):
        for x in range(20): put(q,x,y,(234,230,220))
    for x in range(20): put(q,x,0,(246,244,238)); put(q,x,23,(200,194,184))
    for y in range(24): put(q,19,y,(200,194,184))
    for y in range(2,17):
        for x in range(2,18): put(q,x,y,(52,50,66))                # photo window (photo goes here)
    for x in range(2,18): put(q,x,2,(36,34,48))
    for x in range(1,21): put(q,x,24,(30,24,34),90)
    for y in range(1,24): put(q,20,y,(30,24,34),90)
    return im
polaroid().save(D+'/prop_polaroid.png')
def slip():
    im=Image.new('RGBA',(27,34),(0,0,0,0)); q=im.load()
    for y in range(32):
        for x in range(26): put(q,x,y,(228,226,214))
    for y in range(32):
        if y%2==0: put(q,0,y,(200,198,186))          # tear-off perforation
    for yy in range(5,30,4):
        for x in range(3,23):
            if x%3: put(q,x,yy,(170,168,160))
    for x in range(1,27): put(q,x,32,(30,24,34),90)
    for y in range(1,33): put(q,26,y,(30,24,34),90)
    return im
slip().save(D+'/prop_paper_slip.png')
# board shadows on wall
def shadow(w,h,dx=3,dy=3,a=95):
    im=Image.new('RGBA',(w+dx,h+dy),(0,0,0,0)); q=im.load()
    for y in range(dy,h+dy):
        for x in range(dx,w+dx): put(q,x,y,(20,14,26),a)
    return im
shadow(97,112).save(D+'/board_cork_tall_shadow.png'); shadow(97,30).save(D+'/board_cork_strip_shadow.png')

# ---------- preview: full desk + boards with sample notes ----------
M1=ART+'/01_监控屏'; M2=ART+'/02_档案电脑'
CW,CH=480,270
s=Image.new('RGBA',(CW,CH),(58,50,66,255)); sp=s.load()
for y in range(CH):
    for x in range(CW):
        if (x*7+y*3)%23==0: sp[x,y]=(62,54,71,255)
dd=ImageDraw.Draw(s)
for f in [M1+'/monitor_shadow.png',M2+'/archive_shadow.png',M1+'/cable_monitor_power.png',M1+'/cable_monitor_video.png',
          M2+'/cable_archive_power.png',M2+'/cable_archive_data.png',M1+'/monitor_back.png',M2+'/archive_back.png',M2+'/archive_stand.png',M1+'/monitor_feet.png']:
    s.alpha_composite(Image.open(f))
s.alpha_composite(Image.open(M1+'/monitor_screen_off.png'),(25,24)); s.alpha_composite(Image.open(M1+'/monitor_frame_v2.png'),(10,9))
s.alpha_composite(Image.open(M2+'/archive_ui_list.png'),(212,17)); s.alpha_composite(Image.open(M2+'/archive_frame.png'),(204,9))
s.alpha_composite(shadow(97,30),(367,16)); s.alpha_composite(SB,(367,16))
s.alpha_composite(CR,(367,53))
s.alpha_composite(shadow(97,112),(367,91)); s.alpha_composite(TB,(367,91))
# sample content
s.alpha_composite(Image.open(D+'/prop_sticky_yellow.png'),(372,20)); s.alpha_composite(Image.open(D+'/prop_pin_red.png'),(381,19))
s.alpha_composite(Image.open(D+'/prop_sticky_pink.png'),(398,21)); s.alpha_composite(Image.open(D+'/prop_pin_blue.png'),(407,20))
for i,x in enumerate((378,410,442)):
    if i<2: s.alpha_composite(Image.open(D+'/prop_paper_slip.png'),(x-9,58))
    s.alpha_composite(Image.open(D+'/prop_bulldog_clip.png'),(x-4,54))
s.alpha_composite(Image.open(D+'/prop_sticky_yellow.png'),(374,98)); s.alpha_composite(Image.open(D+'/prop_pin_green.png'),(383,97))
s.alpha_composite(Image.open(D+'/prop_sticky_blue.png'),(400,104)); s.alpha_composite(Image.open(D+'/prop_pin_yellow.png'),(409,103))
s.alpha_composite(Image.open(D+'/prop_polaroid.png'),(430,99)); s.alpha_composite(Image.open(D+'/prop_pin_red.png'),(438,98))
s.alpha_composite(Image.open(D+'/prop_polaroid.png'),(384,140)); s.alpha_composite(Image.open(D+'/prop_pin_blue.png'),(392,139))
s.alpha_composite(Image.open(D+'/prop_sticky_green.png'),(422,150)); s.alpha_composite(Image.open(D+'/prop_pin_red.png'),(431,149))
dd.rectangle([203,165,352,194],fill=(96,74,84,255)); dd.line([203,165,352,165],fill=(122,96,106,255))
dd.rectangle([0,198,CW-1,CH-1],fill=(92,72,80,255)); dd.line([0,198,CW-1,198],fill=(116,92,100,255))
s.alpha_composite(Image.open(M2+'/archive_stand.png'))
s.resize((CW*3,CH*3),Image.NEAREST).convert('RGB').save(D+'/预览_桌面_3x.png')
s.crop((360,8,472,210)).resize((112*5,202*5),Image.NEAREST).convert('RGB').save(D+'/预览_细节_5x.png')
print('ok')
