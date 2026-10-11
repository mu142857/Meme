# --- depth layers + full preview (exec'd from layout_v2.py) ---
def back_layer(box,pal,hump_inset,hump_h,top_h=4,vents=6):
    x0,y0,w,h=box; im=cv(); q=im.load()
    hb=y0-top_h
    for k in range(hump_h):
        y=hb-1-k; inset=hump_inset+k*2
        for x in range(x0+inset,x0+w-inset): putp(q,x,y,pal[3] if k<hump_h-1 else pal[2])
        putp(q,x0+inset,y,pal[5]); putp(q,x0+w-inset-1,y,pal[6])
    yt=hb-hump_h
    for x in range(x0+hump_inset+hump_h*2-2,x0+w-hump_inset-hump_h*2+2): putp(q,x,yt,pal[5])
    mid=x0+w//2
    for i in range(vents):
        vx=mid-(vents*6)//2+i*6
        for x in range(vx,vx+3): putp(q,x,hb-2,pal[6]); putp(q,x,hb-3,pal[5])
    for k in range(top_h):
        y=y0-1-k; inset=1+(1 if k==top_h-1 else 0)
        for x in range(x0+inset,x0+w-inset): putp(q,x,y,pal[0] if k<top_h-1 else pal[1])
        putp(q,x0+inset,y,pal[5]); putp(q,x0+w-inset-1,y,pal[6])
    for x in range(x0+2,x0+w-2): putp(q,x,y0-top_h,pal[5])
    return im
def shadow_layer(box,dx=6,dy=5,extra_top=9,alpha=95):
    x0,y0,w,h=box; im=cv(); q=im.load()
    for y in range(y0-extra_top+dy,y0+h+dy):
        for x in range(x0+dx,x0+w+dx): putp(q,x,y,(20,14,26),alpha)
    return im
def bez(pts,n=300):
    out=[]
    for i in range(n+1):
        t=i/n; m=len(pts)-1
        out.append((sum(math.comb(m,k)*(1-t)**(m-k)*t**k*pts[k][0] for k in range(m+1)),
                    sum(math.comb(m,k)*(1-t)**(m-k)*t**k*pts[k][1] for k in range(m+1))))
    return out
def cable(path_pts,width,base,dark,light):
    im=cv(); dd=ImageDraw.Draw(im); pts=bez(path_pts)
    dd.line(pts,fill=dark+(255,),width=width,joint='curve')
    if width>=3: dd.line(pts,fill=base+(255,),width=width-2,joint='curve')
    hl=cv(); ImageDraw.Draw(hl).line([(x-0.6,y-0.6) for x,y in pts],fill=light+(255,),width=1)
    hl.putalpha(Image.composite(hl.split()[3],Image.new('L',(CW,CH),0),im.split()[3])); im.alpha_composite(hl)
    return im
MBOX=(MX,MY,MW,MW); ABOX=(AX,AY,AW,AW)
mback=back_layer(MBOX,P,32,5,4,9); mback.save(M1+'/monitor_back.png')
feet=cv(); fq=feet.load(); fb=MY+MW
for fx in (MX+16,MX+MW-32):
    for x in range(fx,fx+16): putp(fq,x,fb,RC[1]); putp(fq,x,fb+1,RC[0]); putp(fq,x,fb+2,(30,26,40))
    putp(fq,fx,fb,RC[2]); putp(fq,fx+1,fb,RC[2])
feet.save(M1+'/monitor_feet.png')
msh=shadow_layer(MBOX); msh.save(M1+'/monitor_shadow.png')
BLK=((40,34,48),(22,18,28),(108,98,122))
cv_video=cable([(214,150),(228,154),(219,190),(223,214)],3,*BLK); cv_video.save(M1+'/cable_monitor_video.png')
cv_power=cable([(MX+8,150),(-3,152),(6,186),(2,218)],4,*BLK); cv_power.save(M1+'/cable_monitor_power.png')
aback=back_layer(ABOX,C,22,4,3,5); aback.save(M2+'/archive_back.png')
st=cv(); sq=st.load(); cxs=AX+AW//2; yb=AY+AW
for y in range(yb,yb+2):
    for x in range(cxs-14,cxs+14): putp(sq,x,y,C[4] if y==yb else C[3])
    putp(sq,cxs-14,y,C[5]); putp(sq,cxs+13,y,C[6])
for k,y in enumerate(range(yb+2,yb+5)):
    half=32+k
    for x in range(cxs-half,cxs+half): putp(sq,x,y,C[0] if k==0 else C[2])
    putp(sq,cxs-half,y,C[5]); putp(sq,cxs+half-1,y,C[6])
for x in range(cxs-35,cxs+35): putp(sq,x,yb+5,C[6])
st.save(M2+'/archive_stand.png')
ash=shadow_layer(ABOX); ash.save(M2+'/archive_shadow.png')
ca_power=cable([(AX+AW-4,140),(392,146),(385,182),(389,214)],3,*BLK); ca_power.save(M2+'/cable_archive_power.png')
ca_vga=cable([(AX+AW-6,168),(390,172),(388,190),(AX+AW-6,196)],3,(150,142,158),(96,88,106),(204,198,212)); ca_vga.save(M2+'/cable_archive_vga.png')
ksh=Image.new('RGBA',(KW+4,KH+3),(0,0,0,0)); kq=ksh.load()
for y in range(3,KH):
    for x in range(4,KW+4): kq[x,y]=(20,14,26,95)
ksh.save(C4+'/pc_case_shadow.png')
# ---- full scene preview ----
s=Image.new('RGBA',(CW,CH),(58,50,66,255)); spx=s.load()
for y in range(CH):
    for x in range(CW):
        if (x*7+y*3)%23==0: spx[x,y]=(62,54,71,255)
for lay in (msh,ash,cv_power,cv_video,ca_power,ca_vga,mback,aback): s.alpha_composite(lay)
s.alpha_composite(ksh,(KX,KY))
dd=ImageDraw.Draw(s); dd.rectangle([0,DESK_Y,CW-1,CH-1],fill=(92,72,80,255)); dd.line([0,DESK_Y,CW-1,DESK_Y],fill=(116,92,100,255))
s.alpha_composite(pcase,(KX,KY)); s.alpha_composite(pleds,(KX,KY)); s.alpha_composite(pdisp,(KX,KY)); s.alpha_composite(st)
s.alpha_composite(feet)
s.alpha_composite(moff,(MX+MB,MY+MB)); s.alpha_composite(mframe,(MX,MY))
s.alpha_composite(lp,(AX+AB,AY+AB)); s.alpha_composite(aframe,(AX,AY))
s.alpha_composite(Image.open(M2+'/archive_led_power_on.png'),(AX+AW-36,AY+AB+ASH+7))
bx_,by_,_,_=BOARD_STRIP; s.alpha_composite(board_shadow(BOARD_STRIP[2],BOARD_STRIP[3]),(bx_,by_)); s.alpha_composite(SB,(bx_,by_))
bx_,by_,_,_=BOARD_RAIL; s.alpha_composite(CR,(bx_,by_))
bx_,by_,_,_=BOARD_TALL; s.alpha_composite(board_shadow(BOARD_TALL[2],BOARD_TALL[3]),(bx_,by_)); s.alpha_composite(TB,(bx_,by_))
def prop(n,xy):
    f=B3+'/'+n
    if os.path.exists(f): s.alpha_composite(Image.open(f),xy)
prop('prop_sticky_yellow.png',(396,13)); prop('prop_pin_red.png',(405,12)); prop('prop_sticky_pink.png',(422,14)); prop('prop_pin_blue.png',(431,13))
for i,x in enumerate((404,433,460)):
    if i<2: prop('prop_paper_slip.png',(x-9,51))
    prop('prop_bulldog_clip.png',(x-4,47))
prop('prop_sticky_yellow.png',(398,88)); prop('prop_pin_green.png',(407,87)); prop('prop_polaroid.png',(440,90)); prop('prop_pin_red.png',(448,89))
prop('prop_sticky_blue.png',(402,126)); prop('prop_pin_yellow.png',(411,125)); prop('prop_polaroid.png',(410,162)); prop('prop_pin_blue.png',(418,161))
prop('prop_sticky_green.png',(444,140)); prop('prop_pin_red.png',(453,139))
s.resize((CW*3,CH*3),Image.NEAREST).convert('RGB').save(ART+'/预览_整张桌面_3x.png')
