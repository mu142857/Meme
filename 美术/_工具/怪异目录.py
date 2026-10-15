"""怪异目录：生成 meme/Data/anomalies.json —— 假货身上可能出现的每一种「怪异」。
一条怪异 = 改哪里（画面 fx / 动作 act / 声音 audio / 问话 talk / 读数 read / 申请单 form / 单元 unit）
         + 怎么查出来（check）+ 最早第几晚出现（night）+ 互斥组（group，同组一个假货最多一个）+ 需要什么（needs）。
数值写成 {"r": [最小, 最大]} 的，生成来访者时在范围里随机取；颜色是 [r, g, b, a]。
全部是在原来的图、声音、文字上实时改，不生成新的角色图（游戏不会变大）。
改外貌的（fx、冒牌、换细节）所有梗都能用（作者 2026-10-12 定：梗角色都可以改）；needs 里的 colorful 是
颜色类要原图有颜色才看得出来（14 酱是黑白的，roster 标了 mono）。
声音类只给声音有代表性的梗用（作者 2026-10-11 定：牛来、牛妈妈、胆子真是肥嘟嘟的），
那几个梗在 roster.json 里标了 "voice_tells": true；needs 里的 "voice" 就是要这个标记。
跑法：python3 怪异目录.py   （改完这里重跑，再在 Godot 里看效果）
2026-10-12 发布前复查：去掉了暗红色的眼泪和污渍（看着像血，Toy 手册和 CLAUDE.md 不要血腥）；
镜像、对称类都要 asym（牛来左右对称，镜像了看不出）；「把亲友说成别的关系」要档案里写了关系（friend_rel）。"""
import json, os, itertools
HERE=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(os.path.dirname(os.path.dirname(HERE)),'meme','Data','anomalies.json')

A=[]
def add(id,name,cat,check,group,fx=None,act=None,audio=None,talk=None,read=None,form=None,unit=None,needs=(),night=1,weight=1.0,temp=None,emo=None,call=None):
    e=dict(id=id,name=name,cat=cat,check=check,group=group,needs=list(needs),night=night,weight=weight)
    for k,v in (('fx',fx),('act',act),('audio',audio),('talk',talk),('read',read),('form',form),('unit',unit),('temp',temp),('emo',emo),('call',call)):
        if v is not None: e[k]=v
    assert id not in {x['id'] for x in A}, id
    A.append(e)
R=lambda a,b:{'r':[a,b]}
PHOTO='对照档案照片'
RULE='对照馆规（软木板上）'
VOICE='对照档案里的声音样本'

COLORS={'红':[1,0.12,0.08,1],'绿':[0.2,1,0.35,1],'蓝':[0.25,0.45,1,1],'白':[1,1,0.96,1],'黄':[1,0.9,0.15,1],
        '紫':[0.75,0.25,1,1],'橙':[1,0.55,0.1,1],'青':[0.2,0.95,0.95,1],'粉':[1,0.45,0.7,1]}
DARKS={'黑':[0.05,0.04,0.06,1],'蓝黑':[0.06,0.08,0.2,1],'墨绿':[0.06,0.2,0.08,1],
       ' 紫黑':[0.2,0.05,0.22,1],'褐':[0.28,0.16,0.08,1],'灰白':[0.75,0.75,0.72,1]}

# ---------------- 眼睛 ----------------
for i,(cn,col) in enumerate(COLORS.items()):
    add(f'eye_glow_{i}',f'眼睛在发{cn}光','眼睛',PHOTO,'eye_color',fx={'eye_glow':R(0.8,1.0),'eye_color':col},needs=['eyes'],night=1 if cn in '红绿白' else 2)
    add(f'eye_pulse_{i}',f'眼睛一闪一闪地发{cn}光','眼睛',PHOTO,'eye_color',fx={'eye_glow':1.0,'eye_color':col,'pulse':R(0.3,0.5)},needs=['eyes'],night=2,weight=0.5)
add('eye_hollow','眼睛是两个黑洞','眼睛',PHOTO,'eye_color',fx={'eye_hollow':1.0},needs=['eyes'])
add('eye_white','眼睛全白，没有瞳孔','眼睛',PHOTO,'eye_color',fx={'eye_white':1.0},needs=['eyes'])
for cn,col in [('黑',[0.05,0.03,0.06,1]),('蓝',[0.15,0.25,0.7,1]),('白',[0.95,0.95,0.92,1])]:
    add(f'eye_tears_{cn}',f'眼睛下面淌着{cn}色的东西','眼睛',PHOTO,'eye_tears',fx={'eye_tears':R(0.5,1.0),'tears_color':col},needs=['eyes'])
add('eye_big','眼睛比档案里大很多','眼睛',PHOTO,'eye_size',fx={'eye_big':R(0.75,0.9)},needs=['eyes'])
add('eye_big_s','眼睛比档案里大一点','眼睛',PHOTO,'eye_size',fx={'eye_big':R(0.4,0.55)},needs=['eyes'],night=3)
add('eye_small','眼睛缩成了小点','眼睛',PHOTO,'eye_size',fx={'eye_small':R(0.6,0.8)},needs=['eyes'])
add('eye_small_s','眼睛比档案里小一点','眼睛',PHOTO,'eye_size',fx={'eye_small':R(0.3,0.45)},needs=['eyes'],night=3)
for cn,v in [('往上挪了',[0,-0.1]),('往下挪了',[0,0.1]),('往左挪了',[-0.1,0]),('往右挪了',[0.1,0]),('歪到一边',[0.08,-0.07])]:
    add(f'eye_shift_{cn}',f'眼睛{cn}','眼睛',PHOTO,'eye_pos',fx={'eye_shift':v},needs=['eyes2'],night=2)
add('eye_one','只剩一只眼','眼睛',PHOTO,'eye_count',fx={'eye_one':1.0},needs=['eyes2'])
for cn,rel in [('额头上','forehead'),('脸颊上','cheek'),('下巴上','chin'),('头顶上','crown')]:
    add(f'eye_extra_{rel}',f'{cn}多了一只眼','眼睛',PHOTO,'eye_count',fx={'eye_extra':{'rel':rel}},needs=['eyes'])
add('eye_spin','眼睛里的东西在转','眼睛',PHOTO,'eye_size',fx={'eye_spin':R(0.6,1.0)},needs=['eyes'],night=2)

# ---------------- 嘴 ----------------
# 2026-10-12 逐个截图看过：「嘴不见 / 拉宽 / 多一张 / 挪到额头」在照片类梗上是一块生硬的方块补丁，看着假，去掉了。
# 要改嘴就做成招牌特征（梗_特征.py，比如奶龙大笑没有嘴、琵琶曲咧到耳朵），一张张手工改。
add('mouth_dark','嘴里黑洞洞的','嘴',PHOTO,'mouth',fx={'mouth_dark':1.0},needs=['mouth'])

# ---------------- 颜色 ----------------
for i,(cn,lo,hi,n) in enumerate([('偏了一大截',0.25,0.4,1),('偏了不少',0.14,0.22,2),('有点偏',0.07,0.11,4)]):
    for sgn,s in ((1,'冷'),(-1,'暖')):
        add(f'hue_{i}_{s}',f'颜色{cn}（偏{s}）','颜色',PHOTO,'color',fx={'hue_shift':R(lo*sgn,hi*sgn) if sgn>0 else R(hi*sgn,lo*sgn)},needs=['colorful'],night=n)
add('gray','褪成了黑白','颜色',PHOTO,'color',fx={'gray':1.0},needs=['colorful'])
add('gray_s','颜色发灰','颜色',PHOTO,'color',fx={'gray':R(0.5,0.65)},needs=['colorful'],night=3)
add('saturate','颜色鲜艳得刺眼','颜色',PHOTO,'color',fx={'saturate':R(0.8,1.0)},needs=['colorful'])
add('invert','反色了','颜色',PHOTO,'color',fx={'invert':1.0})
add('posterize','颜色一块一块的，像劣质压缩','颜色',PHOTO,'quality',fx={'posterize':R(0.7,0.9)},night=2)
add('channel_swap','红绿蓝互换了','颜色',PHOTO,'color',fx={'channel_swap':1.0},needs=['colorful'])
for cn,col in [('红',[1,0.35,0.3,1]),('绿',[0.4,1,0.45,1]),('蓝',[0.4,0.55,1,1]),('紫',[0.8,0.45,1,1]),('黄',[1,0.95,0.4,1])]:
    add(f'tint_{cn}',f'整个人泛着{cn}色','颜色',PHOTO,'color',fx={'tint':col[:3]+[0.0],'tint_a':R(0.55,0.75)},night=1 if cn in '红绿' else 2)
add('pale','惨白，没有颜色','颜色',PHOTO,'color',fx={'pale':R(0.8,1.0)})
add('dark','整个人发黑','颜色',PHOTO,'color',fx={'dark':R(0.55,0.7)})

# ---------------- 形状 ----------------
add('mirror','左右反着站（整个人镜像）','动作',PHOTO,'symmetry',act={'mirror':True},needs=['asym'])
add('sym_l','左右完全对称（左半边复制到右边）','形状',PHOTO,'symmetry',fx={'symmetric':1.0},needs=['asym'])
add('sym_r','左右完全对称（右半边复制到左边）','形状',PHOTO,'symmetry',fx={'symmetric':2.0},needs=['asym'])
add('upside','整个人倒立着','动作',RULE,'flip',act={'upside':True})
# 2026-10-12：着色器里拉伸会把图的边切出一条平线、或者重复出半截身子（梗图都是贴着边裁的），
# 「头变大」去掉了；拉长 / 压扁改成整张图按比例拉（cctv_feed 的 sx / sy），脚还踩在原地。
add('warp_long','身子被拉长了','形状',PHOTO,'warp',act={'sx':R(0.8,0.88),'sy':R(1.3,1.42)})
add('warp_long_s','身子比档案里长一点','形状',PHOTO,'warp',act={'sx':R(0.93,0.96),'sy':R(1.1,1.14)},night=3)
add('squash','身子被压扁了','形状',PHOTO,'warp',act={'sx':R(1.2,1.3),'sy':R(0.62,0.7)})
add('twist','身子拧成了麻花','形状',PHOTO,'warp',fx={'twist':R(0.8,1.2)},night=2)
for cn,v in (('左',0.12),('右',-0.12)):
    add(f'lean_{cn}',f'整个人往{cn}歪着','形状',PHOTO,'warp',fx={'lean':R(v*0.8,v) if v>0 else R(v,v*0.8)},night=2)
add('wave','身子像水一样晃','形状',RULE,'distort',fx={'wave':R(0.8,1.0)})
add('wave_s','身子在轻轻晃','形状',RULE,'distort',fx={'wave':R(0.35,0.5)},night=3)
add('melt','下半截在往下化','形状',PHOTO,'distort',fx={'melt':R(0.7,1.0)})
add('melt_s','下半截有点化开','形状',PHOTO,'distort',fx={'melt':R(0.35,0.5)},night=3)
add('slices','身上一条条横着错开','形状',PHOTO,'distort',fx={'slices':R(0.7,1.0)})
add('slices_s','身上有几条错开的缝','形状',PHOTO,'distort',fx={'slices':R(0.3,0.45)},night=3)
add('pixelate','身体是马赛克','形状',PHOTO,'quality',fx={'pixelate':R(0.6,0.8)})
add('pixelate_s','身体有点马赛克','形状',PHOTO,'quality',fx={'pixelate':R(0.3,0.42)},night=3)
add('blur','身体糊了，背景却很清楚','形状',PHOTO,'quality',fx={'blur':R(0.6,1.0)},night=2)

# ---------------- 表面 ----------------
for (cn,col),(sn,sc) in itertools.product(DARKS.items(),[('大块',7.0),('碎点',16.0)]):
    cn=cn.strip()
    add(f'stain_{cn}_{sn}',f'身上有{sn}{cn}色污渍','表面',PHOTO,'stain',fx={'stain':R(0.6,1.0),'stain_color':col,'stain_scale':sc},night=1 if sn=='大块' else 2)
for cn,col in [('黑',[0.08,0.07,0.1,1]),('白',[0.92,0.92,0.9,1]),('红',[0.6,0.08,0.1,1]),('蓝',[0.15,0.25,0.65,1])]:
    add(f'stripes_{cn}',f'身上多了{cn}色条纹','表面',PHOTO,'pattern',fx={'stripes':R(0.7,1.0),'stripe_color':col})
    add(f'spots_{cn}',f'身上多了{cn}色圆点','表面',PHOTO,'pattern',fx={'spots':R(0.8,1.0),'spot_color':col})
add('cracks','身上全是裂纹','表面',PHOTO,'pattern',fx={'cracks':R(0.8,1.0)})
add('holes','身上有洞，能看见后面的走廊','表面',PHOTO,'see',fx={'holes':R(0.7,1.0)})
add('holes_s','身上有几个小洞','表面',PHOTO,'see',fx={'holes':R(0.3,0.45)},night=3)
add('fade','半透明，能看见后面','表面',RULE,'see',fx={'fade':R(0.7,0.9)})
add('fade_s','有点透明','表面',RULE,'see',fx={'fade':R(0.35,0.45)},night=3)
for cn,v in [('左边',[0.16,0]),('右边',[-0.16,0]),('上面',[0,0.1])]:
    add(f'ghost_{cn}',f'{cn}多了一个重影','表面',RULE,'see',fx={'ghost':R(0.9,1.0),'ghost_offset':v})
for cn,col in [('红',[0.95,0.2,0.2,1]),('白',[0.95,0.95,0.95,1]),('绿',[0.3,1,0.4,1]),('紫',[0.75,0.3,1,1])]:
    add(f'outline_{cn}',f'身体边缘发{cn}光','表面',RULE,'outline',fx={'outline':R(0.8,1.0),'outline_color':col})
add('static_skin','身上是雪花点','表面',PHOTO,'pattern',fx={'static_skin':R(0.6,0.9)})
add('scan_skin','身上有自己的扫描线，像屏幕里的屏幕','表面',RULE,'pattern',fx={'scan_skin':R(0.7,1.0)},night=2)
add('pulse','身上一明一暗地闪','表面',RULE,'outline',fx={'pulse':R(0.7,1.0)})

# ---------------- 动作（监控画面里的表现） ----------------
add('no_shadow','脚下没有影子','动作',RULE,'shadow',act={'no_shadow':True},needs=['stands'])
add('shadow_side','影子歪到了一边','动作',RULE,'shadow',act={'shadow_dx':{'r':[42,56]}},needs=['stands'])
add('two_shadows','脚下有两个影子','动作',RULE,'shadow',act={'two_shadows':True},needs=['stands'])
add('hover','脚离开了地面，飘着','动作',RULE,'height',act={'hover':{'r':[22,32]}},needs=['stands'])
add('hover_s','脚好像没踩到地','动作',RULE,'height',act={'hover':{'r':[9,13]}},needs=['stands'],night=3)
add('sink','下半截陷进了地里','动作',RULE,'height',act={'sink':{'r':[18,28]}},needs=['stands'])
add('shake','一直在发抖','动作',RULE,'motion',act={'shake':{'r':[2.0,3.0]}})
add('shake_s','有点发抖','动作',RULE,'motion',act={'shake':{'r':[0.8,1.2]}},night=3)
add('sway','整个人左右摇','动作',RULE,'motion',act={'sway':{'r':[0.08,0.12]}})
add('tilt_l','整个人斜着站','动作',RULE,'motion',act={'tilt':{'r':[-0.16,-0.1]}})
add('tilt_r','整个人斜着站（另一边）','动作',RULE,'motion',act={'tilt':{'r':[0.1,0.16]}})
# no_breath（不呼吸）删了：真身的呼吸只有 1% 的起伏，监控里根本看不出停没停（作者 2026-10-12）
add('fast_breath','喘得很快','动作',RULE,'breath',act={'breath':{'r':[4.5,6.0]}})
add('flicker','时不时消失一下','动作',RULE,'flicker',act={'flicker':{'r':[0.06,0.1]}})
add('flicker_s','偶尔闪一下','动作',RULE,'flicker',act={'flicker':{'r':[0.015,0.025]}},night=3)
add('teleport','一会儿在这一会儿在那，瞬移','动作',RULE,'flicker',act={'teleport':True})
add('turn_talk','一说话就转过身去','动作',PHOTO,'motion',act={'turn_talk':True},needs=['asym'])
add('scale_pulse','身子一胀一缩','动作',RULE,'breath',act={'scale_pulse':{'r':[0.05,0.08]}})
add('frozen_loop','本该一直动，现在一动不动','动作',RULE,'breath',act={'frozen':True},needs=['loop'])
add('loop_fast','动作快得不正常','动作',RULE,'breath',act={'loop_speed':{'r':[2.2,3.0]}},needs=['loop'])
add('creep','一直在慢慢往前凑','动作',RULE,'height',act={'creep':True},needs=['stands'],night=2)

# ---------------- 声音 ----------------
add('pitch_hi','声音尖得不对','声音',VOICE,'pitch',audio={'pitch':R(1.3,1.45)},needs=['voice'])
add('pitch_hi_s','声音比样本尖一点','声音',VOICE,'pitch',audio={'pitch':R(1.12,1.18)},needs=['voice'],night=3)
add('pitch_lo','声音闷得发沉','声音',VOICE,'pitch',audio={'pitch':R(0.68,0.78)},needs=['voice'])
add('pitch_lo_s','声音比样本低一点','声音',VOICE,'pitch',audio={'pitch':R(0.86,0.9)},needs=['voice'],night=3)
add('echo','声音有回声','声音',VOICE,'voice_fx',audio={'fx':'echo'},needs=['voice'])
add('reverb','声音像在空房间里','声音',VOICE,'voice_fx',audio={'fx':'reverb'},needs=['voice'],night=2)
add('distort','声音破了，沙沙的','声音',VOICE,'voice_fx',audio={'fx':'distort'},needs=['voice'])
add('muffled','声音像隔着墙','声音',VOICE,'voice_fx',audio={'fx':'lowpass'},needs=['voice'])
add('phone','声音像从电话里出来的','声音',VOICE,'voice_fx',audio={'fx':'bandpass'},needs=['voice'],night=2)
add('double','有两个声音叠在一起','声音',VOICE,'voice_fx',audio={'double':True},needs=['voice'])
add('stutter','声音一卡一卡地重复','声音',VOICE,'voice_time',audio={'stutter':True},needs=['voice'])
add('late','嘴动了半天才出声','声音',VOICE,'voice_time',audio={'late':{'r':[1.0,1.6]}},needs=['voice'],night=2)
add('cut','声音说到一半断了','声音',VOICE,'voice_time',audio={'cut':True},needs=['voice'])
add('silent','该出声的时候没声音','声音',VOICE,'voice_swap',audio={'silent':True},needs=['voice'],night=2)
add('voice_other','声音是别的梗的','声音',VOICE,'voice_swap',audio={'other':True},needs=['voice'])
add('voice_fake','声音是冒牌货的','声音',VOICE,'voice_swap',audio={'fake':True},needs=['fake_voice'],weight=2.0)

# ---------------- 问话 ----------------
Q_NAME='报上名来。'; Q_QUOTE='报上名来。'; Q_DATE='你是哪年哪月火的？'; Q_FROM='你从哪来？'; Q_UNIT='你要去哪？'   # 名字和代表台词合并成一个问题了（2026-10-11）
add('talk_name_other','报的名字是别的梗','问话','对照档案名字','talk_name',talk={'op':'name_other'},needs=['q:'+Q_NAME])
add('talk_name_typo','报的名字错了一个字','问话','对照档案名字','talk_name',talk={'op':'name_typo'},needs=['q:'+Q_NAME],night=2)
add('talk_quote_other','报名时说的是别的梗的台词','问话','对照档案口头禅','talk_name',talk={'op':'quote_other'},needs=['q:'+Q_QUOTE])
add('talk_date','走红时间答错了','问话','对照档案走红时间','talk_date',talk={'op':'date'},needs=['q:'+Q_DATE])
add('talk_date_s','走红时间差了一点','问话','对照档案走红时间','talk_date',talk={'op':'date_near'},needs=['q:'+Q_DATE],night=3)
add('talk_from_other','说的来历是别的梗的','问话','对照档案备注','talk_from',talk={'op':'from_other'},needs=['q:'+Q_FROM])
add('talk_echo','问什么就重复什么','问话',RULE,'talk_style',talk={'op':'echo'})
add('talk_service','一股客服腔','问话','对照档案口头禅','talk_style',talk={'op':'service'})
add('talk_reverse','话是倒着说的','问话',RULE,'talk_style',talk={'op':'reverse'})
add('talk_real','每句都要加一句「我是真的」','问话',RULE,'talk_style',talk={'op':'insist'})
add('talk_dots','问什么都只回「……」','问话',RULE,'talk_style',talk={'op':'dots'},night=2)
add('talk_fast','话一下子全冒出来，不像在说','问话',RULE,'talk_speed',talk={'speed':0.0})
add('talk_slow','每个字都隔很久','问话',RULE,'talk_speed',talk={'speed':0.22},night=2)
add('talk_pause','问完要愣很久才答','问话',RULE,'talk_speed',talk={'pause':{'r':[3.0,4.0]}},night=2)
add('talk_shuffle','答的不是你问的那句','问话',RULE,'talk_style',talk={'op':'shuffle'})
add('talk_unit','说要去的单元不对','问话','对照档案类型对应的单元','unit',unit='answer',needs=['q:'+Q_UNIT])

# ---------------- 读数 ----------------
add('read_kind','识别类型和档案对不上','读数','对照档案类型','read_kind',read={'kind':True})
add('read_flash','读数闪过一下「识别到人脸」','读数',RULE,'read_extra',read={'flash':True},night=2)
add('read_stuck','读数一直卡在「识别中」','读数',RULE,'read_extra',read={'stuck':True})
add('read_garble','识别类型是乱码','读数',RULE,'read_kind',read={'garble':True})
add('read_double','识别类型在两个之间来回跳','读数',RULE,'read_kind',read={'double':True},night=2)

# ---------------- 申请单 ----------------
add('form_name_typo','申请单上名字错了一个字','申请单','对照档案名字','form_name',form={'op':'name_typo'},night=2)
add('form_name_other','申请单上写的是别的梗的名字','申请单','对照档案名字','form_name',form={'op':'name_other'})
add('form_date','申请单上走红时间不对','申请单','对照档案走红时间','form_date',form={'op':'date'})
add('form_date_s','申请单上走红时间差了一点（一个月或一年）','申请单','对照档案走红时间','form_date',form={'op':'date_near'},night=3)
# 附条（作者 2026-10-13：真身也会带附条写明「看着不对」的理由，见 Shared/visitor_gen.gd 的 EXCUSES；这两条是假货的附条作假）
add('form_fix_wrong','附条更正了走红时间，可更正后的还是和档案对不上','申请单','对照档案走红时间','form_date',form={'op':'fix_wrong'},needs=['num_date'],night=18)
add('form_kind','申请单上类型不对','申请单','对照档案类型','form_kind',form={'op':'kind'})
add('form_unit','申请单上前往单元不对','申请单','对照档案类型对应的单元','unit',unit='form')
add('form_photo_mirror','申请单照片左右反了','申请单',PHOTO,'form_photo',form={'op':'photo_mirror'},needs=['asym'],night=2)
add('form_photo_hue','申请单照片颜色不对','申请单',PHOTO,'form_photo',form={'op':'photo_hue'},needs=['colorful'])
add('form_photo_none','申请单上没贴照片','申请单','对照馆规（软木板上）','form_photo',form={'op':'photo_none'})
add('form_photo_other','申请单照片是别的梗','申请单',PHOTO,'form_photo',form={'op':'photo_other'})
add('form_from_other','申请单上来历写的是别的梗的','申请单','对照档案备注','form_from',form={'op':'from_other'})

# ---------------- 单元 ----------------
add('wrong_unit','走错了单元（监控里是别的单元的走廊）','单元','对照档案类型对应的单元','unit',unit='walk')

# ---------------- 冒牌货（有现成的冒牌图时） ----------------
add('fake_pose','长得不对，是冒牌货','冒牌',PHOTO,'pose',act={'fake_pose':True},needs=['fake_pose'],weight=2.0)
# 身上的细节换了（roster 里的 swaps：换好的整套图，比如 14 酱的十字架项链换成骷髅头）。具体换了什么写在 swaps 的 name 里
add('detail_swap','身上的东西和档案照片不一样','冒牌',PHOTO,'swap',act={'swap':'obvious'},needs=['swap'],weight=2.0)
add('detail_swap_s','身上少了点东西','冒牌',PHOTO,'swap',act={'swap':'subtle'},needs=['swap_s'],night=3)


# ================= 第二批：不改画的怪异（问话、申请单、读数、单元、动作、监控） =================
# ---- 问话：名字 ----
add('talk_name_half','名字只报了一半','问话','对照档案名字','talk_name',talk={'op':'name_half'},needs=['q:'+Q_NAME],night=2)
add('talk_name_suffix','名字后面多了个「二号」','问话','对照档案名字','talk_name',talk={'op':'name_suffix'},needs=['q:'+Q_NAME])
add('talk_name_rev','名字是倒着报的','问话','对照档案名字','talk_name',talk={'op':'name_reverse'},needs=['q:'+Q_NAME])
add('talk_name_dunno','连自己叫什么都说不上来','问话','对照档案名字','talk_name',talk={'op':'name_dunno'},needs=['q:'+Q_NAME])
# ---- 问话：代表台词 ----
add('talk_quote_typo','报名时台词错了一个字','问话','对照档案口头禅','talk_name',talk={'op':'quote_typo'},needs=['q:'+Q_QUOTE,'spoken_quote'],night=2)
add('talk_quote_half','报名只说了一半','问话','对照档案口头禅','talk_name',talk={'op':'quote_half'},needs=['q:'+Q_QUOTE,'spoken_quote'],night=2)
add('talk_quote_twice','报名的话说了两遍还加了句「对吧」','问话','对照档案口头禅','talk_name',talk={'op':'quote_twice'},needs=['q:'+Q_QUOTE,'spoken_quote'])
add('talk_quote_explain','报完名还解释了一番','问话','对照档案口头禅','talk_name',talk={'op':'quote_explain'},needs=['q:'+Q_QUOTE,'spoken_quote'])
# ---- 问话：走红时间 ----
add('talk_date_future','说自己是明年火的','问话','对照档案走红时间','talk_date',talk={'op':'date_future'},needs=['q:'+Q_DATE])
add('talk_date_old','说自己二十多年前就火了','问话','对照档案走红时间','talk_date',talk={'op':'date_ancient'},needs=['q:'+Q_DATE])
add('talk_date_vague','走红时间说得含含糊糊','问话','对照档案走红时间','talk_date',talk={'op':'date_vague'},needs=['q:'+Q_DATE],night=2)
add('talk_date_bad','说了一个不存在的月份','问话','对照档案走红时间','talk_date',talk={'op':'date_invalid'},needs=['q:'+Q_DATE])
# ---- 问话：来历 ----
add('talk_from_vague','来历只说「网上」','问话','对照档案备注','talk_from',talk={'op':'from_vague'},needs=['q:'+Q_FROM],night=2)
add('talk_from_ai','说自己是被生成出来的','问话','对照档案备注','talk_from',talk={'op':'from_generated'},needs=['q:'+Q_FROM])
# ---- 问话：腔调 ----
for oid,name,night in [('robot','每句话前面都加「回答：」',1),('third','用第三人称说自己',1),('askback','反问你「你猜？」',1),
                       ('hehe','每句都先「嘿嘿」',1),('sigh','每句都先叹气',2),('same','问什么都答同一句',1),('unsure','每句结尾都是「……吧？」',2),
                       ('disclaimer','开口先说「作为一个梗，」',1),('bracket','话外面套着方括号，像在念稿',1),('polite','客客气气的，一口一个「您」',2),
                       ('counting','每句后面都在数数',2),('whisper','答的话越说越小声（越来越短）',3)]:
    add(f'talk_{oid}',name,'问话',RULE+'、档案口头禅','talk_style',talk={'op':oid},night=night)
add('talk_interrupt','你还没问完它就答了','问话',RULE,'talk_speed',talk={'interrupt':True})
# ---- 申请单 ----
add('form_name_blank','申请单名字一栏空着','申请单','对照档案名字','form_name',form={'op':'name_blank'})
add('form_name_suffix','申请单名字后面多了个「2」','申请单','对照档案名字','form_name',form={'op':'name_suffix'})
add('form_date_future','申请单上走红时间是明年','申请单','对照档案走红时间','form_date',form={'op':'date_future'})
add('form_date_bad','申请单上的月份不存在','申请单','对照档案走红时间','form_date',form={'op':'date_invalid'})
add('form_date_blank','申请单走红时间空着','申请单','对照档案走红时间','form_date',form={'op':'date_blank'},night=2)
add('form_kind_blank','申请单类型空着','申请单','对照档案类型','form_kind',form={'op':'kind_blank'},night=2)
add('form_unit_blank','申请单前往单元空着','申请单','对照档案类型对应的单元','unit',form={'op':'unit_blank'},night=2)
add('form_from_blank','申请单来历空着','申请单','对照档案备注','form_from',form={'op':'from_blank'},night=2)
add('form_from_vague','申请单来历只写了「网上」','申请单','对照档案备注','form_from',form={'op':'from_vague'},night=2)
add('form_two_names','申请单名字是两个梗拼起来的','申请单','对照档案名字','form_name',form={'op':'two_names'})
add('form_plead','申请事由写着「求求你放我进去」','申请单',RULE,'form_note',form={'op':'plead'},night=2)
add('form_note_blank','申请事由一个字都没写','申请单',RULE,'form_note',form={'op':'note_blank'},night=3)
# ---- 读数 ----
add('read_face_stay','读数一直显示「识别到人脸」','读数',RULE,'read_extra',read={'face_stay':True})
add('read_none','识别类型是「无」','读数',RULE,'read_kind',read={'none':True})
add('read_loop','识别了一遍又从头识别','读数',RULE,'read_extra',read={'loop':True},night=2)
add('read_skip','没经过「未识别到人脸」直接出类型','读数',RULE,'read_extra',read={'skip':True},night=3)
add('read_meme','识别类型显示成「梗」','读数',RULE,'read_kind',read={'meme':True},night=2)
# ---- 单元、监控 ----
# 只给站着、露出走廊的来访者：半身像（14 酱、牛来……）把走廊挡掉大半，看不出是哪个单元的走廊（玩家反馈 2026-10-15）
add('cam_mismatch','监控左上角写着该去的单元，画面却是别的单元的走廊','单元','对照单元走廊','unit',unit='cam',needs=['stands'])
# F 区是禁区：任何东西不得出入（分区对照表、馆规里写着）。出现在那里、说要去、申请单写着去，都是假的
FORBID='对照分区对照表（F 是禁区）'
add('walk_forbidden','闯进了禁区 F','单元',FORBID,'unit',unit='walk_f',night=2,weight=0.7)
add('talk_forbidden','说要去 F 单元','问话',FORBID,'unit',unit='answer_f',needs=['q:'+Q_UNIT],night=2,weight=0.6)
add('form_forbidden','申请单上写着前往 F 单元','申请单',FORBID,'unit',unit='form_f',night=2,weight=0.6)
add('time_back','监控上的时间在倒着走','监控',RULE,'camera',act={'time_back':True})
add('time_freeze','监控上的时间停住了','监控',RULE,'camera',act={'time_freeze':True},night=2)
add('rec_off','监控的 REC 不闪了','监控',RULE,'camera',act={'rec_off':True},night=3)
# ---- 动作（摆法，不改画） ----
add('twin','一模一样的站着两个','动作',RULE,'count',act={'twin':True})
add('near','凑得太近，快贴到镜头上了','动作',RULE,'height',act={'scale_mul':{'r':[1.5,1.7]}},needs=['stands'])
add('far','站得特别远','动作',RULE,'height',act={'scale_mul':{'r':[0.45,0.55]}},needs=['stands'])
add('edge_l','站在画面最左边，半个身子在外面','动作',RULE,'place',act={'edge':-1})
add('edge_r','站在画面最右边，半个身子在外面','动作',RULE,'place',act={'edge':1})
add('wander','在走廊里来回走','动作',RULE,'place',act={'wander':{'r':[30,45]}},needs=['stands'])
add('bob','一上一下地蹦','动作',RULE,'motion',act={'bob':{'r':[5,8]}},needs=['stands'])
add('backs','一直在慢慢往后退','动作',RULE,'height',act={'backs':True},needs=['stands'],night=2)
add('ceiling','倒挂在天花板上','动作',RULE,'flip',act={'ceiling':True},needs=['stands'])
add('talk_vanish','一说话就不见了','动作',RULE,'flicker',act={'talk_vanish':True})
add('shadow_wander','影子自己在动','动作',RULE,'shadow',act={'shadow_wander':True},needs=['stands'])
add('shadow_big','影子大得不正常','动作',RULE,'shadow',act={'shadow_big':True},needs=['stands'])
add('spin','整个人在慢慢转圈','动作',RULE,'flip',act={'spin':{'r':[0.6,1.0]}},night=2)
add('jitter_size','忽大忽小','动作',RULE,'breath',act={'jitter_size':True})
add('slide','一动不动地平着滑过来','动作',RULE,'place',act={'slide':True},needs=['stands'],night=2)


# ================= 第三批：监控环境、亲友 =================
ENV='对照馆规（监控画面稳定）'
add('lights_flicker','走廊的灯一直在乱闪','监控',ENV,'env',act={'lights_flicker':True})
add('lights_dim','走廊比平时暗得多','监控',ENV,'env',act={'lights_dim':{'r':[0.28,0.38]}},night=2)
add('red_light','走廊泛着红光','监控',ENV,'env',act={'red_light':True})
add('static_burst','画面一阵一阵地花','监控',ENV,'env',act={'static_burst':True})
add('talk_friend_deny','说不认识档案里写着的亲友','问话','对照档案亲友','talk_friend',talk={'op':'friend_deny'},needs=['friend_q'])
add('talk_friend_wrong','把亲友说成了别的关系','问话','对照档案亲友','talk_friend',talk={'op':'friend_wrong'},needs=['friend_q','friend_rel'],night=2)


# ================= 测温（第 3 晚测温枪解锁以后才出）=================
HEAT='对照档案热度（数值页）'
add('temp_hot','体温比档案里高很多','测温',HEAT,'temp',temp={'mode':'offset','d':R(2.0,4.0)},night=3)
add('temp_low','体温比档案里低很多','测温',HEAT,'temp',temp={'mode':'offset','d':R(-4.0,-2.0)},night=3)
add('temp_hot_s','体温比档案里稍微高一点','测温',HEAT,'temp',temp={'mode':'offset','d':R(0.6,1.2)},night=4)
add('temp_low_s','体温比档案里稍微低一点','测温',HEAT,'temp',temp={'mode':'offset','d':R(-1.2,-0.6)},night=4)
add('temp_slip_lie','附条说跑过来体温偏高，测出来却偏低','测温','对照附条和测出来的体温','temp',temp={'mode':'offset','d':R(-1.4,-0.7)},form={'op':'slip_hot'},night=22)
add('temp_room','摸着是凉的，体温和室温差不多','测温',HEAT,'temp',temp={'mode':'room'},night=3)
add('temp_jump','每次测出来的体温都差很多','测温',RULE,'temp',temp={'mode':'jump'},night=3)
add('temp_none','测不出温度，读数一直是「---」','测温',RULE,'temp',temp={'mode':'none'},night=3)
add('temp_spot','头上一处烫得不正常','测温',RULE,'temp',temp={'mode':'spot'},night=4)
add('temp_neg','测出来的体温是负的','测温',RULE,'temp',temp={'mode':'neg'},night=3)


# ================= 情绪（第 5 晚情绪扫描仪解锁以后才出，Scenes/scanner_view.gd 读 visitor.emo）=================
# 档案数值页「情绪：狂喜 100%」。真身读出来和档案一样（比例上下差两三个点）。
EMO='对照档案情绪（数值页）'
add('emo_other','读出来的情绪是别的梗的','情绪',EMO,'emo',emo={'mode':'other'},night=5)
add('emo_flat','情绪是一条平直线，什么都读不出来','情绪',RULE,'emo',emo={'mode':'flat'},night=5)
add('emo_human','读出来是人的情绪（尴尬、想下班……）','情绪',EMO,'emo',emo={'mode':'human'},night=5)
add('emo_want','读出「渴望被归档」','情绪',RULE,'emo',emo={'mode':'want'},night=6)
add('emo_off','情绪对，但比例差得远','情绪',EMO,'emo',emo={'mode':'off','d':R(35,60)},needs=['emo_pct'],night=6)
add('emo_panic','波形里一阵一阵冒出「慌张」','情绪',RULE,'emo',emo={'mode':'panic'},night=7)
add('emo_off_s','情绪对，但比例差了十几个点','情绪',EMO,'emo',emo={'mode':'off','d':R(12,20)},needs=['emo_pct'],night=10)

# ================= 关系（第 7 晚电话解锁以后才出，Scenes/phone_view.gd 读 visitor.call）=================
# 打给档案里的亲友。真身：亲友说它出门了、去档案馆了；档案写着「（忙音）」「（已注销）」的，真身打过去就是打不通。
CALL='打给档案亲友'
add('call_home','打给亲友：本尊就在亲友身边','关系',CALL,'call',call={'mode':'home'},needs=['friends'],night=7)
add('call_stranger','打给亲友：亲友说不认识它','关系',CALL,'call',call={'mode':'stranger'},needs=['friends'],night=7)
add('call_answered','档案写着打不通，电话却有人接','关系',CALL,'call',call={'mode':'answered'},needs=['dead_line'],night=7)
add('call_date','打给亲友：亲友说的走红时间和档案对不上','关系',CALL,'call',call={'mode':'date'},needs=['friends'],night=9)
add('call_since','打给亲友：亲友说好久没见过它了','关系',CALL,'call',call={'mode':'since'},needs=['friends'],night=11)

# ================= 说话含糊（一听就不对）=================
add('talk_garble','说话夹着乱码，听不清','问话',RULE,'talk_style',talk={'op':'garble'})
add('talk_swallow','话说到一半字被吞掉了','问话',RULE,'talk_style',talk={'op':'swallow'})
# 外貌问话（作者 2026-10-12）：问「你的眼睛是什么样的？」这类，答案对照档案照片和监控画面。needs looks = roster 里写了外貌问答
add('talk_look_dunno','说不出自己长什么样','问话',PHOTO,'talk_look',talk={'op':'look_dunno'},needs=['looks'])
add('talk_look_other','说的长相是别的梗的','问话',PHOTO,'talk_look',talk={'op':'look_other'},needs=['looks'])
add('talk_look_extra','说自己身上还有一样看不见的东西','问话','对照监控画面','talk_look',talk={'op':'look_extra'},needs=['looks'],night=2)
add('talk_look_precise','长相说得精确得不正常','问话','对照档案口头禅','talk_look',talk={'op':'look_precise'},needs=['looks'],night=2)

# ================= 一眼就能看出来的（前两晚每个假货至少带一个）=================
# 作者 2026-10-12：前两晚的伪人必须一眼能看出外貌不对（伪人游戏的核心），所以前两晚第一个怪异只从 OBVIOUS_LOOK 里抽
# （见 visitor_gen.gd）；OBVIOUS 里不改画的那些（倒挂、乱码说话……）照样算明显，可以作为第二、三个怪异出现。
# 眼睛变大变小、少一只眼、多一只眼在监控画面里太小看不出来，不算「明显」（还在目录里，后面的夜里照样会出）
OBVIOUS_LOOK={'eye_glow_0','eye_glow_1','eye_glow_3','eye_hollow','eye_white',
              'eye_tears_黑','eye_tears_蓝','eye_tears_白',
              'mouth_dark',
              'hue_0_冷','hue_0_暖','invert','channel_swap','tint_红','tint_绿','gray',
              'warp_long','squash','melt','slices','holes','cracks','static_skin',
              'ghost_左边','ghost_右边','ghost_上面','outline_红','outline_白','outline_绿','outline_紫',
              'detail_swap','fake_pose'}
OBVIOUS_LOOK|={e['id'] for e in A if e['id'].startswith(('stain_','stripes_','spots_')) and e['night']==1}
OBVIOUS={'upside','ceiling','twin','hover','sink','shake','flicker','teleport','spin','talk_vanish','edge_l','edge_r','near',
         'jitter_size','red_light','lights_flicker','static_burst','talk_garble','talk_swallow','talk_dots','talk_echo','talk_reverse',
         'read_face_stay','read_garble','shadow_big','two_shadows','bob'}
for e in A:
    if e['id'] in OBVIOUS|OBVIOUS_LOOK:
        e['obvious']=True
    if e['id'] in OBVIOUS_LOOK:
        e['obvious_look']=True
assert OBVIOUS|OBVIOUS_LOOK <= {e['id'] for e in A}, (OBVIOUS|OBVIOUS_LOOK)-{e['id'] for e in A}

json.dump(A,open(OUT,'w'),ensure_ascii=False,indent=1)
from collections import Counter
print(len(A),'种怪异 →',OUT)
print(dict(Counter(a['cat'] for a in A)))
