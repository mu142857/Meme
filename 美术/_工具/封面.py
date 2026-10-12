"""Toy 封面：4:3（1200×900）和 1:1（500×500），输出到 meme/宣传素材/。
画面是一格监控画面：E 单元的夜视走廊，大笑奶龙站在镜头前，一个很显眼的绿色人脸识别框在扫它，
底下监控读数窗写着「未识别到人脸」。左上是像素标题「2026 热梗档案馆」，一枚红色的「伪」印章盖在标题上，小字「寻找伪人」。
像素的部分（标题、读数窗、框、机位字）按小画布画，再整数倍放大（像素字体 PixelFont 只用 14 的倍数，不糊）；
奶龙保持高清，只套老电视条纹（和游戏里一样）。"""
import os, math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(os.path.dirname(HERE))
PRJ=ROOT+'/meme'; OUT=ROOT+'/宣传素材'; os.makedirs(OUT,exist_ok=True)
FONT=PRJ+'/Shared/PixelFont.ttf'
GREEN=(150,236,170); LCD_BG=(20,34,26); WHITE=(240,238,232); PLUM=(46,30,52); RED=(210,58,70)


def font(px): return ImageFont.truetype(FONT,px)


def text(d,xy,s,px,fill,shadow=None):
	f=font(px)
	if shadow:
		for dx,dy in shadow[1]:
			d.text((xy[0]+dx,xy[1]+dy),s,font=f,fill=shadow[0])
	d.text(xy,s,font=f,fill=fill)


def cctv(size):
	"""夜视走廊铺满画面，压暗、四角暗角。"""
	bg=Image.open(PRJ+'/Art/feed/feed_corridor_E.png').convert('RGB')
	W,H=size; s=max(W/bg.width,H/bg.height)
	bg=bg.resize((round(bg.width*s),round(bg.height*s)),Image.LANCZOS)
	bg=bg.crop(((bg.width-W)//2,(bg.height-H)//2,(bg.width-W)//2+W,(bg.height-H)//2+H))
	bg=Image.eval(bg,lambda v:int(v*0.8))
	return bg.convert('RGBA')


def vignette(im,strength=0.55):
	W,H=im.size; m=Image.new('L',(W,H),0); d=ImageDraw.Draw(m)
	d.ellipse((-W*0.25,-H*0.2,W*1.25,H*1.2),fill=255); m=m.filter(ImageFilter.GaussianBlur(W*0.12))
	dark=Image.new('RGBA',(W,H),(8,6,14,255))
	return Image.composite(im,Image.blend(im,dark,strength),m)


def scanlines(im,every,alpha=34):
	W,H=im.size; ov=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(ov)
	for y in range(0,H,every): d.line([(0,y),(W,y)],fill=(0,0,0,alpha))
	return Image.alpha_composite(im,ov)


def nailong(height):
	im=Image.open(PRJ+'/Art/memes/nailong_front.png').convert('RGBA')
	s=height/im.height
	return im.resize((round(im.width*s),round(im.height*s)),Image.LANCZOS),s


def face_box(d,box,k,t=0.0):
	"""人脸识别框：四个角的粗括号、中间一个十字准星、框里稀疏的网点；框上面一行「扫描中…」。k = 像素粗细。"""
	x0,y0,x1,y1=box; L=(x1-x0)//4
	for (cx,cy,sx,sy) in ((x0,y0,1,1),(x1,y0,-1,1),(x0,y1,1,-1),(x1,y1,-1,-1)):
		d.rectangle(sorted_box(cx,cy,cx+sx*L,cy+sy*k),fill=GREEN+(255,))
		d.rectangle(sorted_box(cx,cy,cx+sx*k,cy+sy*L),fill=GREEN+(255,))
	mx,my=(x0+x1)//2,(y0+y1)//2
	for g in range(x0+2*k,x1-k,3*k):                       # 网点
		for h in range(y0+2*k,y1-k,3*k):
			d.rectangle((g,h,g,h),fill=GREEN+(70,))
	d.rectangle((mx-3*k,my,mx+3*k,my),fill=GREEN+(200,)); d.rectangle((mx,my-3*k,mx,my+3*k),fill=GREEN+(200,))


def sorted_box(a,b,c,e): return (min(a,c),min(b,e),max(a,c),max(b,e))


def scan_band(W,H,y,box_x0,box_x1,scale):
	"""一道横着扫过去的扫描光带（高清层）：中间一根亮线，上面拖一片渐隐的绿光。"""
	ov=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(ov)
	tail=int(60*scale)
	for i in range(tail):
		a=int(80*(1-i/tail)**2)
		d.line([(box_x0,y-i),(box_x1,y-i)],fill=(120,255,160,a))
	d.rectangle((box_x0,y-1*scale,box_x1,y+1*scale),fill=(200,255,210,235))
	return ov.filter(ImageFilter.GaussianBlur(0.6*scale))


def stamp(word,px):
	"""红色印章（作者：「伪」改成「伪人」）：实心红底的横长方印，字镂空成白色，边上有点掉色。
	不在这里转：先放大再在大图上平滑地转（像素字直接转会花）。"""
	pad=max(3,px//6); f=font(px)
	tmp=ImageDraw.Draw(Image.new('RGBA',(1,1))); bb=tmp.textbbox((0,0),word,font=f)
	Wd,Hd=bb[2]-bb[0]+pad*2,px+pad*2
	im=Image.new('RGBA',(Wd,Hd),RED+(255,)); d=ImageDraw.Draw(im); d.fontmode='1'
	d.text(((Wd-(bb[2]-bb[0]))//2-bb[0],(Hd-(bb[3]-bb[1]))//2-bb[1]),word,font=f,fill=(250,236,226,255))
	random.seed(7); p_=im.load()
	for y in range(Hd):
		for x in range(Wd):
			edge=min(x,y,Wd-1-x,Hd-1-y)
			if (edge<2 and random.random()<0.3) or random.random()<0.015:
				p_[x,y]=(0,0,0,0)
	return im


def make(W,H,k,L):
	"""W×H 成品；k = 像素放大倍数（小画布 W/k × H/k）；L = 布局参数。"""
	w,h=W//k,H//k
	# 1. 背景（高清）
	im=cctv((W,H))
	# 2. 奶龙（高清）
	nl,s=nailong(int(H*L['nl_h']))
	nx=int(W*L['nl_x']); ny=H-nl.height+int(H*L['nl_drop'])
	shadow=Image.new('RGBA',(W,H),(0,0,0,0)); ImageDraw.Draw(shadow).ellipse((nx+nl.width*0.12,H-int(H*0.05),nx+nl.width*0.9,H+int(H*0.04)),fill=(0,0,0,120))
	im=Image.alpha_composite(im,shadow.filter(ImageFilter.GaussianBlur(W*0.012)))
	im.alpha_composite(nl,(nx,ny))
	# 脸的位置（nailong_front：嘴在 0.39, 0.185）
	fx,fy=nx+int(0.40*nl.width),ny+int(0.16*nl.height)
	half=int(nl.width*L['box'])
	box=(fx-half,fy-int(half*1.0),fx+half,fy+int(half*1.05))
	im=Image.alpha_composite(im,scan_band(W,H,box[1]+int((box[3]-box[1])*0.62),box[0],box[2],k))
	im=scanlines(im,k)
	im=vignette(im,0.5)
	# 3. 像素层（小画布，最后整数倍放大）
	px=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(px); d.fontmode='1'
	sh=(PLUM+(255,),[(1,1),(2,2)])
	face_box(d,tuple(v//k for v in box),2)              # 人脸识别框（换到小画布的坐标）
	# 标题
	tx,ty=L['title']
	YEAR=(244,206,110,255)
	if L.get('year_inline'):                                # 「2026」放在「热梗」右边，给下面的大号「寻找伪人」腾地方
		y=ty
		yx=tx+int(d.textlength(L['lines'][0],font=font(L['t_big'])))+8
		text(d,(yx,ty+L['t_big']-L['t_small']-4),'2026',L['t_small'],YEAR,sh)
	else:
		text(d,(tx+2,ty),'2026',L['t_small'],YEAR,sh)
		y=ty+L['t_small']+4
	for line in L['lines']:
		text(d,(tx,y),line,L['t_big'],WHITE+(255,),(PLUM+(255,),[(2,2),(3,3),(4,4)]))
		y+=L['t_big']+2
	sp=L['sub_px']; sy=y+L['sub_gap']; sub_sh=(PLUM+(255,),[(1,1),(2,2)])
	text(d,(tx+2,sy),'寻找伪人',sp,YEAR,sub_sh)                # 和「2026」同一个黄（作者定）
	readout(d,w,h,L)
	px=px.resize((W,H),Image.NEAREST)
	im=Image.alpha_composite(im,px)
	for (cy,angle,words) in L.get('tapes',[]):              # 黄黑警戒线（贴在动态页会裁掉的上下两条里）
		t=tape(w+60,L['tape_h'],words)                       # 先按像素画、整数倍放大，再在大图上平滑地转一点点（字不会被转花）
		t=t.resize((t.width*k,t.height*k),Image.NEAREST).rotate(angle,resample=Image.BICUBIC,expand=True)
		sh_=Image.new('RGBA',t.size,(0,0,0,0)); sh_.putalpha(t.getchannel('A').point(lambda v:v*90//255))
		im.alpha_composite(sh_.filter(ImageFilter.GaussianBlur(2*k)),((W-t.width)//2+k,cy*k-t.height//2+2*k))
		im.alpha_composite(t,((W-t.width)//2,cy*k-t.height//2))
	# 4. 红印「伪」盖在奶龙肚子上
	st=stamp('伪人',L['stamp_px'])
	st=st.resize((st.width*k,st.height*k),Image.NEAREST).rotate(-12,resample=Image.BICUBIC,expand=True)
	cx,cy=nx+int(nl.width*L['stamp_rel'][0]),ny+int(nl.height*L['stamp_rel'][1])
	im.alpha_composite(st,(cx-st.width//2,cy-st.height//2))
	return im.convert('RGB')


def tape(tw,th,words=None):
	"""一截警戒胶带（小画布像素）：只有黄黑斜纹，不印字（作者：印字太花）。黄色压暗一点，不抢主体。"""
	Y=(206,172,78); K=(46,30,52)
	im=Image.new('RGBA',(tw,th),Y+(255,)); d=ImageDraw.Draw(im)
	sw=6
	for x in range(-th,tw+th,sw*2):
		d.polygon([(x,0),(x+sw,0),(x+sw-th,th),(x-th,th)],fill=K+(255,))
	d.rectangle((0,0,tw,0),fill=(226,196,104,255)); d.rectangle((0,th-1,tw,th-1),fill=(160,132,70,255))
	return im


def readout(d,w,h,L):
	"""底下一整条：监控屏下边框（灰紫外壳、细颗粒），嵌着游戏里那种读数窗——
	深紫凹槽、两层深绿的液晶、浅绿的字靠左；窗下面三盏小灯（绿、黄、红短横）。"""
	bh=L['bar_h']; top=h-bh
	d.rectangle((0,top,w,h),fill=(78,81,97,255))
	d.rectangle((0,top,w,top),fill=(98,102,120,255))           # 外壳上沿受光
	random.seed(3)
	for _ in range(w*bh//14):                                  # 外壳的细颗粒
		x,y=random.randrange(w),random.randrange(top+1,h)
		d.point((x,y),fill=(random.choice([70,86,92]),random.choice([72,90,98]),random.choice([88,106,112]),255))
	m=L['bar_pad']; wx0,wy0,wx1,wy1=m,top+m,w-m-1,top+m+L['lcd_h']
	d.rectangle((wx0-2,wy0-2,wx1+2,wy1+2),fill=(48,38,54,255))   # 凹槽
	d.rectangle((wx0-2,wy1+1,wx1+2,wy1+2),fill=(56,49,65,255))
	d.rectangle((wx0,wy0,wx1,wy1),fill=(40,64,54,255))           # 液晶下半
	d.rectangle((wx0,wy0,wx1,(wy0+wy1)//2),fill=(44,70,58,255))  # 液晶上半略亮
	tx_,ty_=wx0+L['lcd_px']//2,wy0+(wy1-wy0+1-L['lcd_px'])//2-1
	text(d,(tx_,ty_),'未识别到人脸',L['lcd_px'],GREEN+(255,))
	tx_+=int(d.textlength('未识别到人脸',font=font(L['lcd_px'])))
	text(d,(tx_,ty_),'！',L['lcd_px'],(236,96,104,255))          # 感叹号用警示红（作者：加个感叹号）
	ly=wy1+5
	for i,c in enumerate([(120,200,140),(226,196,104),(210,84,96)]):
		d.rectangle((wx0+4+i*10,ly,wx0+10+i*10,ly+1),fill=c+(255,))
	if L.get('grille'):                                       # 下边框多出来的地方：右边一片喇叭网孔
		for gy in range(wy1+10,h-6,4):
			for gx in range(w-130,w-10,4):
				d.rectangle((gx,gy,gx+1,gy+1),fill=(58,58,74,255))


## 4:3 封面在 B 站动态里会被裁成 16:9（上下各切掉 1/8，小画布上就是 y 37～263 以外的部分），
## 所以标题、识别框、读数窗都挤在中间这一条里；最下面多出来的是监控屏下边框（小灯、喇叭网孔），被切掉也不要紧。
L43=dict(nl_h=0.86,nl_x=0.54,nl_drop=0.01,box=0.30,title=(16,44),t_small=28,t_big=56,year_inline=True,
	lines=['热梗','档案馆'],sub_px=42,sub_gap=6,stamp_px=42,stamp_rel=(0.66,0.49),
	bar_h=92,bar_pad=6,lcd_h=40,lcd_px=42,tape_h=12,
	tapes=[(18,-1.2,None),(282,1.0,None)])
L11=dict(nl_h=0.96,nl_x=0.40,nl_drop=0.04,box=0.30,title=(8,16),t_small=14,t_big=42,
	lines=['热梗','档案馆'],sub_px=28,sub_gap=4,stamp_px=28,stamp_rel=(0.68,0.62),
	bar_h=50,bar_pad=6,lcd_h=32,lcd_px=28)

a=make(1200,900,3,L43); a.save(OUT+'/封面_4比3_1200x900.png')
b=make(500,500,2,L11); b.save(OUT+'/图标_1比1_500x500.png')
print('ok',OUT)
