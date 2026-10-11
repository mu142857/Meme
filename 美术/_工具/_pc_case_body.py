# --- 04 主机 (exec'd from layout_v2.py) ---
W,H=KW,KH; TOP=3
random.seed(41); np.random.seed(41)
img=Image.new('RGBA',(W,H),(0,0,0,0)); px=img.load()
def put(x,y,c,a=255):
    if 0<=x<W and 0<=y<H: px[x,y]=c+(a,)
for y in range(TOP):
    for x in range(1 if y==0 else 0, W-(1 if y==0 else 0)): put(x,y,C[0] if y>0 else C[1])
for x in range(1,W-1): put(x,0,C[5])
for y in range(TOP,H-2):
    for x in range(W): put(x,y,C[1] if y<H-6 else C[2])
for x in range(W): put(x,TOP,C[4]); put(x,TOP+1,C[0])
for y in range(TOP,H-2): put(0,y,C[5]); put(1,y,C[0]); put(W-1,y,C[6]); put(W-2,y,C[4])
for x in range(W): put(x,H-3,C[6])
for fx in (6,W-14):
    for x in range(fx,fx+8): put(x,H-2,RC[1]); put(x,H-1,(30,26,40))
step=12
pts=[(gx+random.uniform(-3,3),gy+random.uniform(-3,3)) for gy in range(-step,H+step,step) for gx in range(-step,W+step,step)]
tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
sh={i:random.choice([-1,0,0,0,0,1]) for i in range(len(tri.simplices))}
src=img.copy().load()
for y in range(TOP+2,H-3):
    for x in range(2,W-2):
        c=src[x,y][:3]
        if c in CS and src[x,y][3]: put(x,y,C[max(0,min(3,C.index(c)+sh[simp[y,x]]))])
for y in range(TOP+2,H-3):
    for x in range(2,W-2):
        c=px[x,y][:3]
        if c in CS:
            i=C.index(c); r=random.random()
            if r<0.02 and i<3: put(x,y,C[i+1])
            elif r<0.03 and i>0: put(x,y,C[i-1])
d=ImageDraw.Draw(img)
def rect(x0,y0,x1,y1,c): d.rectangle([x0,y0,x1,y1],fill=c+(255,))
def bay(x0,y0,x1,y1):
    rect(x0,y0,x1,y1,C[2]); d.line([x0,y0,x1,y0],fill=C[5]+(255,)); d.line([x0,y0,x0,y1],fill=C[5]+(255,))
    d.line([x0,y1,x1,y1],fill=C[0]+(255,)); d.line([x1,y0,x1,y1],fill=C[0]+(255,))
bay(5,7,46,13)
for x in range(8,44,4): put(x,10,C[4])
bay(5,15,46,22)
d.line([12,18,38,18],fill=C[6]+(255,)); d.line([12,19,38,19],fill=RC[0]+(255,)); d.line([12,20,38,20],fill=C[0]+(255,))
rect(40,17,43,18,C[3]); put(40,17,C[0]); put(9,17,(82,63,63))
for i,col in enumerate([(196,132,140),(206,170,112),(150,176,140),(132,140,190)]):
    for x in range(56,62): put(x,8+i,col)
for x in range(64,82,2): put(x,9,C[4]); put(x,10,C[0])
rect(56,14,74,22,(34,30,40)); d.rectangle([56,14,74,22],outline=C[5]+(255,)); d.line([57,23,75,23],fill=C[0]+(255,))
SEG_OFF=(58,44,48)
SEGS={'a':[(1,0),(2,0),(3,0)],'b':[(4,1),(4,2)],'c':[(4,4),(4,5)],'d':[(1,6),(2,6),(3,6)],'e':[(0,4),(0,5)],'f':[(0,1),(0,2)],'g':[(1,3),(2,3),(3,3)]}
def seg_digit(pp,ox,oy,col=None,on=''):
    for k,pts_ in SEGS.items():
        c=col if k in on else SEG_OFF
        if c is None: continue
        for (a,b) in pts_: pp[ox+a,oy+b]=c+(255,)
seg_digit(px,59,15); seg_digit(px,66,15)
rect(78,15,85,20,C[2]); d.line([78,15,85,15],fill=C[0]+(255,)); d.line([78,20,85,20],fill=C[5]+(255,)); d.line([85,15,85,20],fill=C[5]+(255,))
for (x,y) in [(90,15),(91,15),(92,15),(89,16),(93,16),(89,17),(93,17),(89,18),(93,18),(90,19),(91,19),(92,19)]: put(x,y,C[5])
for (x,y) in [(90,16),(91,16),(92,16),(90,17),(92,17),(90,18),(91,18),(92,18)]: put(x,y,(176,170,160))
put(91,17,C[6]); put(91,18,C[6])
for y in range(8,23,3):
    for x in range(100,126): put(x,y,C[4]); put(x,y+1,C[0])
L1,L2=W-26,W-21
for lx_ in (L1,L2): rect(lx_-1,8,lx_+2,11,C[4])
put(L1,9,(82,63,63)); put(L1+1,9,(82,63,63)); put(L1,10,(70,56,56)); put(L1+1,10,(70,56,56))
put(L2,9,(96,74,60)); put(L2+1,9,(96,74,60)); put(L2,10,(84,64,52)); put(L2+1,10,(84,64,52))
rect(W-28,15,W-23,19,C[2]); d.line([W-28,15,W-23,15],fill=C[0]+(255,)); d.line([W-28,19,W-23,19],fill=C[5]+(255,)); d.line([W-23,15,W-23,19],fill=C[5]+(255,))
rect(W-19,13,W-7,22,C[5]); rect(W-18,14,W-8,21,C[3]); rect(W-18,14,W-9,20,C[2])
d.line([W-18,14,W-9,14],fill=C[0]+(255,)); d.line([W-18,14,W-18,20],fill=C[0]+(255,))
cx_=W-13
for (x,y) in [(0,0),(0,1),(-1,0),(1,0),(-2,1),(2,1),(-2,2),(2,2),(-1,3),(0,3),(1,3)]: put(cx_+x,16+y,C[5])
for (sx,sy,l) in [(20,25,3),(70,24,4),(116,25,3)]:
    for k in range(l): put(sx+k,sy,C[0])
img.save(C4+'/pc_case.png'); pcase=img
on=Image.new('RGBA',(W,H),(0,0,0,0)); po=on.load()
for (x,y) in [(L1,9),(L1+1,9),(L1,10),(L1+1,10)]: po[x,y]=(126,214,152,255)
for (x,y) in [(L2,9),(L2+1,9),(L2,10),(L2+1,10)]: po[x,y]=(232,178,96,255)
on.save(C4+'/pc_case_leds_on.png'); pleds=on
dg=Image.new('RGBA',(W,H),(0,0,0,0)); dgp=dg.load()
seg_digit(dgp,59,15,(246,108,96),'acdefg'); seg_digit(dgp,66,15,(246,108,96),'acdefg')
dg.save(C4+'/pc_case_display_66.png'); pdisp=dg
