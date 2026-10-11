"""只用最终素材文件拼预览。第一页：两台显示器占满屏幕。（第二页：仪器页，待排）"""
import os, json
from PIL import Image, ImageDraw, ImageFont
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT='/Users/jiamulin/Desktop/程序programs/小游戏/Linger/house-rules/Shared/PixelFont.ttf'
def L(rel): return Image.open(os.path.join(A,rel)).convert('RGBA')
def wall():
    s=Image.new('RGBA',(480,270),(58,50,66,255)); p=s.load()
    for y in range(270):
        for x in range(480):
            if (x*7+y*3)%23==0: p[x,y]=(62,54,71,255)
    return s
G=json.load(open(os.path.join(A,'_第一页坐标.json')))
s=L('10_墙/wall.png'); at=lambda rel,xy: s.alpha_composite(L(rel),tuple(xy))
k=G['pc_case']['pos']
for f in ['pc_case.png','pc_case_leds_on.png','pc_case_display_66.png']: at('04_主机/'+f,k)
c=G['cctv']; at('01_监控屏/monitor_screen_off.png',c['screen'][:2]); at('01_监控屏/monitor_frame.png',c['pos'])
at('01_监控屏/monitor_display_on.png',c['pos']); at('01_监控屏/monitor_lamps_on.png',c['pos'])
f=ImageFont.truetype(FONT,14); top=f.getbbox('未')[1]
m=Image.new('L',(480,270),0); dm=ImageDraw.Draw(m); dm.fontmode='1'
dx,dy,_,_=c['display_text']; dm.text((dx+2,dy-top),'未识别到人脸',font=f,fill=255)
s.paste(Image.new('RGBA',(480,270),(150,236,170,255)),(0,0),m)
a=G['archive']; at('02_档案电脑/_示例_列表页.png',a['screen'][:2]); at('02_档案电脑/archive_frame.png',a['pos']); at('02_档案电脑/archive_led_power_on.png',a['led_power'])
s.resize((1440,810),Image.NEAREST).convert('RGB').save(os.path.join(A,'预览_第一页_3x.png'))
s2=s.copy(); s2.alpha_composite(L('01_监控屏/monitor_seal_open.png'),tuple(c['pos']))
s2.crop((0,200,280,270)).resize((280*5,70*5),Image.NEAREST).convert('RGB').save(os.path.join(A,'预览_第一页_控制条_5x.png'))
print('ok')

# ======================= 第二页（仪器页） =======================
P2=json.load(open(os.path.join(A,'_第二页坐标.json')))
s=L('10_墙/wall_page2.png'); at=lambda rel,xy: s.alpha_composite(L(rel),tuple(xy))
s.alpha_composite(L('09_桌面/page2_cables_back.png'))
at('03_便利贴板/wall_junction_box.png',P2['junction_box'][:2])
cx,cy,cw,ch=P2['board_cork_big']; at('03_便利贴板/board_cork_big_shadow.png',(cx,cy)); at('03_便利贴板/board_cork_big.png',(cx,cy))
rx,ry,rw,rh=P2['board_clip_rail']; at('03_便利贴板/board_clip_rail_shadow.png',(rx,ry+4)); at('03_便利贴板/board_clip_rail.png',(rx,ry))
for i,x in enumerate(range(rx+26,rx+rw-20,58)):
    if i<3: at('03_便利贴板/prop_paper_slip.png',(x-19,ry+12))
    at('03_便利贴板/prop_bulldog_clip.png',(x-6,ry+7))
for f,xy in [('prop_sticky_yellow.png',(26,24)),('prop_pin_red.png',(39,22)),('prop_polaroid.png',(70,22)),('prop_pin_green.png',(81,20)),
             ('prop_sticky_pink.png',(112,28)),('prop_pin_blue.png',(125,26)),('prop_sticky_blue.png',(160,24)),('prop_pin_yellow.png',(173,22)),
             ('prop_polaroid.png',(30,68)),('prop_pin_blue.png',(41,66)),('prop_sticky_green.png',(76,72)),('prop_pin_red.png',(89,70)),
             ('prop_sticky_yellow.png',(124,66)),('prop_pin_green.png',(137,64)),('prop_polaroid.png',(170,70)),('prop_pin_red.png',(181,68))]: at('03_便利贴板/'+f,xy)
s.alpha_composite(L('03_便利贴板/cork_red_strings.png'))
for f,xy in [('prop_pin_red.png',(39,22)),('prop_pin_green.png',(81,20)),('prop_pin_blue.png',(125,26)),('prop_pin_yellow.png',(173,22)),('prop_pin_blue.png',(41,66)),('prop_pin_red.png',(89,70)),('prop_pin_green.png',(137,64)),('prop_pin_red.png',(181,68))]: at('03_便利贴板/'+f,xy)
px_,py_,_,_=P2['pegboard']; at('03_便利贴板/pegboard_shadow.png',(px_,py_)); at('03_便利贴板/pegboard.png',(px_,py_))
s.alpha_composite(L('03_便利贴板/pegboard_tool_shadows.png'))
s.alpha_composite(L('03_便利贴板/pegboard_hooks.png'))
at('08_小仪器/tool_thermometer.png',P2['tools']['tool_thermometer']); at('08_小仪器/tool_magnifier_hanging.png',P2['tools']['tool_magnifier_hanging'])
s.alpha_composite(L('03_便利贴板/pegboard_hooks_front.png'))
sx,sy,sw,shh=P2['wall_shelf']; at('03_便利贴板/wall_shelf_shadow.png',(sx,sy+2)); at('03_便利贴板/wall_shelf.png',(sx,sy))
for n in ('tool_emotion_scanner','tool_polaroid_camera','tool_coin_jar','tool_emotion_scanner_cable'): at('08_小仪器/'+n+'.png',P2['tools'][n])
s.alpha_composite(L('09_桌面/page2_cables_front.png'))
s.alpha_composite(L('09_桌面/page2_occlusion.png'))
at('07_传送抽屉/drawer_closed.png',P2['drawer']['pos'])
at('06_电话/phone_desk.png',P2['phone']['pos'])
s.resize((1440,810),Image.NEAREST).convert('RGB').save(os.path.join(A,'预览_第二页_3x.png'))
print('page2 ok')
