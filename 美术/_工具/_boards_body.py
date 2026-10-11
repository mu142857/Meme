# --- 03 boards (exec'd from layout_v2.py) ---
random.seed(31)
WD=[(145,110,117),(133,99,106),(124,91,98),(115,84,91),(102,74,83),(84,58,69),(73,50,62),(58,40,52)]
CK=[(196,160,120),(184,148,108),(172,136,98),(160,124,88),(146,110,78),(128,94,66),(104,76,56)]
def bput(px,x,y,c,a=255): px[x,y]=c+(a,)
def wood_frame(im,fw):
    W_,H_=im.size; px=im.load()
    for y in range(H_):
        for x in range(W_):
            if x<fw or x>=W_-fw or y<fw or y>=H_-fw:
                if y<fw and y<=x<=W_-1-y: c=WD[1]
                elif y>=H_-fw and H_-1-y<=x<=W_-1-(H_-1-y): c=WD[4]
                elif x<fw: c=WD[2]
                else: c=WD[4]
                bput(px,x,y,c)
    for _ in range(int(W_*H_*0.02)):
        x=random.randrange(W_); y=random.randrange(H_)
        if not (x<fw or x>=W_-fw or y<fw or y>=H_-fw): continue
        L_=random.randint(3,8); c=random.choice([WD[3],WD[5],WD[0]])
        for k in range(L_):
            xx_,yy_=(x+k,y) if (y<fw or y>=H_-fw) else (x,y+k)
            if 0<=xx_<W_ and 0<=yy_<H_ and (xx_<fw or xx_>=W_-fw or yy_<fw or yy_>=H_-fw): bput(px,xx_,yy_,c)
    for x in range(W_): bput(px,x,0,WD[5]); bput(px,x,H_-1,WD[7])
    for y in range(H_): bput(px,0,y,WD[5]); bput(px,W_-1,y,WD[7])
    for x in range(1,W_-1): bput(px,x,1,WD[0])
    for y in range(1,H_-1): bput(px,1,y,WD[0])
    for x in range(fw-1,W_-fw+1): bput(px,x,fw-1,WD[6]); bput(px,x,H_-fw,WD[0])
    for y in range(fw-1,H_-fw+1): bput(px,fw-1,y,WD[6]); bput(px,W_-fw,y,WD[0])
def cork(im,fw):
    W_,H_=im.size; px=im.load()
    for y in range(fw,H_-fw):
        for x in range(fw,W_-fw):
            r=random.random(); c=CK[2]
            if r<0.18: c=CK[3]
            elif r<0.30: c=CK[1]
            elif r<0.36: c=CK[4]
            elif r<0.39: c=CK[0]
            bput(px,x,y,c)
    for _ in range(int((W_-2*fw)*(H_-2*fw)*0.03)):
        x=random.randrange(fw+1,W_-fw-1); y=random.randrange(fw+1,H_-fw-1); c=random.choice([CK[4],CK[5],CK[1]])
        bput(px,x,y,c)
        if random.random()<0.5: bput(px,x+1,y,c)
        else: bput(px,x,y+1,c)
    for _ in range(int((W_-2*fw)*(H_-2*fw)*0.004)):
        x=random.randrange(fw+2,W_-fw-2); y=random.randrange(fw+2,H_-fw-2); bput(px,x,y,CK[6]); bput(px,x+1,y+1,CK[0])
    for x in range(fw,W_-fw): bput(px,x,fw,CK[5])
    for y in range(fw,H_-fw): bput(px,fw,y,CK[4])
def bscrew(px,x,y):
    bput(px,x,y,(200,196,190)); bput(px,x+1,y,(150,144,140)); bput(px,x,y+1,(150,144,140)); bput(px,x+1,y+1,(110,104,104))
def board_shadow(w,h,dx=3,dy=3,a=95):
    im=Image.new('RGBA',(w+dx,h+dy),(0,0,0,0)); q=im.load()
    for y in range(dy,h+dy):
        for x in range(dx,w+dx): q[x,y]=(20,14,26,a)
    return im
_,_,tw_,th_=BOARD_TALL
TB=Image.new('RGBA',(tw_,th_)); wood_frame(TB,5); cork(TB,5); q=TB.load()
for (x,y) in [(2,2),(tw_-4,2),(2,th_-4),(tw_-4,th_-4)]: bscrew(q,x,y)
TB.save(B3+'/board_cork_tall.png'); board_shadow(tw_,th_).save(B3+'/board_cork_tall_shadow.png')
_,_,sw_,sh_=BOARD_STRIP
SB=Image.new('RGBA',(sw_,sh_)); wood_frame(SB,4); cork(SB,4); q=SB.load()
for (x,y) in [(1,sh_//2-1),(sw_-3,sh_//2-1)]: bscrew(q,x,y)
SB.save(B3+'/board_cork_strip.png'); board_shadow(sw_,sh_).save(B3+'/board_cork_strip_shadow.png')
_,_,rw_,rh_=BOARD_RAIL
CR=Image.new('RGBA',(rw_,rh_),(0,0,0,0)); q=CR.load()
for y in range(4,14):
    for x in range(rw_): bput(q,x,y,WD[4] if y>=12 else (WD[2] if y>5 else WD[1]))
for _ in range(50):
    x=random.randrange(2,rw_-2); y=random.randrange(5,12); L_=random.randint(3,9)
    for k in range(L_):
        if x+k<rw_-1: bput(q,x+k,y,random.choice([WD[3],WD[0]]))
for x in range(rw_): bput(q,x,4,WD[5]); bput(q,x,13,WD[6]); bput(q,x,14,(30,24,34),120)
for y in range(4,14): bput(q,0,y,WD[5]); bput(q,rw_-1,y,WD[6])
for (x,y) in [(3,8),(rw_-5,8)]: bscrew(q,x,y)
CR.save(B3+'/board_clip_rail_bg.png')
# props are size-independent: regenerate from the old script's logic
import subprocess
