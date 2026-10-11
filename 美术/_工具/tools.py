"""08 小仪器（桌面右前方，按晚解锁）：情绪扫描仪、拍立得、硬币罐、测温枪、放大镜。无边缘：只用受光面。"""
import os, random, math
from PIL import Image, ImageDraw
ART=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D=ART+'/08_小仪器'
random.seed(81)
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
def R(d,box,c): d.rectangle(box,fill=c+(255,))
def E(d,box,c): d.ellipse(box,fill=c+(255,))
def Pg(d,pts,c): d.polygon(pts,fill=c+(255,))
OUT={}
# ---------- 情绪扫描仪 30x20: sage box, dial window with needle, paper strip with waveform ----------
SG=[(196,214,184),(176,198,166),(156,180,148),(136,160,130),(116,138,112)]
im=new(30,20); d=ImageDraw.Draw(im)
R(d,(1,3,27,5),SG[0])           # top face
R(d,(0,6,28,18),SG[2])          # front
R(d,(0,6,28,6),SG[1])           # front top bevel (light)
R(d,(25,6,28,18),SG[3])         # right end in shade
R(d,(0,17,28,18),SG[3])
R(d,(3,8,14,14),(224,226,214))  # gauge window (paper-white face)
R(d,(3,8,14,8),(206,208,196))   # top of window in shade
for k in range(5): im.putpixel((4+k*2,13),(160,150,140,255))    # ticks
d.line([(8,13),(12,9)],fill=(196,92,104,255))                    # needle (red)
R(d,(17,9,22,11),SG[4]); R(d,(17,13,22,14),SG[1])                # two buttons / slot
# paper strip coming out of the top slot and curling
R(d,(16,0,24,3),(236,232,220)); R(d,(16,0,24,0),(222,218,204))
for x in range(16,25): im.putpixel((x,1 + (1 if (x//2)%2 else 0)),(196,92,104,255))   # waveform on the strip
OUT['tool_emotion_scanner']=(im,(398,226))
# ---------- 拍立得 24x20: cream body, lens, colour stripe ----------
CR=[(240,234,218),(226,220,204),(210,204,188),(192,186,170)]
im=new(24,20); d=ImageDraw.Draw(im)
R(d,(1,2,22,4),CR[0]); R(d,(0,5,23,18),CR[1]); R(d,(20,5,23,18),CR[2]); R(d,(0,16,23,18),CR[2])
R(d,(2,0,9,2),CR[2])                                              # viewfinder hump
E(d,(5,7,16,18),(120,124,138)); E(d,(7,9,14,16),(78,84,104)); E(d,(9,11,12,14),(108,118,146))   # lens rings (dark, not black)
im.putpixel((9,10),(200,208,226,255)); im.putpixel((10,10),(170,180,206,255))                     # lens glint
R(d,(18,7,21,8),(206,120,112)); R(d,(18,9,21,10),(214,178,104)); R(d,(18,11,21,12),(132,170,140))  # stripe
R(d,(1,18,22,19),CR[3])                                           # print slot lip
OUT['tool_polaroid_camera']=(im,(432,224))
# ---------- 硬币罐 16x22: glass jar with coins, metal lid ----------
im=new(16,24); d=ImageDraw.Draw(im)
R(d,(2,0,13,2),(172,168,176)); R(d,(2,0,13,0),(196,192,200)); R(d,(11,0,13,2),(150,146,156))     # lid
R(d,(1,3,14,22),(190,200,206))                                     # glass (pale)
R(d,(1,3,14,4),(170,180,190))                                      # neck shadow
for y in range(12,22):                                             # coins pile (brass planes)
    for x in range(2,14):
        if y>12 or 4<x<11:
            c=(206,170,96) if (x+y*3)%5 else (230,200,128)
            if y>19: c=(182,146,80)
            im.putpixel((x,y),c+(255,))
R(d,(3,5,3,18),(232,238,240)); R(d,(4,5,4,9),(220,228,232))          # glass highlight streak
R(d,(13,5,14,22),(166,176,184))                                    # glass shade side
OUT['tool_coin_jar']=(im,(456,230))
# ---------- 测温枪 30x16: yellow IR gun lying, nose left ----------
YL=[(236,214,140),(220,194,112),(200,172,92),(176,150,76),(150,126,64)]
im=new(30,16); d=ImageDraw.Draw(im)
Pg(d,[(0,3),(23,2),(27,4),(27,9),(0,9)],YL[1])                      # barrel/body
R(d,(1,2,22,3),YL[0])                                              # top face light
R(d,(0,8,27,9),YL[3])                                              # underside shade
R(d,(0,4,2,8),(120,116,124))                                       # sensor nose (grey)
im.putpixel((1,5),(170,166,176,255))
Pg(d,[(15,9),(22,9),(25,15),(19,15)],YL[2])                         # handle
R(d,(22,10,24,15),YL[3])
R(d,(14,9,16,12),(206,92,104))                                     # trigger (red)
R(d,(18,4,24,7),(70,90,80)); R(d,(19,5,23,6),(110,150,128))         # tiny readout
OUT['tool_thermometer']=(im,(398,247))
# ---------- 放大镜 26x12: lens + wooden handle lying ----------
im=new(26,12); d=ImageDraw.Draw(im)
E(d,(0,0,11,11),(176,170,176)); E(d,(1,1,10,10),(196,212,222)); E(d,(2,2,9,9),(214,226,234))
im.putpixel((3,3),(246,250,252,255)); im.putpixel((4,3),(236,242,246,255)); im.putpixel((3,4),(236,242,246,255))
R(d,(11,5,13,7),(176,170,176))                                     # ferrule
R(d,(14,4,25,7),(150,108,92)); R(d,(14,4,25,4),(176,132,112)); R(d,(14,7,25,7),(124,88,76))   # handle
OUT['tool_magnifier']=(im,(430,254))
for n,(im,_) in OUT.items(): im.save(D+f'/{n}.png')
with open(D+'/_positions.txt','w') as f:
    for n,(im,xy) in OUT.items(): f.write(f'{n} {im.size[0]}x{im.size[1]} {xy}\n')
print('ok')
