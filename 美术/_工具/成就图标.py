"""14 成就：奖章图标 16x16（成就解锁的提示条、开始菜单「成就」页）。拿到的是金的，没拿到的是灰的。
按最终尺寸逐像素画，无边缘、无黑色。输出到 美术/14_成就/，同时拷进工程 meme/Art/achieve/。"""
import os, shutil
from PIL import Image, ImageDraw
HERE=os.path.dirname(os.path.abspath(__file__)); ART=os.path.dirname(HERE)
D=ART+'/14_成就'; PRJ=os.path.dirname(ART)+'/meme/Art/achieve'
os.makedirs(D,exist_ok=True); os.makedirs(PRJ,exist_ok=True)

def medal(metal, ribbon_l, ribbon_r, star):
	im=Image.new('RGBA',(16,16),(0,0,0,0)); d=ImageDraw.Draw(im)
	P=lambda xy,c: im.putpixel(xy,c+(255,))
	# 两条绶带（左浅右深），从顶上斜下来
	d.polygon([(3,0),(7,0),(9,6),(6,7)],fill=ribbon_l+(255,))
	d.polygon([(9,0),(13,0),(10,7),(7,6)],fill=ribbon_r+(255,))
	d.line([(4,0),(7,6)],fill=tuple(min(255,v+24) for v in ribbon_l)+(255,))
	# 奖章：外圈（下右背光）、面、受光弧
	d.ellipse((2,5,13,15),fill=metal[3]+(255,)); d.ellipse((2,5,12,14),fill=metal[1]+(255,))
	d.ellipse((4,7,11,14),fill=metal[2]+(255,)); d.ellipse((4,7,10,13),fill=metal[1]+(255,))
	d.arc((3,6,11,14),150,250,fill=metal[0]+(255,))
	# 五角星（小）
	for xy in star: P(xy,metal[0])
	for xy in ((7,11),(5,13),(9,13)): P(xy,metal[0])            # 星的中心和两只脚
	for xy in ((9,11),(9,12),(8,13)): P(xy,metal[2])           # 星右下的背光
	return im

STAR=[(7,8),(7,9),(4,10),(5,10),(6,10),(7,10),(8,10),(9,10),(10,10),(5,11),(6,11),(8,11),(6,12),(8,12)]
gold=medal([(255,240,170),(240,200,96),(218,168,72),(176,128,64)],(214,92,104),(170,64,84),STAR)
gray=medal([(196,192,204),(150,146,160),(128,124,140),(104,100,118)],(120,116,134),(98,94,112),STAR)
for name,im in (('medal',gold),('medal_locked',gray)):
	im.save(f'{D}/{name}.png'); shutil.copyfile(f'{D}/{name}.png',f'{PRJ}/{name}.png')
pv=Image.new('RGBA',(16*8*2+36,16*8+24),(40,34,48,255))
pv.alpha_composite(gold.resize((128,128),Image.NEAREST),(12,12)); pv.alpha_composite(gray.resize((128,128),Image.NEAREST),(152,12))
pv.save(f'{D}/预览_成就图标_8x.png'); print('ok')
