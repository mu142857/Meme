"""11 光：深夜灯光用的贴图，给 Godot 的 PointLight2D 和屏幕光晕用。
  light_glow.png   128×128 圆形光斑，中心亮、往外一档一档暗下去（分 7 档，有像素画的色阶感）
  halo_cctv.png    监控屏屏幕外一圈微光（只在屏幕外面，屏幕里是透明的），叠加模式放在 (16-10, 16-10)
  halo_archive.png 档案电脑屏幕外一圈微光，放在 (280-10, 10-10)
无黑色：光贴图是白的，颜色在 Godot 里给。"""
import os, json, math
from PIL import Image
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
O=A+'/11_光'
STEPS=7
im=Image.new('RGBA',(128,128)); q=im.load()
for y in range(128):
    for x in range(128):
        r=math.hypot(x-63.5,y-63.5)/64
        v=max(0.0,1-r)**1.6
        v=math.ceil(v*STEPS)/STEPS if v>0 else 0
        c=int(255*v); q[x,y]=(255,255,255,c)
im.save(O+'/light_glow.png')
G=json.load(open(A+'/_第一页坐标.json'))
PAD=10
for name,(sx,sy,sw,sh) in [('cctv',G['cctv']['screen']),('archive',G['archive']['screen'])]:
    W,H=sw+2*PAD,sh+2*PAD; h=Image.new('RGBA',(W,H)); hq=h.load()
    for y in range(H):
        for x in range(W):
            dx=max(PAD-x,0,x-(PAD+sw-1)); dy=max(PAD-y,0,y-(PAD+sh-1)); d=math.hypot(dx,dy)
            if d==0: continue
            v=max(0.0,1-d/PAD)**1.5
            v=math.ceil(v*4)/4 if v>0 else 0
            hq[x,y]=(255,255,255,int(255*v))
    h.save(f'{O}/halo_{name}.png')
print('ok')
