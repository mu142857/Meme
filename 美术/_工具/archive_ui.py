import sys, random
sys.path.insert(0, sys.argv[2])
from pixkit import *
from PIL import Image, ImageDraw, ImageFont
D=sys.argv[1]; S=sys.argv[2]; FONT=sys.argv[3]; M=sys.argv[4]
HW=HH=119
hole=rr_mask(HW,HH,3); hm=hole.load()
NAVY=(64,60,110); NAVY2=(52,48,92); TITLE=(74,70,124); TITLEL=(96,92,146)
WIN=(176,184,190); WIN2=(170,178,184); WINL=(204,210,214); WINS=(132,142,152)
ROW_A=(198,204,208); ROW_B=(188,195,200); FIELD=(220,224,226)
SEL=(104,120,196); SELL=(138,152,214); SELS=(84,96,168)
CARD=(104,120,196); CARD2=(99,114,188); CARDL=(138,152,214); CARDS=(84,96,168)
def base():
    im=Image.new('RGBA',(HW,HH),(0,0,0,0)); p=im.load()
    for y in range(HH):
        for x in range(HW): p[x,y]=(WIN if y%2==0 else WIN2)+(255,)
    return im
def bevel_out(d,x0,y0,x1,y1,fill,light=WINL,shade=WINS):
    d.rectangle([x0,y0,x1,y1],fill=fill+(255,)); d.line([x0,y0,x1,y0],fill=light+(255,)); d.line([x0,y0,x0,y1],fill=light+(255,))
    d.line([x0,y1,x1,y1],fill=shade+(255,)); d.line([x1,y0,x1,y1],fill=shade+(255,))
def bevel_in(d,x0,y0,x1,y1,fill):
    d.rectangle([x0,y0,x1,y1],fill=fill+(255,)); d.line([x0,y0,x1,y0],fill=WINS+(255,)); d.line([x0,y0,x0,y1],fill=WINS+(255,))
    d.line([x0,y1,x1,y1],fill=WINL+(255,)); d.line([x1,y0,x1,y1],fill=WINL+(255,))
def titlebar(im,d):
    p=im.load()
    for y in range(0,12):
        for x in range(HW): p[x,y]=(TITLE if y%2==0 else NAVY)+(255,)
    d.line([0,0,HW-1,0],fill=TITLEL+(255,)); d.line([0,11,HW-1,11],fill=NAVY2+(255,))
    for i,bx in enumerate([HW-11]):   # close button
        bevel_out(d,bx,2,bx+8,9,WIN)
        for k in range(4): p[bx+2+k,4+k]=NAVY+(255,); p[bx+5-k,4+k]=NAVY+(255,)
def mag(p,x,y,c):
    for (a,b) in [(1,0),(2,0),(0,1),(3,1),(0,2),(3,2),(1,3),(2,3),(4,4),(5,5)]: p[x+a,y+b]=c+(255,)
def finish(im):
    p=im.load()
    for y in range(HH):
        for x in range(HW):
            if not hm[x,y]: p[x,y]=(0,0,0,0)
    return im

# ---------- LIST PAGE ----------
L=base(); d=ImageDraw.Draw(L); p=L.load()
titlebar(L,d)
# search row y14..26
bevel_in(d,3,14,83,26,FIELD); mag(p,6,17,NAVY)
bevel_out(d,86,14,115,26,WIN)            # 检索 button
# list area y29..102 : 6 rows x 12px, inset
bevel_in(d,3,29,108,103,ROW_A)
ROWS=[]
for i in range(6):
    y0=30+i*12; y1=y0+11
    d.rectangle([4,y0,107,y1],fill=(ROW_A if i%2==0 else ROW_B)+(255,))
    # thumbnail slot 10x10
    d.rectangle([6,y0+1,15,y1-1],fill=WINS+(255,)); d.line([6,y0+1,15,y0+1],fill=NAVY+(255,)); d.line([6,y0+1,6,y1-1],fill=NAVY+(255,))
    ROWS.append((y0,y1))
# scrollbar x110..115
bevel_in(d,110,29,115,103,WIN2)
bevel_out(d,110,29,115,34,WIN); bevel_out(d,110,98,115,103,WIN)
for (x,y) in [(112,31),(113,31),(111,32),(114,32)]: p[x,y]=NAVY+(255,)
for (x,y) in [(111,100),(114,100),(112,101),(113,101)]: p[x,y]=NAVY+(255,)
bevel_out(d,110,36,115,58,WIN)  # thumb
for y in (45,47,49): d.line([111,y,114,y],fill=WINS+(255,))
# status bar y106..118
bevel_in(d,3,106,115,117,WIN2)
finish(L); L.save(D+'/archive_ui_list.png')
# selected-row highlight sprite (104x12)
R=Image.new('RGBA',(104,12),SEL+(255,)); rd=ImageDraw.Draw(R)
rd.line([0,0,103,0],fill=SELL+(255,)); rd.line([0,11,103,11],fill=SELS+(255,))
R.save(D+'/archive_ui_row_selected.png')
# text caret 1x9
Image.new('RGBA',(1,9),NAVY+(255,)).save(D+'/archive_ui_caret.png')

# ---------- DETAIL PAGE ----------
T=base(); d=ImageDraw.Draw(T); p=T.load()
titlebar(T,d)
bevel_out(d,2,2,13,9,WIN)   # back button
for (x,y) in [(5,5),(6,4),(6,6),(7,3),(7,7)]: p[x,y]=NAVY+(255,)
for x in range(8,11): p[x,5]=NAVY+(255,)
# document card y13..63 with dog-ear
DE=9
for y in range(13,64):
    for x in range(2,117):
        if y-13<DE and x>116-DE+(y-13): continue
        p[x,y]=(CARD if y%2==0 else CARD2)+(255,)
for x in range(2,117-DE): p[x,13]=CARDL+(255,)
for y in range(13,64): p[2,y]=CARDL+(255,)
for x in range(2,117): p[x,63]=CARDS+(255,)
for y in range(13+DE,64): p[116,y]=CARDS+(255,)
for y in range(0,DE):
    for x in range(117-DE,117-DE+y+1): p[x,13+y]=CARDL+(255,)
    p[117-DE+y,13+y]=CARDS+(255,)
for x in range(117-DE,117): p[x,13+DE]=CARDS+(255,)
random.seed(5)
for y in range(14,63):
    for x in range(3,116):
        if p[x,y][:3] in (CARD,CARD2) and random.random()<0.035: p[x,y]=(CARDS if random.random()<0.6 else CARDL)+(255,)
# photo slot 36x46 at (5,15)
d.rectangle([5,15,42,61],fill=(150,162,172,255)); d.rectangle([5,15,42,61],outline=NAVY+(255,))
for (cx,cy,dx,dy) in [(6,16,1,1),(41,16,-1,1),(6,60,1,-1),(41,60,-1,-1)]:
    for k in range(3):
        for j in range(3-k): p[cx+dx*j,cy+dy*k]=(214,220,232,255)
# 4 field rows (12px) at y15..62, x46..114: label column dotted base
for i in range(4):
    yb=26+i*12
    for x in range(46,114):
        if x%2==0: p[x,yb]=CARDS+(255,)
# tabs y66..76
TABS=[(3,38),(40,75),(77,112)]
for i,(a,b) in enumerate(TABS):
    if i==0:
        d.rectangle([a,66,b,77],fill=WINL+(255,)); d.line([a,66,b,66],fill=(230,234,236,255)); d.line([a,66,a,77],fill=(230,234,236,255)); d.line([b,66,b,77],fill=WINS+(255,))
    else:
        bevel_out(d,a,67,b,77,WIN)
# content pane y78..117
bevel_in(d,3,78,115,117,FIELD)
for i in range(3):
    yb=89+i*12
    for x in range(6,112):
        if x%3==0: p[x,yb]=(200,206,210,255)
finish(T); T.save(D+'/archive_ui_detail.png')

# ---------- previews with real text ----------
font=ImageFont.truetype(FONT,12)
def text(im,x,y,s,c):
    m=Image.new('L',im.size,0); dm=ImageDraw.Draw(m); dm.fontmode='1'; dm.text((x,y),s,font=font,fill=255)
    im.paste(Image.new('RGBA',im.size,c+(255,)),(0,0),m)
def thumb(name,box):
    try: return Image.open(S+'/'+name).crop(box).convert('RGBA').resize((9,9),Image.LANCZOS)
    except: return None
WHITE=(236,238,240)
lp=L.copy()
text(lp,3,0,'档案检索',WHITE); text(lp,6,15,'  ',NAVY)
text(lp,13,15,'刀盾',NAVY); lp.alpha_composite(Image.open(D+'/archive_ui_caret.png'),(36,16))
text(lp,90,15,'检索',NAVY)
items=[('我的刀盾','c_daodun.png',(95,20,215,140)),('胆子真是肥嘟','c_daishu.png',(0,25,130,145)),('牛来','c_niulai.png',(0,25,140,140)),
       ('大狗叫','c_dagou.png',(110,0,245,137)),('叮咚鸡',None,None),('大笑奶龙','c_nailong.png',(40,0,200,140))]
for i,(n,f,b) in enumerate(items):
    y0=30+i*12
    if i==0: lp.alpha_composite(Image.open(D+'/archive_ui_row_selected.png'),(4,y0))
    t=thumb(f,b) if f else None
    if t: lp.alpha_composite(t,(7,y0+2))
    text(lp,19,y0,n,WHITE if i==0 else NAVY)
text(lp,6,106,'共 8 条',NAVY)
dp=T.copy()
text(dp,17,0,'No.0213',WHITE)
ph=Image.open(S+'/c_daodun.png').crop((110,20,200,135)).convert('RGBA').resize((36,46),Image.LANCZOS); dp.alpha_composite(ph,(6,16))
for i,s in enumerate(['我的刀盾','2026.02','空耳·AI','刀 · 盾']): text(dp,47,15+i*12,s,WHITE)
for (a,b),s in zip(TABS,['档案','备注','数值']): text(dp,a+7,66,s,NAVY)
for i,s in enumerate(['口头禅：我的刀盾？','情绪：迷茫 99%','热度：37.5~38.5℃']): text(dp,6,78+i*12,s,NAVY)
# composite into the frame on a temporary wall/desk
af=Image.open(D+'/archive_frame.png')
def scene(ui,name):
    bg=Image.new('RGBA',(161,161),(58,50,66,255)); bgp=bg.load()
    for y in range(161):
        for x in range(161):
            if (x*7+y*3)%23==0: bgp[x,y]=(62,54,71,255)
    bg.alpha_composite(ui,(6+15,6+15)); bg.alpha_composite(af,(6,6))
    bg.resize((bg.width*4,bg.height*4),Image.NEAREST).convert('RGB').save(D+'/'+name)
scene(lp,'预览_列表页_4x.png'); scene(dp,'预览_详情页_4x.png')
# full desk placeholder: both monitors
mf=Image.open(M+'/01_监控屏/monitor_frame_v2.png'); mo=Image.open(M+'/01_监控屏/monitor_screen_off.png')
full=Image.new('RGBA',(480,270),(58,50,66,255)); fp=full.load()
for y in range(270):
    for x in range(480):
        if (x*7+y*3)%23==0: fp[x,y]=(62,54,71,255)
ImageDraw.Draw(full).rectangle([0,198,479,269],fill=(92,72,80,255)); ImageDraw.Draw(full).line([0,198,479,198],fill=(116,92,100,255))
full.alpha_composite(mo,(25,24)); full.alpha_composite(mf,(10,9)); full.alpha_composite(lp,(219,24)); full.alpha_composite(af,(204,9))
full.resize((1440,810),Image.NEAREST).convert('RGB').save(D+'/预览_桌面占位_3x.png')
print('ok')
