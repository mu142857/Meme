"""导出前跑（bilibili/export_web.sh 会调）：照片一类的图改成有损 WebP 导入，最长边不超过 1024。
梗图（Art/memes/，含换特征的 swap/ 和闪身步的动画帧）、商店的奶龙写真都是高清照片 / 3D 渲染，
无损 PNG 一张几百 KB，占了资源包的大半；有损 0.8 肉眼看不出来，体积小一个数量级。
像素美术（显示器、软木板、图标……）不动，有损会糊。
改的是各张图旁边的 .import（Godot 的导入设置），所以新加的梗图下次导出也会自动套上。
返回值：改了几个（0 = 都已经是这样了）。"""
import os, re, sys, glob
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# 梗图的最长边：主包（流畅模式）512，清晰模式的高清包 1024（bilibili/分包.py、export_web.sh 在拷贝的工程里传 1024）
MEME_LIMIT=sys.argv[1] if len(sys.argv)>1 else '1024'
PATTERNS=[('Art/memes/**/*.png.import',MEME_LIMIT), ('Art/shop/nailong_photo.png.import','1024')]
n=0
for pat,limit in PATTERNS:
	WANT={'compress/mode':'1', 'compress/lossy_quality':'0.8', 'process/size_limit':limit}
	for f in glob.glob(os.path.join(ROOT,pat),recursive=True):
		s=open(f,encoding='utf-8').read(); t=s
		for k,v in WANT.items():
			t=re.sub(r'^%s=.*$'%re.escape(k),'%s=%s'%(k,v),t,flags=re.M)
		if t!=s:
			open(f,'w',encoding='utf-8').write(t); n+=1
print('压缩梗图（梗图最长边 %s）：改了 %d 张的导入设置'%(MEME_LIMIT,n))
