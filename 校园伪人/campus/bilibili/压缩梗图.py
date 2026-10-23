"""导出前跑（bilibili/export_web.sh 会调）：照片一类的图改成有损 WebP 导入，最长边不超过 1024。
梗图（Art/memes/，含换特征的 swap/ 和闪身步的动画帧）、商店的奶龙写真都是高清照片 / 3D 渲染，
无损 PNG 一张几百 KB，占了资源包的大半；有损 0.8 肉眼看不出来，体积小一个数量级。
同学的立绘（Art/memes/people/）主包另有一套：按画面上显示的大小缩、质量 0.7（见下面 PEOPLE_H）。
像素美术（显示器、软木板、图标……）不动，有损会糊。
改的是各张图旁边的 .import（Godot 的导入设置），所以新加的梗图下次导出也会自动套上。
返回值：改了几个（0 = 都已经是这样了）。"""
import os, re, sys, glob, json, math, struct
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# 梗图的最长边：主包（流畅模式）512，清晰模式的高清包 1024（bilibili/分包.py、export_web.sh 在拷贝的工程里传 1024）
MEME_LIMIT=sys.argv[1] if len(sys.argv)>1 else '1024'
# 同学的立绘（Art/memes/people/，源图 512×768）：主包缩到流畅模式画面上最大显示的像素（手册第七节），质量 0.7。
# 监控屏高 212 × 半身像占 0.9 × 测温枪 / 原图透镜放大 264/242 × 流畅模式 2 倍渲染 ≈ 416：整张画布最高显示 416 像素。
# 下雨版为了放伞加宽了画布，人按正常版的大小放（roster 里的 frame）：按 frame 那块显示 416 来算。
# 缩了不影响摆放和五官标点（cctv_feed.gd 都按贴图实际大小、比例算）。高清包（1024）不缩，还是源图。
PEOPLE='Art/memes/people/'
PEOPLE_H=416
PEOPLE_Q='0.7'


def png_size(path):
	with open(path,'rb') as f:
		return struct.unpack('>II',f.read(24)[16:24])


def people_limit(imp):
	png=imp[:-len('.import')]
	w,h=png_size(png)
	frame=FRAMES.get('res://'+os.path.relpath(png,ROOT).replace(os.sep,'/'),[0,0,1,1])
	return str(min(int(MEME_LIMIT), math.ceil(max(w,h)*PEOPLE_H/(h*float(frame[3])))))


FRAMES={}
for r in json.load(open(os.path.join(ROOT,'Data','roster.json'),encoding='utf-8')):
	for p,pts in r.get('points',{}).items():
		if len(pts.get('frame',[]))==4:
			FRAMES[p]=pts['frame']
PATTERNS=[('Art/memes/**/*.png.import',MEME_LIMIT), ('Art/shop/nailong_photo.png.import','1024')]
n=0
for pat,limit in PATTERNS:
	for f in glob.glob(os.path.join(ROOT,pat),recursive=True):
		people=os.path.relpath(f,ROOT).replace(os.sep,'/').startswith(PEOPLE)
		small=people and MEME_LIMIT!='1024'
		WANT={'compress/mode':'1', 'compress/lossy_quality':PEOPLE_Q if small else '0.8',
			'process/size_limit':people_limit(f) if small else limit}
		s=open(f,encoding='utf-8').read(); t=s
		for k,v in WANT.items():
			t=re.sub(r'^%s=.*$'%re.escape(k),'%s=%s'%(k,v),t,flags=re.M)
		if t!=s:
			open(f,'w',encoding='utf-8').write(t); n+=1
print('压缩梗图（梗图最长边 %s）：改了 %d 张的导入设置'%(MEME_LIMIT,n))
