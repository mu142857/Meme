"""03 墙上的小物件 v2（第二页用，约 1.5 倍）：便利贴、图钉、拍立得相片、长尾夹、打印纸条。无边缘：纸张只用受光面和淡投影。"""
import os, random
from PIL import Image, ImageDraw
ART=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D=ART+'/03_便利贴板'
random.seed(37)
SH=(46,34,56)
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
def sticky(base,shade,light,S=32):
    im=new(S+2,S+2); q=im.load(); d=ImageDraw.Draw(im)
    for x in range(2,S-6): q[x,S]=SH+(48,); q[x,S+1]=SH+(24,)               # soft drop shadow
    for y in range(2,S-6): q[S,y]=SH+(48,); q[S+1,y]=SH+(24,)
    for y in range(S):
        for x in range(S):
            if x+y>=2*S-10: continue                                          # curled corner cut
            q[x,y]=(shade if y<6 else base)+(255,)                            # adhesive band
    for k in range(9):                                                        # curl (lit underside of the lifted corner)
        for j in range(k+1):
            x=S-1-j; y=S-10+k-(k-j)
            if 0<=y<S: q[x,y]=light+(255,)
    for x in range(0,S-9): q[x,S-1]=shade+(255,)                              # paper falls into shade at the bottom
    for y in range(6,S-9): q[S-1,y]=shade+(255,)
    for yy in range(12,S-5,5):                                                # faint ruled lines
        for x in range(4,S-6):
            if q[x,yy][3] and x%2==0: q[x,yy]=shade+(255,)
    return im
for n,(b,s,l) in {'yellow':((236,214,122),(222,196,102),(250,238,170)),'pink':((234,178,188),(216,154,168),(248,214,220)),
                  'blue':((170,196,226),(148,174,210),(212,228,244)),'green':((188,214,160),(166,194,138),(222,238,200))}.items():
    sticky(b,s,l).save(D+f'/prop_sticky_{n}.png')
def pin(base,light,dark):
    im=new(8,9); q=im.load()
    shape=["..XXXX..",".XXXXXX.","XXXXXXXX","XXXXXXXX",".XXXXXX.","..XXXX.."]
    for y,row in enumerate(shape):
        for x,ch in enumerate(row):
            if ch=='X': q[x,y]=(dark if x+y>8 else base)+(255,)
    q[2,1]=light+(255,); q[3,1]=light+(255,); q[2,2]=light+(255,)
    q[4,6]=(110,104,120,255); q[4,7]=(90,84,100,255)                          # needle
    q[5,7]=SH+(60,); q[5,8]=SH+(30,)
    return im
for n,c in {'red':((206,92,104),(244,160,166),(160,64,78)),'blue':((96,126,196),(160,184,230),(70,92,150)),
            'green':((116,170,120),(176,216,172),(84,130,92)),'yellow':((226,196,92),(250,234,160),(178,148,66))}.items():
    pin(*c).save(D+f'/prop_pin_{n}.png')
def polaroid():
    W_,H_=30,36; im=new(W_+2,H_+2); q=im.load()
    for x in range(2,W_): q[x,H_]=SH+(48,); q[x,H_+1]=SH+(24,)
    for y in range(2,H_): q[W_,y]=SH+(48,); q[W_+1,y]=SH+(24,)
    for y in range(H_):
        for x in range(W_): q[x,y]=(234,230,220,255)
    for x in range(W_): q[x,H_-1]=(214,208,196,255)
    for y in range(H_): q[W_-1,y]=(222,216,204,255)
    for y in range(3,25):
        for x in range(3,27): q[x,y]=(60,58,76,255)                           # photo window (photo goes here)
    for x in range(3,27): q[x,3]=(52,50,68,255)
    return im
polaroid().save(D+'/prop_polaroid.png')
def clip():
    im=new(13,12); q=im.load(); M=[(214,214,220),(188,188,198),(154,154,168),(118,118,134),(90,90,106)]
    for y in range(3,9):
        for x in range(13): q[x,y]=(M[1] if y<6 else M[2])+(255,)
    for x in range(13): q[x,3]=M[0]+(255,); q[x,8]=M[3]+(255,)
    for (x,y) in [(3,0),(3,1),(3,2),(9,0),(9,1),(9,2),(4,0),(8,0)]: q[x,y]=M[3]+(255,)
    q[5,0]=M[0]+(255,); q[6,0]=M[0]+(255,)
    for x in range(1,12): q[x,9]=SH+(50,); q[x,10]=SH+(24,)
    return im
clip().save(D+'/prop_bulldog_clip.png')
def slip():
    W_,H_=38,48; im=new(W_+2,H_+2); q=im.load()
    for x in range(2,W_): q[x,H_]=SH+(48,); q[x,H_+1]=SH+(24,)
    for y in range(2,H_): q[W_,y]=SH+(48,); q[W_+1,y]=SH+(24,)
    for y in range(H_):
        for x in range(W_): q[x,y]=(230,228,216,255)
    for y in range(H_):
        if y%3==0: q[0,y]=(206,204,192,255)                                   # tear-off perforation
    for x in range(W_): q[x,H_-1]=(212,210,198,255)
    for x in range(4,W_-4): q[x,5]=(196,194,184,255); q[x,6]=(196,194,184,255)   # header rule
    for yy in range(11,H_-3,5):
        for x in range(4,W_-5):
            if x%3: q[x,yy]=(186,184,174,255)
    return im
slip().save(D+'/prop_paper_slip.png')
def unit_chart():
    """分区对照表：夹在夹子条第 4 个夹子上。比打印纸条厚一点的卡纸，六行（A～F），每行左边贴一小块那个单元走廊的颜色。"""
    W_,H_=38,48; im=new(W_+2,H_+2); q=im.load()
    for x in range(2,W_): q[x,H_]=SH+(48,); q[x,H_+1]=SH+(24,)
    for y in range(2,H_): q[W_,y]=SH+(48,); q[W_+1,y]=SH+(24,)
    for y in range(H_):
        for x in range(W_): q[x,y]=(236,232,220,255)
    for x in range(W_): q[x,H_-1]=(218,212,198,255); q[x,0]=(244,242,234,255)
    for y in range(1,H_-1): q[W_-1,y]=(222,216,202,255)
    for y in range(4,8):                                                       # 表头（字在放大以后才看得清）
        for x in range(4,W_-4): q[x,y]=(206,198,214,255)
    # 每个单元：走廊的 墙色/地色，上下两半
    SW=[((132,140,136),(92,98,98)),((240,238,232),(60,58,64)),((150,124,96),(98,96,88)),
        ((250,214,110),(130,210,150)),((118,128,104),(62,70,58)),((150,34,36),(40,34,46))]   # 最后一行 F 禁区：红牌、黑液
    for i,(wall,floor) in enumerate(SW):
        y0=11+i*6
        for y in range(y0,y0+4):
            for x in range(4,11): q[x,y]=(wall if y<y0+2 else floor)+(255,)
        for x in range(13,W_-5):
            if x%3: q[x,y0+2]=(186,184,174,255)
    return im
unit_chart().save(D+'/prop_unit_chart.png')
print('ok')
