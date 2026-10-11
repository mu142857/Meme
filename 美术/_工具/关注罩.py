"""01 监控屏 · 关注罩：第二晚木木扣上来的透明亚克力罩子，罩住归档键和封存键（不关注就按不了）。
62×34，放在画面 (201, 228)。无边缘画风：没有轮廓线，靠受光面区分——顶面一条亮、正面半透明、
右边和底座在背光里；斜着两道反光。底座正中一块小铭牌（字由 Godot 写）。"""
import os
from PIL import Image, ImageDraw
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W,H=62,34
im=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(im)
FACE=(196,214,232,70); TOP=(226,236,246,150); SIDE=(150,168,196,110); BASE=(150,146,172,255); BASE_D=(118,112,140,255); BASE_L=(178,174,198,255)
d.rectangle([0,0,W-1,H-6],fill=FACE)            # front face (translucent)
d.rectangle([0,0,W-1,2],fill=TOP)                # top face, lit
d.rectangle([W-4,3,W-1,H-6],fill=SIDE)           # right side, shaded
d.rectangle([0,3,1,H-6],fill=(214,226,240,110))  # left bevel, lit
for k in range(7):                               # two diagonal glints
    for (x0,w) in ((8,2),(16,1)):
        x=x0+k*2; y=4+k*3
        if y<H-7: d.rectangle([x,y,x+w-1,y+1],fill=(240,246,252,120))
d.rectangle([0,H-6,W-1,H-1],fill=BASE)           # base rim
d.rectangle([0,H-6,W-1,H-6],fill=BASE_L)
d.rectangle([0,H-2,W-1,H-1],fill=BASE_D)
d.rectangle([W//2-9,H-6,W//2+8,H-2],fill=(232,214,124,255))   # little plate (Godot writes 关注)
d.rectangle([W//2-9,H-2,W//2+8,H-2],fill=(206,184,98,255))
im.save(A+'/01_监控屏/monitor_follow_cover.png')
print('ok')
