"""15 奶龙写真 + 商店第二页的三样新商品（2026-10-12 作者：瓜、奶龙写真、200 硬币的通关商品）。
- 写真大图：美术/15_奶龙写真/nailong_photo.svg（二次元奶龙娘，矢量手画）→ Chrome 无头截图成 600x800 的 nailong_photo.png。
  梗图类的图保持高清，不像素化（在游戏里点开墙上那张拍立得看）。
- 墙上的拍立得 prop_nailong_polaroid.png（38x46，像素）：白边 + 缩小的写真 + 顶上一条半透明胶带。贴在第二页墙上（买了才有）。
- 商品图 40x40：shop_melon（华强的瓜：金子做的瓜粒子）、shop_nailong_photo（写真）、shop_dayshift（白班调令）。
都输出到 美术/15_奶龙写真/，再拷进工程 meme/Art/shop/。"""
import os, sys, shutil, subprocess, tempfile
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from PIL import Image, ImageDraw
from oscar_shade import facet
ART=os.path.dirname(HERE); D=ART+'/15_奶龙写真'; PRJ=os.path.dirname(ART)+'/meme/Art/shop'
CHROME='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
DARK=(84,78,98)
SHADOW=(60,48,72,90)
OUT={}

# =============== 写真大图（SVG → PNG） ===============
svg=D+'/nailong_photo.svg'; png=D+'/nailong_photo.png'
with tempfile.TemporaryDirectory() as tmp:
	subprocess.run([CHROME,'--headless=new','--disable-gpu','--hide-scrollbars','--force-device-scale-factor=1',
		'--window-size=600,800','--user-data-dir='+tmp,'--screenshot='+png,'file://'+svg],
		check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
photo=Image.open(png).convert('RGBA')
shutil.copyfile(png,PRJ+'/nailong_photo.png')


def canvas(w=40,h=40):
	im=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(im)
	R=lambda b,c: d.rectangle(b,fill=c if len(c)==4 else c+(255,))
	P=lambda xy,c: im.putpixel(xy,c if len(c)==4 else c+(255,))
	return im,d,R,P


def thumb(w,h):
	"""写真缩成 w×h（取脸那一块），色数压一压，像一张小照片。"""
	t=photo.crop((110,96,490,476)).resize((w,h),Image.LANCZOS).convert('RGB')
	return t.quantize(colors=24,method=Image.Quantize.MEDIANCUT).convert('RGBA')


def polaroid(w,h,win,tape=True):
	"""一张拍立得：白边（上沿受光、右边和下沿厚度深一档），win=(x0,y0,x1,y1) 是照片窗口，底边留宽白。
	右下一层淡紫半透明影子。tape：顶上一条斜贴的半透明胶带。"""
	im,d,R,P=canvas(w,h)
	FR=[(250,248,242),(240,236,228),(222,216,206),(204,196,188)]
	R((2,2,w-1,h-1),SHADOW)                                      # 影子（往右下错 2）
	R((0,0,w-3,h-3),FR[1]); R((0,0,w-3,0),FR[0]); R((0,0,0,h-3),FR[0])
	R((w-4,1,w-3,h-3),FR[2]); R((1,h-4,w-3,h-3),FR[3])
	x0,y0,x1,y1=win
	im.alpha_composite(thumb(x1-x0+1,y1-y0+1),(x0,y0))
	R((x0,y1+1,x1,y1+1),FR[2])                                   # 照片下沿压进纸里的一道
	# 底边手写：一颗小粉心
	cx=(w-3)//2; cy=(y1+h-3)//2
	for dx,dy in ((-2,-1),(-1,-1),(1,-1),(2,-1),(-2,0),(-1,0),(0,0),(1,0),(2,0),(-1,1),(0,1),(1,1),(0,2)):
		P((cx+dx,cy+dy),(236,128,150))
	if tape:                                                     # 胶带：一条奶白、半透明，左低右高
		for i in range(12):
			x=cx-6+i; y=-1+(1 if i<6 else 0)
			for j in range(4):
				if 0<=y+j<h: P((x,y+j),(252,244,214,190) if j else (255,250,230,210))
	return im


OUT['prop_nailong_polaroid']=polaroid(38,46,(3,3,32,32))

# =============== 商品图：奶龙写真（立着的一张小拍立得，右上贴一颗心） ===============
im,d,R,P=canvas()
d.rectangle((6,37,35,38),fill=SHADOW)
card=polaroid(30,36,(2,2,25,25),tape=False)
im.alpha_composite(card,(5,2))
for dx,dy in ((0,0),(1,0),(3,0),(4,0),(-1,1),(0,1),(1,1),(2,1),(3,1),(4,1),(5,1),(0,2),(1,2),(2,2),(3,2),(4,2),(1,3),(2,3),(3,3),(2,4)):
	P((29+dx,1+dy),(236,96,128))
P((30,2),(255,190,206))
OUT['shop_nailong_photo']=im

# =============== 商品图：华强的瓜（一整个西瓜 + 切开一牙，瓜粒子是金的） ===============
im,d,R,P=canvas()
G=[(150,200,110),(116,170,86),(88,140,72),(70,112,64)]
d.rectangle((4,35,35,36),fill=SHADOW)
d.ellipse((3,8,35,35),fill=G[1]+(255,))
d.ellipse((5,9,30,30),fill=G[0]+(255,))                      # 左上受光
d.chord((3,8,35,35),20,160,fill=G[2]+(255,))                 # 下半背光
d.chord((5,16,35,35),30,120,fill=G[3]+(255,))
for x0 in (8,15,22,29):                                       # 深绿的锯齿条纹
	for y in range(10,34):
		x=x0+(1 if (y//2)%2 else 0)+(y-21)//6
		if (x-19)**2/16.5**2+(y-21.5)**2/13.5**2<0.95:
			P((x,y),G[3] if y>24 else G[2]); P((x+1,y),G[3] if y>24 else G[2])
P((12,12),(206,232,170)); P((13,12),(206,232,170)); P((11,13),(206,232,170))   # 一点高光
R((18,6,19,8),(130,104,74)); P((20,6),(150,122,86))         # 瓜蒂
# 切开的一牙：放在前面右下
RIND=[(116,170,86),(220,236,190)]; RED=[(244,110,110),(226,84,92),(204,66,80)]
d.polygon([(20,35),(38,35),(29,22)],fill=RED[1]+(255,))
d.polygon([(22,34),(29,24),(29,34)],fill=RED[0]+(255,))
R((20,35,38,35),RIND[1]); R((20,36,38,37),RIND[0])
GOLD=[(255,226,120),(232,184,70)]
for x,y in ((25,30),(29,28),(33,31),(28,33),(31,33)):        # 金子做的瓜粒子
	P((x,y),GOLD[1]); P((x,y-1),GOLD[0])
P((36,24),(255,240,170)); P((37,23),(255,240,170)); P((35,23),(255,240,170)); P((36,22),(255,240,170))   # 一闪
OUT['shop_melon']=facet(im,cell=6,min_area=30,seed=13,grad=0.6)

# =============== 商品图：白班调令（一张公文：顶上一轮太阳，几行字，右下红章） ===============
im,d,R,P=canvas()
PAPER=[(248,244,232),(236,230,214),(216,208,190),(196,186,168)]
d.rectangle((7,36,34,37),fill=SHADOW)
R((6,3,33,35),PAPER[1]); R((6,3,33,4),PAPER[0]); R((6,3,7,35),PAPER[0]); R((32,4,33,35),PAPER[2]); R((7,34,33,35),PAPER[3])
SUN=[(255,214,110),(250,184,82),(236,150,70)]
d.ellipse((14,6,25,17),fill=SUN[1]+(255,)); d.ellipse((15,7,22,14),fill=SUN[0]+(255,))
for x,y in ((19,4),(20,4),(12,11),(27,11),(13,6),(26,6)):     # 光芒
	P((x,y),SUN[2])
R((10,20,29,21),(150,140,160)); R((10,20,29,20),(170,160,176))   # 几行字
R((10,24,26,25),(170,162,176)); R((10,28,22,29),(170,162,176))
STAMP=(212,72,84)                                             # 红章：一个方印
R((23,26,30,33),STAMP); R((24,27,29,32),(236,120,126)); R((25,28,28,31),STAMP)
OUT['shop_dayshift']=facet(im,cell=6,min_area=30,seed=17,grad=0.6)

for k,v in OUT.items():
	v.save(f'{D}/{k}.png'); shutil.copyfile(f'{D}/{k}.png',f'{PRJ}/{k}.png')

# 预览：每张放大 6 倍，排在深色底上
pv=Image.new('RGBA',(sum(v.width*6+12 for v in OUT.values())+12,46*6+24),(40,34,48,255))
x=12
for v in OUT.values():
	big=v.resize((v.width*6,v.height*6),Image.NEAREST); pv.alpha_composite(big,(x,12)); x+=big.width+12
pv.save(f'{D}/预览_新商品_6x.png')
print('ok',len(OUT)+1)
