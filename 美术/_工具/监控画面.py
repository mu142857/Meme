"""12 监控画面：监控屏里的走廊，来访者站在里面。档案馆按类型分五个单元，一个单元一条走廊（设计草案 5.7）：
  A 人类   普通楼道
  B 画中人 线稿走廊：纸白、墨线，没有光影
  C 动物   普通楼道，暖一点，地上有爪印、墙边一个食盆
  D 画中兽 卡通走廊：平涂的亮色、粗黑边，像动画片背景
  E 实体   透视是歪的：每个面的消失点都不一样，尽头是一层套一层、看不到底的门框
这是「摄像头拍到的真实画面」，不是像素画：按 2 倍分辨率画（484×424），再模糊、加噪点，
在 Godot 里缩到屏幕大小（242×212），上面再盖一层老电视滤镜（扫描线、色散、噪点、滚动条）。
构图：一点透视，消失点在画面中上；尽头是入馆的金属门，门上方墙上刷着单元字母，顶上一排日光灯，地上是旧地砖。
来访者的脚踩在 FLOOR_Y 附近（Godot 里按这个放），五条走廊的地面都在同一个位置。
输出 12_监控画面/feed_corridor_A.png … _E.png，拷到 meme/Art/feed/。"""
import os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W,H=484,424; VX,VY=242,170
BX0,BY0,BX1,BY1=170,110,314,262          # back wall
TL,TR,BL,BR=(BX0,BY0),(BX1,BY0),(BX0,BY1),(BX1,BY1)
FONT='/System/Library/Fonts/Helvetica.ttc'

# 一点透视：所有往纵深走的线都是从消失点放出去的射线。
# P 点按纵深放大 m 倍（m=1 在尽头墙上，越大越近），射线画到 m=20，画面外的部分 PIL 自己裁掉。
def at(p,m,vp=(VX,VY)): return (vp[0]+(p[0]-vp[0])*m, vp[1]+(p[1]-vp[1])*m)

STYLES={
    #        ceiling        left wall      right wall     floor         back wall      tile line    stripe        skirting    door frame   door        light          ink   falloff blur noise
    'A':dict(ceil=(96,102,104),lw=(132,140,136),rw=(118,126,124),fl=(92,98,98),bw=(124,130,130),tile=(80,86,86),stripe=(104,112,110),skirt=(80,86,86),dframe=(84,90,98),door=(104,110,120),light=(214,224,210),ink=None,fall=0.55,blur=1.6,noise=5),
    'C':dict(ceil=(100,100,96),lw=(140,138,126),rw=(126,124,114),fl=(98,96,88),bw=(132,128,118),tile=(84,82,76),stripe=(150,124,96),skirt=(86,80,72),dframe=(92,86,80),door=(118,108,96),light=(226,222,196),ink=None,fall=0.55,blur=1.6,noise=5),
    'B':dict(ceil=(226,224,218),lw=(238,236,230),rw=(232,230,224),fl=(230,228,220),bw=(240,238,232),tile=(40,38,44),stripe=(40,38,44),skirt=(40,38,44),dframe=(40,38,44),door=(236,234,228),light=(250,250,246),ink=(30,28,34),fall=0.12,blur=1.0,noise=3),
    'D':dict(ceil=(120,170,230),lw=(250,214,110),rw=(240,196,96),fl=(130,210,150),bw=(255,228,140),tile=(96,176,118),stripe=(240,120,140),skirt=(230,96,110),dframe=(200,80,100),door=(255,150,170),light=(255,255,220),ink=(40,32,40),fall=0.2,blur=1.0,noise=3),
    'E':dict(ceil=(70,78,66),lw=(118,128,104),rw=(104,116,96),fl=(78,86,72),bw=(96,106,90),tile=(62,70,58),stripe=(126,138,108),skirt=(60,66,54),dframe=(60,66,72),door=(84,92,96),light=(200,230,170),ink=None,fall=0.7,blur=1.8,noise=7),
}

def render(u):
    s=STYLES[u]; random.seed(7); np.random.seed(7)
    im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im)
    ink=s['ink']; IW=3                                   # 墨线粗细（线稿和卡通才有）
    def poly(pts,fill,w=IW):
        d.polygon(pts,fill=fill)
        if ink: d.line(pts+[pts[0]],fill=ink,width=w,joint='curve')
    # E 单元：每个面各用各的消失点，墙角对不上
    vps={'ceil':(VX,VY),'lw':(VX,VY),'rw':(VX,VY),'fl':(VX,VY),'tile':(VX,VY)}
    if u=='E':
        vps={'ceil':(206,128),'lw':(296,196),'rw':(196,150),'fl':(276,222),'tile':(186,236)}
    def band(p,q,fill,vp,m0=1,m1=20):
        poly([at(p,m0,vp),at(q,m0,vp),at(q,m1,vp),at(p,m1,vp)],fill)
    band(TL,TR,s['ceil'],vps['ceil'])
    band(TL,BL,s['lw'],vps['lw'])
    band(TR,BR,s['rw'],vps['rw'])
    band(BL,BR,s['fl'],vps['fl'])
    poly([TL,TR,BR,BL],s['bw'])
    # floor tiles: 竖缝是尽头墙脚等分点放出去的射线；横缝按等距纵深排（离得越近越疏）
    tw=1 if ink else 2
    vt=vps['tile']
    n=4 if u=='D' else 8
    for k in range(1,n):
        x=BX0+(BX1-BX0)*k/n; d.line([at((x,BY1),1,vt),at((x,BY1),20,vt)],fill=s['tile'],width=tw+(1 if ink else 0))
    m=1.0; row=0
    while True:
        m*=1.32 if u!='D' else 1.6; y=VY+(BY1-VY)*m
        if y>H+40: break
        d.line([at(BL,m,vps['fl']),at(BR,m,vps['fl'])],fill=s['tile'],width=tw+(1 if ink else 0))
        row+=1
    # wall skirting + a stripe along both walls（窄条也是两条射线夹出来的，越近越粗）
    for frac,col,h in [(0.62,s['stripe'],3),(0.97,s['skirt'],4)]:
        y=BY0+(BY1-BY0)*frac
        if ink and col==ink:          # 线稿：腰线只画一根墨线
            for x,vp in ((BX0,vps['lw']),(BX1,vps['rw'])):
                d.line([at((x,y),1,vp),at((x,y),20,vp)],fill=ink,width=2)
        else:
            band((BX0,y-h/2),(BX0,y+h/2),col,vps['lw'])
            band((BX1,y-h/2),(BX1,y+h/2),col,vps['rw'])
    # E 单元：尽头不是墙，是一层套一层的门框，越往里越歪，看不到底
    if u=='E':
        cx,cy,w2,h2=242,206,64,56
        for i in range(9):
            k=0.78**i; ox=(i%2*2-1)*i*1.6; oy=-i*1.2
            x0,y0=cx+ox-w2*k,cy+oy-h2*k; x1,y1=cx+ox+w2*k,cy+oy+h2*k
            c=tuple(int(v*(0.9-0.08*i)) for v in s['dframe'])
            d.rectangle([x0,y0,x1,y1],outline=c,width=max(1,int(5*k)))
        d.rectangle([cx-w2*0.78**9,cy-h2*0.78**9-11,cx+w2*0.78**9,cy+h2*0.78**9-11],fill=(10,12,10))
    else:
        # door at the end
        d.rectangle([206,150,278,262],fill=s['dframe']); d.rectangle([210,154,274,262],fill=s['door'])
        d.line([(242,154),(242,262)],fill=s['dframe'],width=2)
        knob=(150,150,140) if not ink else ink
        d.rectangle([224,200,232,206],fill=knob); d.rectangle([252,200,260,206],fill=knob)
        if ink: d.rectangle([206,150,278,262],outline=ink,width=IW)
    # 门上方的单元字母（刷在墙上，代替出口牌）
    plate=[(214,118),(270,146)]
    pc={'A':(70,120,96),'B':(250,250,246),'C':(140,96,60),'D':(240,96,120),'E':(70,120,96)}[u]
    d.rectangle(plate,fill=pc,outline=ink if ink else None,width=IW if ink else 0)
    f=ImageFont.truetype(FONT,26)
    tc=(30,28,34) if u=='B' else (236,240,226)
    letter=u if u!='E' else 'E'
    d.text((242,133),letter,font=f,fill=tc,anchor='mm')
    if u=='E':                                  # 字母倒着又刷了一遍，没对齐
        d.text((246,129),'Ǝ',font=f,fill=(120,160,110),anchor='mm')
    # ceiling lights: 天花板上的长条灯，等距排开，也按透视画
    for i,z in enumerate((0.92,0.78,0.65,0.53,0.43)):
        if u=='E' and i==2: continue            # 坏了一盏
        m0,m1=1/z,1/(z-0.045); half=36
        vc=vps['ceil']
        poly([at((VX-half,BY0),m0,vc),at((VX+half,BY0),m0,vc),at((VX+half,BY0),m1,vc),at((VX-half,BY0),m1,vc)],s['light'],w=1)
    # C 单元：地上的爪印（按透视压扁）、右墙边一个食盆
    if u=='C':
        rnd=random.Random(3)
        for j in range(14):
            t=j/13; m=1.1+t*2.4
            px=VX+(-20+18*np.sin(j*1.3)+(j%2)*16)*m; py=VY+(BY1-VY)*m
            r=2.6*m; col=(66,62,56)
            d.ellipse([px-r,py-r*0.45,px+r,py+r*0.45],fill=col)
            for a in (-1.6,-0.5,0.5,1.6):
                tx=px+a*r*0.9; ty=py-r*0.8
                d.ellipse([tx-r*0.35,ty-r*0.18,tx+r*0.35,ty+r*0.18],fill=col)
        bx,by=388,352                            # 食盆
        d.ellipse([bx-30,by-8,bx+30,by+12],fill=(176,60,52)); d.ellipse([bx-24,by-6,bx+24,by+4],fill=(120,90,60))
    # D 单元：墙上几朵卡通云
    if u=='D':
        for cx,cy,r in ((70,150,16),(410,140,18),(110,90,12)):
            for dx in (-r,0,r):
                d.ellipse([cx+dx-r,cy-r,cx+dx+r,cy+r],fill=(255,255,255))
            if ink: d.arc([cx-2*r,cy-r,cx+2*r,cy+r],180,360,fill=ink,width=2)
    # light falloff: bright in the middle, dark edges
    arr=np.asarray(im).astype(float)
    yy,xx=np.mgrid[0:H,0:W]
    fall=1.0-s['fall']*(((xx-W/2)/(W/2))**2*0.7+((yy-H*0.4)/(H*0.7))**2)
    arr*=np.clip(fall,0.35,1.05)[...,None]
    if not ink:                                  # 只有真实的走廊有地上那一摊光
        pool=np.exp(-(((xx-W/2)/150)**2+((yy-372)/50)**2))
        arr+=pool[...,None]*np.array([22,26,22])
    if u=='E':                                   # 发绿、发闷
        arr*=np.array([0.92,1.04,0.9])
    im=Image.fromarray(np.clip(arr,0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(s['blur']))
    arr=np.asarray(im).astype(float)+np.random.normal(0,s['noise'],(H,W,1))
    out=A+'/12_监控画面/feed_corridor_%s.png'%u
    Image.fromarray(np.clip(arr,0,255).astype('uint8')).save(out)
    return out

for u in 'ABCDE':
    print(render(u))
print('FLOOR_Y(screen px) =', 372/2)
