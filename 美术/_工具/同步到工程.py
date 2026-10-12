"""把最终美术同步进 Godot 工程（meme/meme/Art/），并按图层顺序生成两页的场景：
  Scenes/page_monitors.tscn     第一页：两台显示器
  Scenes/page_instruments.tscn  第二页：仪器
图层顺序和 预览全部.py 一样。美术改了以后：先跑完出图流程，再跑这个。
场景是生成的，别在编辑器里手改位置（改了下次会被覆盖）；要挪东西就改美术脚本里的坐标。
工程里的路径全用英文（网页导出更稳），对应关系见 DIRS。"""
import os, json, shutil
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRJ=os.path.join(os.path.dirname(A),'meme')
DIRS={'10_墙':'wall','01_监控屏':'cctv','02_档案电脑':'archive','04_主机':'pc','03_便利贴板':'boards',
      '06_电话':'phone','07_传送抽屉':'drawer','08_小仪器':'tools','09_桌面':'overlay','11_光':'light','12_监控画面':'feed','13_商店':'shop','14_成就':'achieve'}
SKIP=('预览','_示例','_旧','front_occlusion')
os.makedirs(PRJ+'/Art',exist_ok=True)
n=0
for src,dst in DIRS.items():
    os.makedirs(f'{PRJ}/Art/{dst}',exist_ok=True)
    for f in sorted(os.listdir(f'{A}/{src}')):
        if f.endswith('.png') and not f.startswith(SKIP):
            s,d=f'{A}/{src}/{f}',f'{PRJ}/Art/{dst}/{f}'
            if not os.path.exists(d) or open(s,'rb').read()!=open(d,'rb').read(): shutil.copyfile(s,d); n+=1
for f in ('_第一页坐标.json','_第二页坐标.json'):
    shutil.copyfile(f'{A}/{f}',f'{PRJ}/Art/'+('page1.json' if '一' in f else 'page2.json'))

class Scene:
    def __init__(s,root,script=None):
        s.res=[]; s.nodes=[]; s.ids={}
        s.nodes.append(f'[node name="{root}" type="Node2D"]'+(f'\nscript = ExtResource("{s.ext("Script",script)}")' if script else ''))
    def ext(s,typ,path):
        if path not in s.ids:
            s.ids[path]=str(len(s.ids)+1); s.res.append(f'[ext_resource type="{typ}" path="{path}" id="{s.ids[path]}"]')
        return s.ids[path]
    def group(s,name,parent='.'):
        s.nodes.append(f'[node name="{name}" type="Node2D" parent="{parent}"]'); return name if parent=='.' else parent+'/'+name
    def sprite(s,name,rel,xy=(0,0),parent='.',visible=True):
        folder,f=rel.split('/'); tid=s.ext('Texture2D',f'res://Art/{DIRS[folder]}/{f}')
        s.nodes.append(f'[node name="{name}" type="Sprite2D" parent="{parent}"]\n'+('visible = false\n' if not visible else '')+
                       f'position = Vector2({xy[0]}, {xy[1]})\ntexture = ExtResource("{tid}")\ncentered = false')
    def label(s,name,text,rect,color,parent='.'):
        fid=s.ext('FontFile','res://Shared/PixelFont.ttf'); x,y,w,h=rect
        s.nodes.append(f'[node name="{name}" type="Label" parent="{parent}"]\noffset_left = {x}\noffset_top = {y}\noffset_right = {x+w}\noffset_bottom = {y+h}\n'
                       f'mouse_filter = 2\ntheme_override_colors/font_color = Color({color[0]/255:.3f}, {color[1]/255:.3f}, {color[2]/255:.3f}, 1)\n'
                       f'theme_override_fonts/font = ExtResource("{fid}")\ntheme_override_font_sizes/font_size = 14\ntext = "{text}"')
    def save(s,path):
        open(path,'w').write(f'[gd_scene format=3]\n\n'+'\n'.join(s.res)+'\n\n'+'\n\n'.join(s.nodes)+'\n')

# ---------------- 第一页 ----------------
G=json.load(open(A+'/_第一页坐标.json'))
S=Scene('PageMonitors','res://Scenes/page_monitors.gd')
S.sprite('Wall','10_墙/wall.png')
k=G['pc_case']['pos']; pc=S.group('PC')
S.sprite('Case','04_主机/pc_case.png',k,pc); S.sprite('Leds','04_主机/pc_case_leds_on.png',k,pc); S.sprite('Display','04_主机/pc_case_display_66.png',k,pc)
c=G['cctv']; cc=S.group('CCTV')
S.sprite('ScreenOff','01_监控屏/monitor_screen_off.png',c['screen'][:2],cc)
S.sprite('Frame','01_监控屏/monitor_frame.png',c['pos'],cc)
for nm,f,vis in [('ArchiveDown','monitor_archive_down',False),('SealOpen','monitor_seal_open',False),('SealDown','monitor_seal_down',False),
                 ('PttDown','monitor_ptt_down',False),('DisplayOn','monitor_display_on',True),('LampsOn','monitor_lamps_on',True)]:
    S.sprite(nm,f'01_监控屏/{f}.png',c['pos'],cc,vis)
dx,dy,dw,dh=c['display_text']; S.label('Readout','未识别到人脸',(dx+2,dy-2,dw,dh+6),(150,236,170),cc)
a=G['archive']; ar=S.group('Archive')
S.sprite('Screen','02_档案电脑/archive_ui_list.png',a['screen'][:2],ar)
S.sprite('Frame','02_档案电脑/archive_frame.png',a['pos'],ar)
S.sprite('LedPower','02_档案电脑/archive_led_power_on.png',a['led_power'],ar); S.sprite('LedDisk','02_档案电脑/archive_led_disk_on.png',a['led_disk'],ar,False)
S.save(PRJ+'/Scenes/page_monitors.tscn')

# ---------------- 第二页 ----------------
P2=json.load(open(A+'/_第二页坐标.json'))
S=Scene('PageInstruments','res://Scenes/page_instruments.gd')
S.sprite('Wall','10_墙/wall_page2.png'); S.sprite('CablesBack','09_桌面/page2_cables_back.png')
S.sprite('JunctionBox','03_便利贴板/wall_junction_box.png',P2['junction_box'][:2])
cx,cy,cw,ch=P2['board_cork_big']; g=S.group('Cork')
S.sprite('Shadow','03_便利贴板/board_cork_big_shadow.png',(cx,cy),g); S.sprite('Board','03_便利贴板/board_cork_big.png',(cx,cy),g)
NOTES=[('prop_sticky_yellow',(26,24)),('prop_polaroid',(70,22)),('prop_sticky_pink',(112,28)),('prop_sticky_blue',(160,24)),
       ('prop_polaroid',(30,68)),('prop_sticky_green',(76,72)),('prop_sticky_yellow',(124,66)),('prop_polaroid',(170,70))]
PINS=[('prop_pin_red',(39,22)),('prop_pin_green',(81,20)),('prop_pin_blue',(125,26)),('prop_pin_yellow',(173,22)),
      ('prop_pin_blue',(41,66)),('prop_pin_red',(89,70)),('prop_pin_green',(137,64)),('prop_pin_red',(181,68))]
for i,(f,xy) in enumerate(NOTES): S.sprite(f'Note{i+1}',f'03_便利贴板/{f}.png',xy,g)
S.sprite('RedStrings','03_便利贴板/cork_red_strings.png',(0,0),g)
for i,(f,xy) in enumerate(PINS): S.sprite(f'Pin{i+1}',f'03_便利贴板/{f}.png',xy,g)
rx,ry,rw,rh=P2['board_clip_rail']; g=S.group('Rail')
S.sprite('Shadow','03_便利贴板/board_clip_rail_shadow.png',(rx,ry+4),g); S.sprite('Board','03_便利贴板/board_clip_rail.png',(rx,ry),g)
for i,x in enumerate(range(rx+26,rx+rw-20,58)):
    if i<3: S.sprite(f'Slip{i+1}','03_便利贴板/prop_paper_slip.png',(x-19,ry+12),g)
    elif i==3: S.sprite('UnitChart','03_便利贴板/prop_unit_chart.png',(x-19,ry+12),g)   # 分区对照表，点开看大图
    S.sprite(f'Clip{i+1}','03_便利贴板/prop_bulldog_clip.png',(x-6,ry+7),g)
px,py,_,_=P2['pegboard']; g=S.group('Pegboard'); T=P2['tools']
S.sprite('Shadow','03_便利贴板/pegboard_shadow.png',(px,py),g); S.sprite('Board','03_便利贴板/pegboard.png',(px,py),g)
S.sprite('ToolShadows','03_便利贴板/pegboard_tool_shadows.png',(0,0),g); S.sprite('Hooks','03_便利贴板/pegboard_hooks.png',(0,0),g)
S.sprite('Thermometer','08_小仪器/tool_thermometer.png',T['tool_thermometer'],g); S.sprite('Magnifier','08_小仪器/tool_magnifier_hanging.png',T['tool_magnifier_hanging'],g)
S.sprite('HooksFront','03_便利贴板/pegboard_hooks_front.png',(0,0),g)
sx,sy,_,_=P2['wall_shelf']; g=S.group('Shelf')
S.sprite('Shadow','03_便利贴板/wall_shelf_shadow.png',(sx,sy+2),g); S.sprite('Board','03_便利贴板/wall_shelf.png',(sx,sy),g)
for nm,f in [('Scanner','tool_emotion_scanner'),('Camera','tool_polaroid_camera'),('CoinJar','tool_coin_jar'),('ScannerCable','tool_emotion_scanner_cable')]:
    S.sprite(nm,f'08_小仪器/{f}.png',T[f],g)
S.sprite('CablesFront','09_桌面/page2_cables_front.png'); S.sprite('Occlusion','09_桌面/page2_occlusion.png')
g=S.group('Drawer'); dp=P2['drawer']['pos']
S.sprite('Closed','07_传送抽屉/drawer_closed.png',dp,g); S.sprite('LampOn','07_传送抽屉/drawer_lamp_on.png',dp,g,False)
S.sprite('Phone','06_电话/phone_desk.png',P2['phone']['pos'])
S.save(PRJ+'/Scenes/page_instruments.tscn')
print(f'同步了 {n} 个文件，场景已生成')
