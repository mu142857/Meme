"""08 小仪器 v4：按 K=2.2 原生重画（第二页用）。形状和 front_v3 里的一样，只是比例更大。无边缘。"""
import os, random
from PIL import Image, ImageDraw
HERE=os.path.dirname(os.path.abspath(__file__)); ART=os.path.dirname(HERE)
def new(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
class Pt:
    """draw with design coordinates multiplied by k (native redraw, not image scaling)"""
    def __init__(s,im,k=1.0): s.im=im; s.d=ImageDraw.Draw(im); s.k=k
    def b(s,x0,y0,x1,y1): k=s.k; return [round(x0*k),round(y0*k),round((x1+1)*k)-1,round((y1+1)*k)-1]
    def R(s,box,c,a=255): s.d.rectangle(s.b(*box),fill=c+(a,))
    def E(s,box,c): s.d.ellipse(s.b(*box),fill=c+(255,))
    def P(s,pts,c): s.d.polygon([(x*s.k,y*s.k) for x,y in pts],fill=c+(255,))
    def px(s,x,y,c): s.R((x,y,x,y),c)
    def L(s,pts,c,w=1): s.d.line([(x*s.k,y*s.k) for x,y in pts],fill=c+(255,),width=max(1,round(w*s.k)))
K=2.2; D8=ART+'/08_小仪器'; random.seed(81)
def tool(w,h): im=new(round(w*K),round(h*K)); return im,Pt(im,K)
SG=[(196,214,184),(176,198,166),(156,180,148),(136,160,130),(116,138,112)]
im,p=tool(30,20)
p.R((1,3,27,5),SG[0]); p.R((0,6,28,18),SG[2]); p.R((0,6,28,6),SG[1]); p.R((25,6,28,18),SG[3]); p.R((0,17,28,18),SG[3])
p.R((3,8,14,14),(224,226,214)); p.R((3,8,14,8),(206,208,196))
for k_ in range(5): p.px(4+k_*2,13,(160,150,140))
p.L([(8.5,13.5),(12.5,9.5)],(196,92,104),1)
p.R((17,9,22,11),SG[4]); p.R((17,13,22,14),SG[1])
p.R((16,0,24,3),(236,232,220)); p.R((16,0,24,0),(222,218,204))
for x in range(16,25): p.px(x,1+(1 if (x//2)%2 else 0),(196,92,104))
T={'tool_emotion_scanner':im}
CRc=[(240,234,218),(226,220,204),(210,204,188),(192,186,170)]
im,p=tool(24,20)
p.R((1,2,22,4),CRc[0]); p.R((0,5,23,18),CRc[1]); p.R((20,5,23,18),CRc[2]); p.R((0,16,23,18),CRc[2]); p.R((2,0,9,2),CRc[2])
p.E((5,7,16,18),(120,124,138)); p.E((7,9,14,16),(84,90,110)); p.E((9,11,12,14),(108,118,146)); p.px(9,10,(200,208,226))
p.R((18,7,21,8),(206,120,112)); p.R((18,9,21,10),(214,178,104)); p.R((18,11,21,12),(132,170,140)); p.R((1,18,22,19),CRc[3])
T['tool_polaroid_camera']=im
im,p=tool(16,24)
p.R((2,0,13,2),(172,168,176)); p.R((2,0,13,0),(196,192,200)); p.R((11,0,13,2),(150,146,156)); p.R((1,3,14,22),(190,200,206)); p.R((1,3,14,4),(170,180,190))
for y in range(12,22):
    for x in range(2,14):
        if y>12 or 4<x<11: p.px(x,y,(182,146,80) if y>19 else ((206,170,96) if (x+y*3)%5 else (230,200,128)))
p.R((3,5,3,18),(232,238,240)); p.R((4,5,4,9),(220,228,232)); p.R((13,5,14,22),(166,176,184))
T['tool_coin_jar']=im
YLc=[(236,214,140),(220,194,112),(200,172,92),(176,150,76),(150,126,64)]
im,p=tool(30,16)
p.P([(0,3),(23,2),(28,4),(28,10),(0,10)],YLc[1]); p.R((1,2,22,3),YLc[0]); p.R((0,8,27,9),YLc[3]); p.R((0,4,2,8),(120,116,124)); p.px(1,5,(170,166,176))
p.P([(15,9),(22,9),(25,15),(19,15)],YLc[2]); p.R((22,10,24,15),YLc[3]); p.R((14,9,16,12),(206,92,104)); p.R((18,4,24,7),(70,90,80)); p.R((19,5,23,6),(110,150,128))
T['tool_thermometer']=im
im,p=tool(26,12)
p.E((0,0,11,11),(176,170,176)); p.E((1,1,10,10),(196,212,222)); p.E((2,2,9,9),(214,226,234)); p.px(3,3,(246,250,252)); p.px(4,3,(236,242,246)); p.px(3,4,(236,242,246))
p.R((11,5,13,7),(176,170,176)); p.R((14,4,25,7),(150,108,92)); p.R((14,4,25,4),(176,132,112)); p.R((14,7,25,7),(124,88,76))
T['tool_magnifier']=im

for n,im in T.items(): im.save(D8+f'/{n}.png'); print(n, im.size)
