"""校园版的人：按 生成图/people.json（Codex 画图时写的）和 五官.json（同学入库.py 找的），
生成每个人的档案（campus/Data/memes.json）和来访资料（campus/Data/roster.json），
格式和热梗伪人的梗一样，游戏里的问话、仪器、电话、怪异都照常能用。

- 学生：姓名、班级（高一～高三，1～8 班）、入学年月、走读/住校、班主任、同桌（另一位同学，电话本里能打）、情绪、体温。
- 工作人员：职务、入职年月、工作证。
- 嘉豪、嘉欣：也是学生，档案里写着「隔壁班」，说话自以为很酷；嘉豪下雨不打伞。
- 热梗伪人的梗角色留着当彩蛋（每天最多来一个，见 Shared/visitor_gen.gd）。显某人换成 Maggie。
- 问话改成学校里的说法（「报上名来。」→「叫什么名字？哪个班的？」等），所有数据和代码里一起改。
名字、班级用固定种子随机，重跑结果一样；抽过的人记在 名单锁.json，以后加新同学老同学也不变。
用法：python3 生成名单.py（先跑 同学入库.py）
"""
import os, json, random, hashlib, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
CAMPUS = os.path.normpath(os.path.join(HERE, "../../campus"))
PEOPLE = os.path.normpath(os.path.join(HERE, "../生成图/people.json"))
POINTS = os.path.join(HERE, "五官.json")
LOCK = os.path.join(HERE, "名单锁.json")          # 已经发出去的名字、班级、学生卡（见 main 里的「名单锁」）
SEED = 20261015
ORIG = os.path.normpath(os.path.join(HERE, "../../../meme/Data"))     # 热梗伪人原来的数据（梗角色从这里拿）

# 问话：旧 → 新（热梗伪人的梗角色回答也跟着换键）
Q = {
    "报上名来。": "叫什么名字？哪个班的？",
    "你是哪年哪月火的？": "哪年哪月来这个学校的？",
    "你从哪来？": "从哪来的？",
}
Q_NAME, Q_DATE, Q_FROM = Q["报上名来。"], Q["你是哪年哪月火的？"], Q["你从哪来？"]
Q_TEACHER = "班主任是谁？"
Q_WHY = "这么晚来学校干什么？"

# 姓按真实人口比例抽（2020 年人口普查，百分比）：王、李、张、刘、陈最多，少见的姓偶尔出一个
SURNAME_FREQ = {
    "王": 7.1, "李": 7.0, "张": 6.4, "刘": 5.4, "陈": 4.6, "杨": 3.1, "赵": 2.2, "黄": 2.0, "周": 1.9, "吴": 1.8,
    "徐": 1.5, "孙": 1.4, "胡": 1.3, "朱": 1.2, "高": 1.2, "林": 1.2, "何": 1.1, "郭": 1.1, "马": 1.1, "罗": 0.9,
    "梁": 0.8, "宋": 0.8, "郑": 0.7, "谢": 0.7, "韩": 0.7, "唐": 0.7, "冯": 0.6, "于": 0.6, "董": 0.6, "萧": 0.5,
    "程": 0.5, "曹": 0.5, "袁": 0.5, "邓": 0.5, "许": 0.5, "傅": 0.5, "沈": 0.5, "曾": 0.5, "彭": 0.5, "吕": 0.5,
    "苏": 0.4, "卢": 0.4, "蒋": 0.4, "蔡": 0.4, "贾": 0.4, "丁": 0.4, "魏": 0.4, "薛": 0.4, "叶": 0.4, "余": 0.4,
    "潘": 0.4, "杜": 0.4, "戴": 0.4, "夏": 0.3, "钟": 0.3, "汪": 0.3, "田": 0.3, "任": 0.3, "姜": 0.3, "范": 0.3,
    "方": 0.3, "石": 0.3, "姚": 0.3, "谭": 0.3, "廖": 0.3, "邹": 0.3, "熊": 0.3, "金": 0.3, "陆": 0.3, "郝": 0.2,
    "孔": 0.2, "白": 0.2, "崔": 0.2, "康": 0.2, "毛": 0.2, "邱": 0.2, "秦": 0.2, "江": 0.2, "史": 0.2, "顾": 0.2,
    "侯": 0.2, "邵": 0.2, "孟": 0.2, "龙": 0.2, "万": 0.2, "段": 0.2, "雷": 0.2, "钱": 0.2, "汤": 0.2, "尹": 0.2,
    "黎": 0.2, "易": 0.2, "常": 0.2, "武": 0.2, "乔": 0.2, "贺": 0.2, "赖": 0.2, "龚": 0.2, "文": 0.2,
    # 公安部《二〇二〇年全国姓名报告》前 100 里原来漏掉的，加上作者点名的樊、葛（2026-10-23）
    "肖": 0.6, "韦": 0.3, "付": 0.3, "闫": 0.2, "陶": 0.2, "覃": 0.2, "严": 0.2, "莫": 0.2, "向": 0.2, "樊": 0.1, "葛": 0.1,
}
# 00 后、10 后最常见的名字（不用「嘉豪」「嘉欣」：留给那两个梗）
BOY = ["浩宇", "天昊", "浩然", "子豪", "宇轩", "梓轩", "俊杰", "博文", "一鸣", "皓轩", "浩轩", "子轩", "宇航", "子墨",
       "梓豪", "宇豪", "俊熙", "天佑", "思远", "文轩", "泽宇", "雨泽", "浩辰", "子健", "俊宇", "明轩", "晨阳", "奕辰",
       "昊天", "鑫", "磊", "杰", "涛", "鹏", "超", "强", "伟", "宇", "昊", "浩", "睿", "凯", "旭", "帅", "一帆", "子航"]
GIRL = ["欣怡", "梓涵", "诗涵", "子涵", "雨涵", "可馨", "思琪", "雨桐", "梦瑶", "一诺", "紫涵", "语桐", "若汐",
        "欣妍", "佳琪", "欣然", "晓雨", "心怡", "雨欣", "思雨", "梦琪", "子萱", "雨萱", "梓萱", "诗琪", "欣悦", "婉清",
        "晓彤", "静怡", "婷", "静", "丹", "敏", "雪", "颖", "琳", "悦", "璐", "倩", "安琪", "雨婷", "梦洁", "诗雨"]
# 大人（工作人员）的名字：60～80 年代出生的人常见的（作者 2026-10-24：「老一点的是不是要有老一点的名字，比如李芳」）
ADULT_BOY = ["建国", "建军", "志强", "卫东", "国强", "建华", "志刚", "红军", "国庆", "德明", "海涛", "永刚", "立新", "建平",
             "春生", "勇", "斌", "军", "伟", "刚"]
ADULT_GIRL = ["芳", "秀英", "桂兰", "丽华", "秀兰", "桂英", "玉兰", "丽娟", "红梅", "淑芬", "凤英", "秀珍", "春燕", "玉梅",
              "美华", "丽", "霞", "萍", "敏", "红"]
# 全游戏都不能出现的名字（作者的私事）：只存 sha1，源码里不写出来
BANNED_SHA1 = {"4cccb8cb608ebf0b8012ca0791d7e980ba841647"}


def banned(n):
    return hashlib.sha1(n.encode("utf-8")).hexdigest() in BANNED_SHA1
TEACHERS = ["王老师", "李老师", "张老师", "刘老师", "陈老师", "周老师", "孙老师", "胡老师", "郑老师"]   # 1～8 班的班主任（每个年级一样）；9 班只有高三(9)班，久玲芭那个班
GRADES = {"高一": "2026.09", "高二": "2025.09", "高三": "2024.09"}

WHY_DAY = ["回来拿作业，明天要交。", "晚自习落了东西在教室。", "宿舍门禁前回来。", "去医务室拿药。",
           "班主任让我回来一趟。", "物理竞赛加训，刚结束。", "篮球队训练完了，回宿舍。", "给同桌送伞。"]
WHY_STAFF = {"保安": "换班。", "保洁": "明早要打扫，先来准备。", "食堂师傅": "明天早饭要备料。", "送货员": "给食堂送货，单子在这。",
             "维修工": "三楼的灯坏了，来修。", "宿管阿姨": "查寝。", "校医": "有学生发烧，叫我来看看。", "老师": "回办公室批作业。",
             "体育老师": "器材室忘锁了。", "后勤": "检查水电。"}
MOODS = [("平静", "困"), ("困", "烦"), ("平静", "紧张"), ("开心", "困"), ("烦", "饿"), ("紧张", "困"), ("平静", "饿")]

# 每天最后一位的特殊人物（作者 2026-10-23；排在哪天见 campus/Shared/visitor_gen.gd 的 SCHEDULE）。
# 图是 Codex 照梗图画的（生成图/<id>.png，参考图在 美术/参考/梗图/）；图还没到的不进名单。
# 每个人：学生卡（role 写在班级那一栏）、问话的真话、进门第一句（greet）、下雨的回答（rain）。
# 高小星 always_fake：门口这个一定是假的，学生卡上写着「从不说爽」「从不来学校」，放进去就多一次警告。
SPECIALS = {
    "gaoxiaoxing": dict(name="高小星", kind="人类", role="高三(8)班", date="2024.09", teacher="胡老师",
        file=["班主任：胡老师", "口头禅：从来不说「爽」", "休学中 · 从不来学校"],
        note=["文静内向，品学兼优。", "本学期休学在家，", "一次也没来过学校。"],
        mood=("平静", 90, "困"), temp=36.4,
        answers={"name": "高三(8)班，高小星！爽啊！", "date": "2024 年 9 月！爽啊！", "from": "网吧！爽啊！",
                 "teacher": "胡老师！她管不了我，爽啊！", "why": "翻墙出去吃了碗面，爽啊！"},
        greet="爽啊！", rain=["淋雨，爽啊！", "伞？爽啊！不要！"],
        always_fake=True, fake_tell="学生卡写着从不说「爽」、从不来学校"),
    "gugu_tomori": dict(name="高松灯", kind="人类", role="转校生 · 高一(3)班", date="2026.10", teacher="张老师",
        file=["班主任：张老师", "口头禅：咕咕嘎嘎", "随身：一块小石头"],
        note=["新来的转校生。", "只会说咕咕嘎嘎，", "喜欢捡石头。"], mood=("呆", 80, "开心"), temp=36.0,
        answers={"name": "咕咕嘎嘎！", "date": "咕咕……嘎嘎？", "from": "咕咕嘎嘎。（指了指南极的方向）",
                 "teacher": "咕咕嘎嘎。", "why": "咕咕……嘎嘎。（递给你一块石头）"},
        greet="咕咕嘎嘎！", rain=["咕咕嘎嘎！（张开翅膀淋雨，很开心）"]),
    "gugu_admin": dict(name="咕嘎", kind="人类", role="食堂帮厨", date="2026.03", staff=True,
        file=["职务：食堂帮厨", "口头禅：咕嘎", "拿手菜：酸辣土豆丝"],
        note=["咕嘎饭馆来的。", "每天给食堂削土豆，", "说话只有两个字。"], mood=("认真", 70, "饿"), temp=36.1,
        answers={"name": "咕嘎。（指了指胸口的工作证）", "date": "咕嘎。（比了个三：三月）", "from": "咕嘎饭馆。",
                 "why": "咕嘎！（举起一筐土豆：明早做酸辣土豆丝）"},
        greet="咕嘎。", rain=["咕嘎。（把兜帽拉低，抖了抖水）"]),
    # 作者 2026-10-24（宣传视频）：高一新生，2026.09 入学，才来一个月；真坤坤说「之前在初中练了两年半」，
    # 假坤坤说「两年半，一直在咱们学校体育馆练」，入学才一个月，站不住（怪异 kunkun_practice，must_tell：假的一定带上）。
    "kunkun": dict(name="蔡坤", kind="人类", role="高一(2)班 · 新生", date="2026.09", teacher="李老师",
        file=["班主任：李老师", "特长：唱、跳、rap、篮球", "外号：个人练习生"],
        note=["篮球特长生。", "灰色中分，背带裤，", "每天练球到很晚。"], mood=("自信", 80, "累"), temp=36.8,
        answers={"name": "高一(2)班，个人练习生，蔡坤。", "date": "2026 年 9 月，刚来一个月。", "from": "篮球场，刚练完。",
                 "teacher": "李老师。", "why": "篮球队加练。你干嘛～哎哟～"},
        extra={"你在学校练了多久了？": "刚来一个月……之前在初中练了两年半。"}, must_tell="kunkun_practice",
        greet="全民制作人们，大家好。", rain=["篮球顶在头上，就是伞。"]),
    "zhuangzhuang": dict(name="壮壮", kind="人类", role="教导主任", date="2019.09", staff=True,
        file=["职务：教导主任", "口头禅：XX 能当饭吃吗？！", "随身：没收的手机一抽屉"],
        note=["从西边大森林来的。", "最恨学生玩手机，", "没收了就不还。"], mood=("凶", 90, "饿"), temp=37.2,
        answers={"name": "教导主任！你认不出我？", "date": "2019 年 9 月来的。诺言能填饱肚子吗？",
                 "from": "办公室。刚收了一抽屉手机。", "why": "查寝！手机能当饭吃吗？！"},
        greet="手机能当饭吃吗？！", rain=["伞是没收来的。能当饭吃吗？！"]),
    "laoda": dict(name="牢大", kind="人类", role="篮球队外教", date="2026.08", staff=True,
        file=["职务：篮球队外教", "口头禅：Man!", "绝招：肘击"],
        note=["洛杉矶来的外教。", "说话永远是那一句，", "打球专用肘子。"], mood=("自信", 90, "燃"), temp=36.9,
        answers={"name": "Man!", "date": "What can I say?", "from": "球馆。Mamba out.", "why": "Man! 带队加练。"},
        greet="Man!", rain=["Man! 毛巾顶头上就行。"]),
    "chengjisiji": dict(name="成吉思鸡", kind="人类", role="食堂大厨", date="2025.02", staff=True,
        file=["职务：食堂大厨", "招牌菜：成吉思鸡", "口头禅：你说的一点都对"],
        note=["从印度来的大厨。", "200 卢比买一送一，", "你说什么他都说对。"], mood=("开心", 80, "热"), temp=37.0,
        answers={"name": "成吉思鸡。你说的一点都对。", "date": "去年二月。你说的一点都对。",
                 "from": "后厨。你说的一点都对。", "why": "明早的鸡要先腌上。你说的一点都对。"},
        greet="你说的一点都对。", rain=["锅盖挡雨。你说的一点都对。"]),
    "wangqing": dict(name="王青", kind="人类", role="外卖骑手", date="2019.06", staff=True,
        file=["职务：外卖骑手", "招牌：忘情牛肉面", "随身：一碗面"],
        note=["边哭边笑地送外卖。", "「我可以假装无所谓」，", "面从来没洒过。"], mood=("哭", 50, "笑"), temp=36.7,
        answers={"name": "王青……送外卖的。（又哭又笑）", "date": "2019 年就开始送了。",
                 "from": "牛肉面馆。我可以假装无所谓地离开。", "why": "门卫室有人点了一碗忘情牛肉面……是你吗？"},
        greet="（又哭又笑）您的忘情牛肉面……", rain=["面不能淋湿。人可以。"]),
    "qianlong": dict(name="乾隆", kind="人类", role="微服私访", date="1736.02", staff=True,
        file=["身份：微服私访", "口头禅：（贴脸笑）", "随身：折扇"],
        note=["说是来体察民情，", "见谁都贴脸笑，", "背景音乐自己带。"], mood=("得意", 90, "饿"), temp=36.6,
        answers={"name": "（贴脸笑）在下姓艾，微服私访。", "date": "乾隆元年。", "from": "江南。刚吃了一盘炒田螺。",
                 "why": "听说学校的饭堂比御膳房好吃。"},
        greet="（贴脸笑，自带小曲）", rain=["（折扇挡雨，继续贴脸笑）"]),
    "tianluo": dict(name="田洛", kind="人类", role="校门口摊贩", date="2026.06", staff=True,   # 原型炒田螺小哥；作者：「这不是名字，不如姓田」
        file=["职务：校门口摆摊", "招牌：炒田螺", "口头禅：到底能不能吃啊？"],
        note=["校门口卖炒田螺的，", "谁问他都瞪一眼。", "昨天坑了个穿便服的。"], mood=("凶", 80, "烦"), temp=36.8,
        answers={"name": "（瞪你）田洛。卖田螺的。", "date": "今年夏天来摆摊的。", "from": "校门口，摊子还在那。",
                 "why": "（瞪你）收钱。昨天有个穿便服的吃了没给。"},
        greet="（瞪你）", rain=["（斗笠一扣，接着瞪你）"]),
    "daoli": dict(name="丁一", kind="人类", role="广播站播音", date="2022.05", staff=True,   # 原型「说的道理」；作者 2026-10-23：起个像人名的
        file=["职务：广播站播音", "口头禅：说的道理", "随身：一张三角形的脸"],
        note=["每天晚上在广播站", "朗读「说的道理」，", "谁都听不懂。"], mood=("开心", 100, "道理"), temp=36.5,
        answers={"name": "（大笑）丁一！说的道理！", "date": "说的道理。", "from": "广播站。说的道理。", "why": "来念今晚的道理。"},
        greet="（大笑）说的道理！", rain=["（雨顺着三角脸流下来，还在笑）"]),
    "oyeye": dict(name="欧耶耶", kind="人类", role="高一(5)班 · 音乐社", date="2026.09", teacher="陈老师",
        file=["班主任：陈老师", "口头禅：哦耶耶～", "最爱的歌：朋友的酒"],
        note=["音乐社社长，", "走到哪都在哼《朋友的酒》，", "开心比什么都贵。"], mood=("开心", 100, "开心"), temp=36.6,
        answers={"name": "高一(5)班！哦耶耶～", "date": "今年九月入学！桃花谢了有玫瑰～", "from": "音乐教室～",
                 "teacher": "陈老师～", "why": "回来拿乐谱！开心比什么都贵～"},
        greet="哦耶耶～", rain=["粉色小伞～哦耶耶～"]),
    "gunmu": dict(name="滚木", kind="人类", role="？", date="2019.??", staff=True,
        file=["职务：？", "来历：不可被观测", "随身：年轮"],
        note=["据说从来没人", "真正看到过它。", "监控里只有一根木头。"], mood=("？", 100, "？"), temp=20.0,
        answers={"name": "……", "date": "……", "from": "……（木头滚了一下）", "why": "……"},
        greet="（一根木头滚了进来）", rain=["……（木头湿了）"]),
}


# 固定同桌：同学 id -> 同桌 id（对面不一定在普通名单里：高小星是特殊人物，林木木是 mumu）
FIXED_DESK = {"ousikai": "gaoxiaoxing", "student_048": "mumu", "biantongtong": "luomate"}
# 作者的两位朋友（2026-10-23）：Codex 照 美术/参考/真人/ 的照片画，图到了重跑就进来，没到就跳过。
# 两人是固定同桌，高二同一个班（红白校服）；名字固定，不占姓的名额。
# carry：随身；note：学生卡备注追加的两行；answer：问名字的回答（%s 是班级）。
FRIENDS = {
    "biantongtong": dict(name="卞彤彤", carry="学生卡、法语单词本",     # 原型「本2兔 / bentootoo」，在法国留学
                         note=["网名「本2兔」，", "法语课代表。"],
                         answer="%s的，卞彤彤。网上都叫我本2兔。Bonjour～"),
    "luomate": dict(name="罗马特", carry="学生卡、一盒彩色粉笔",          # 原型和作者合作过的美术
                    note=["班里的黑板报", "全是他画的。"],
                    answer="%s的，罗马特。走廊那期黑板报，是我画的。"),
}
GODDESS = "student_048"
# 双胞胎（作者 2026-10-23「双胞胎要」）：从普通同学复制出一张学生卡，同一张照片、名字不同、同班，座号挨着（学号跟着挨着），
# 两张卡上互相写着是双胞胎（备注页），不进名单锁。游戏里偶尔两个人同一晚都来（Shared/school.gd 的 plan_twins）。
# 原来那位 id -> 新的那位：id、名字、「我是对方的什么」、「对方是我的什么」。
TWINS = {"student_060": dict(id="student_060b", name="黄欣悦", me="妹妹", other="姐姐")}
JIU = "jiulingba"   # 久玲芭：原型是作者朋友 908（女生，久玲芭 = 九零八），Codex 单独画（游戏少女风）；高三(9)班 8 号，学生卡 No.0908（作者 2026-10-23）
# 新同学预留的姓（作者 2026-10-23：老同学名字一个不改，缺的常见姓直接给新同学）：
# 公安部 2020 年前 100 大姓里还没有学生用的（53 个），作者定只画 30 个新同学：取排名最靠前的 28 个，再加作者点名的樊、葛，
# 按顺序给 student_081～110。名字照旧随机，图到了自动用上。
RESERVED_SURNAME = {"student_%03d" % (81 + i): sn for i, sn in enumerate(
    "罗宋许肖田苏任姚钟姜崔谭陆范汪廖石金韦夏付方白邹熊孟秦邱" "樊葛")}
# 网友进游戏（1.1，作者 2026-10-24）：普通同学，名字固定、不占姓的名额；年级照校服颜色、同桌照常随机配。
# 图到了（生成图/<id>.png + people.json 一条）重跑流水线就进来，没到就跳过。字段同 FRIENDS。
NETIZENS = {
    "leigu": dict(name="雷谷雨", carry="学生卡、骨头饼干",           # 网友「蕾骨」
                  note=["外号蕾骨，", "头上别着小骨头发夹。"],
                  answer="%s的，雷谷雨。外号蕾骨，骨头的骨。"),
}
CARD_EXTRA = {**FRIENDS, **NETIZENS}            # 学生卡上的随身、备注、问名字的回答
FIXED_NAMES = {"student_048": "上官若汐", JIU: "久玲芭", **{k: v["name"] for k, v in CARD_EXTRA.items()}}   # 复姓上官，不占随机名额（作者 2026-10-23）     # 全校公认的女神（作者让挑最好看、最甜的女生）


POLY_SURNAME = {"曾": "zeng", "单": "shan", "解": "xie", "仇": "qiu", "查": "zha", "区": "ou", "朴": "piao", "乐": "yue",
                "覃": "qin", "盖": "ge", "缪": "miao", "召": "shao", "尉": "yu", "长": "chang"}   # 多音字姓：系统转出来是常用读音，不是姓的读音

_PY_CACHE = {}


def _pinyin_key(name, *more):
    """名字排序用的拼音（小写、无声调）。用 macOS 自带的汉字转拉丁（osascript，一次转一批），英文名照原样。"""
    todo = [n for n in (name,) + more if n not in _PY_CACHE]
    if todo:
        js = ('ObjC.import("Foundation");%s.map(function(s){var m=$.NSMutableString.stringWithString(s);'
              'm.applyTransformReverseRangeUpdatedRange($.NSStringTransformMandarinToLatin,false,$.NSMakeRange(0,m.length),null);'
              'm.applyTransformReverseRangeUpdatedRange($.NSStringTransformStripDiacritics,false,$.NSMakeRange(0,m.length),null);'
              'return m.js}).join("\\n")') % json.dumps(todo, ensure_ascii=False)
        out = subprocess.run(["osascript", "-l", "JavaScript", "-e", js], capture_output=True, text=True, check=True).stdout.split("\n")
        for n, line in zip(todo, out):
            py = line.strip().lower().split()
            if py and n[:1] in POLY_SURNAME and not n.startswith("上官"):
                py[0] = POLY_SURNAME[n[0]]
            _PY_CACHE[n] = " ".join(py)
    return _PY_CACHE[name]

def rekey(ans):
    return {Q.get(k, k): v for k, v in ans.items()}


## 图上眼睛不是深棕 / 黑的人：真人问眼睛要照画面说（2.0 玩家：「袁嘉豪眼睛是蓝的他说是黑的，我给他禁了怎么还我错」）。
## 按立绘瞳孔取色、截图看过定的；嘉豪嘉欣是美瞳，别人是天生的。
EYE_COLOR = {
    "jiahao_03": "蓝的。美瞳，酷吧。",
    "jiahao_04": "灰的。美瞳，酷吧。",
    "jiaxin_02": "灰色美瞳。别问为什么。",
    "jiaxin_03": "灰紫色美瞳。别问为什么。",
    "student_046": "偏灰，天生的，不是美瞳。",
    "student_064": "浅棕色的，有点发黄。",
    "student_067": "蓝的，天生的，不是美瞳。",
    "student_068": "有点发紫，天生的。",
    "student_069": "蓝灰色的，天生的。",
}


def looks_of(p):
    """外貌问话：每一格的真话（Anomaly.LOOK_ORDER 里的格子）。"""
    ex = p.get("extras", [])
    out = {}
    if "眼镜" in ex or any("眼镜" in e for e in ex):
        out["眼睛"] = "戴眼镜，近视四百多度。"
    else:
        out["眼睛"] = EYE_COLOR.get(p["id"], "黑的，就是有点没睡醒。")
    if p["type"] == "嘉豪":
        out["头上"] = "帽子。不摘。"
        out["戴着"] = "口罩、耳机。酷吧。"
    elif p["type"] == "嘉欣":
        out["头上"] = "刘海，刚修的。"
        out["戴着"] = "口罩。别问为什么。"
    else:
        if p.get("hair"):
            out["头上"] = p["hair"] + "。"
        wear = [e for e in ex if e not in ("工作证",)]
        if wear:
            out["戴着"] = "、".join(wear) + "。"
    if p["type"] == "学生":
        out["身子"] = "%s校服，学校发的。" % p.get("uniform", "蓝白")
    elif p["type"] == "工作人员":
        out["身子"] = "工作服，胸口挂着工作证。"
    else:
        out["身子"] = "黑的。黑色显瘦。"
    return out


def add_twins(memes, roster):
    """TWINS：复制学生卡和来访资料。座号取同班里原来那位后面第一个空着的号；名字和全校不重。原来那位还没进名单就跳过。"""
    by_id = {m["id"]: m for m in memes}
    names = {m["name"] for m in memes}
    for src, t in TWINS.items():
        if src not in by_id or t["id"] in by_id or t["name"] in names:
            continue
        a = by_id[src]
        cls_text = a["fields"][3]
        used = set()
        for m in memes:
            if m.get("people") == "学生" and m["fields"][3] == cls_text and "·" in m["file"][1]:
                used.add(int(m["file"][1].split("·")[1].replace("号", "").strip()))
        board, seat = a["file"][1].split("·")
        seat = int(seat.replace("号", "").strip())
        new_seat = next(n for n in range(seat + 1, 100) if n not in used)
        b = json.loads(json.dumps(a))
        b.update(id=t["id"], name=t["name"], no="%s%02d" % (a["no"][:2], new_seat), friends=[], relations={})
        b["fields"][0] = t["name"]
        b["file"][1] = "%s· %d 号" % (board, new_seat)
        b["note"] = [a["note"][0], "双胞胎%s：%s" % (t["other"], a["name"])]
        b["twin"] = src
        b["twin_word"] = t["other"]
        a["note"] = a["note"] + ["双胞胎%s：%s" % (t["me"], t["name"])]
        a["twin"] = t["id"]
        a["twin_word"] = t["me"]
        memes.append(b)
        names.add(t["name"])
        ra = next(r for r in roster if r["meme"] == src)
        rb = json.loads(json.dumps(ra))
        rb.update(meme=t["id"], label=t["name"])
        rb["form"]["name"] = t["name"]
        rb["answers"] = {q: v.replace(a["name"], t["name"]) for q, v in rb["answers"].items()}
        roster.append(rb)


def main():
    rng = random.Random(SEED)
    people = json.load(open(PEOPLE, encoding="utf-8"))
    specials = [p for p in people if p["id"] in SPECIALS]
    people = [p for p in people if p["id"] not in SPECIALS]
    # 图还没入库的人先跳过（比如 people.json 里先写了久玲芭、图还没画好），图到了重跑就进来
    people = [p for p in people if os.path.exists(os.path.join(CAMPUS, "Art/memes/people/%s.png" % p["id"]))]
    pts = json.load(open(POINTS, encoding="utf-8"))
    used_names = set()
    # 名单锁（作者 2026-10-23：加新同学时，老同学的名字、班级、学生卡一个字都不能变）：
    # 锁里有的人照抄；没有的（新画的同学）才抽，每人用自己的随机数，以后再加人也不会互相影响。
    # 想让某人重新抽：把他从 名单锁.json 里删掉再跑。
    lock = json.load(open(LOCK, encoding="utf-8")) if os.path.exists(LOCK) else {}
    fresh = [p for p in people if p["id"] not in lock]
    for pid, d in lock.items():
        used_names.add(d["name"])

    # 姓按比例「分名额」（作者 2026-10-23：纯随机抽，人少时陈一个都没有、小姓反倒两个）：
    # 要随机取名的人数 N（嘉豪嘉欣只取姓也算），最大余数法分给各姓，打乱以后按顺序发；名字照旧随机，同名重抽。
    def drawn(p):                                  # 要抽姓的人：没有现成名字的；有锁时固定名字的人不抽
        return not p.get("name") and not (lock and p["id"] in FIXED_NAMES) and p["id"] not in RESERVED_SURNAME
    need = sum(1 for p in people if drawn(p))
    total = sum(SURNAME_FREQ.values())
    quota = {k: need * f / total for k, f in SURNAME_FREQ.items()}
    seats = {k: int(q) for k, q in quota.items()}
    rest = sorted(SURNAME_FREQ, key=lambda k: (quota[k] - seats[k], SURNAME_FREQ[k]), reverse=True)
    for k in rest[:need - sum(seats.values())]:
        seats[k] += 1
    if lock:
        # 锁里的人已经占了名额，新人一个个补给差得最多的姓
        have = {}
        for p in people:
            if p["id"] in lock and drawn(p):
                sn = lock[p["id"]]["name"][0]
                have[sn] = have.get(sn, 0) + 1
        surnames = []
        for _ in range(sum(1 for p in fresh if drawn(p))):
            k = max(SURNAME_FREQ, key=lambda k: (seats[k] - have.get(k, 0), SURNAME_FREQ[k]))
            have[k] = have.get(k, 0) + 1
            surnames.append(k)
    else:
        surnames = [k for k in SURNAME_FREQ for _ in range(seats[k])]
    rng.shuffle(surnames)

    def name_for(gender, r, sn=None, adult=False):   # sn：预留的姓（RESERVED_SURNAME），不从名额里拿；adult：工作人员用老一点的名字
        sn = sn or surnames.pop()
        while True:
            pool = (ADULT_BOY if gender == "男" else ADULT_GIRL) if adult else (BOY if gender == "男" else GIRL)
            n = sn + r.choice(pool)
            if n not in used_names and not banned(n):
                used_names.add(n)
                return n

    students = [p for p in people if p["type"] in ("学生", "嘉豪", "嘉欣")]
    info = {}
    own = {}                                       # 新人各自的随机数
    lost = []                                      # 固定名字的人本来抽到的姓（名额要还给别人）
    for p in people:
        pid = p["id"]
        if pid in lock:
            info[pid] = {k: v for k, v in lock[pid].items() if k != "desk"}
            if pid in FIXED_NAMES:
                info[pid]["name"] = FIXED_NAMES[pid]
            continue
        r = own[pid] = random.Random("%d-%s" % (SEED, pid)) if lock else rng
        if p.get("name"):
            d = {"name": p["name"]}
        elif lock and pid in FIXED_NAMES:
            d = {"name": FIXED_NAMES[pid]}
        else:
            d = {"name": name_for(p.get("gender", "男"), r, RESERVED_SURNAME.get(pid), p["type"] == "工作人员")}
        if pid in FIXED_NAMES and not lock:        # 固定名字（女神上官若汐）：照样抽一次（别人的名字不跟着变），然后换掉
            lost.append(d["name"][0])
            d["name"] = FIXED_NAMES[pid]
        if p["type"] in ("嘉豪", "嘉欣"):          # 嘉豪嘉欣就叫真名：王嘉豪、李嘉欣（姓照随机的，别人的名字不跟着变）
            d["name"] = d["name"][0] + p["type"]
        if p["type"] == "工作人员":
            d["job"] = p.get("job", "后勤")
            d["date"] = "%d.%02d" % (r.randint(2008, 2025), r.randint(1, 12))
        else:
            # 校规：高一、高三穿蓝白，高二穿红白（嘉豪嘉欣一身黑，不按校服分）
            uni = p.get("uniform", "")
            grade = "高二" if uni == "红白" else (r.choice(["高一", "高三"]) if uni == "蓝白" else r.choice(list(GRADES)))
            cls = r.randint(1, 8)
            d.update(grade=grade, cls=cls, date=GRADES[grade], teacher=TEACHERS[cls - 1],
                     board=r.random() < 0.5, seat=r.randint(1, 50))
        info[pid] = d
    # 固定名字的人空出来的姓（比如吴），从人最多的姓（王 / 李）里挑一个人改过去，各姓人数不变（只在没有锁、全员重抽时）
    for sn in lost:
        cnt = {}
        for i, d in info.items():
            if i not in FIXED_NAMES and d["name"] and d["name"][0] in SURNAME_FREQ:
                cnt[d["name"][0]] = cnt.get(d["name"][0], 0) + 1
        top = max(("王", "李"), key=lambda k: cnt.get(k, 0))
        for i in sorted(info):
            d = info[i]
            if i in FIXED_NAMES or not d["name"].startswith(top) or d["name"].endswith(("嘉豪", "嘉欣")):
                continue
            if sn + d["name"][1:] not in used_names:
                d["name"] = sn + d["name"][1:]
                break
    # 固定同桌的班级（作者 2026-10-23：同桌得是同一个班）：奥斯卡跟高小星进高三(8)班（高三穿蓝白，奥斯卡本来就是蓝白）
    if "ousikai" in info:
        info["ousikai"].update(grade="高三", cls=8, date=GRADES["高三"], teacher=TEACHERS[7])
    for i in FRIENDS:                              # 作者的朋友：高二（红白校服），班主任跟着班走
        if i in info:
            info[i].update(grade="高二", date=GRADES["高二"], teacher=TEACHERS[info[i]["cls"] - 1])
    if JIU in info:                                # 久玲芭先定成高三，配同桌时才会配到高三的人
        info[JIU].update(grade="高三", cls=9, date=GRADES["高三"], teacher=TEACHERS[8], seat=8)
    # 同桌：同一个年级里两两配对（年级跟着校服颜色走，不能乱换），配好以后后一个人搬进前一个人的班。
    # 固定同桌的人不参加随机配对；一个年级落单的那个人没有同桌。
    # 有锁时：锁里的同桌照旧；锁里落单的人和新人一起配，落单的排前面（新人搬进他的班，他自己不动）。
    fixed = set(FIXED_DESK) | set(FIXED_DESK.values())
    desk = {i: d["desk"] for i, d in lock.items() if d.get("desk")}
    order = [p["id"] for p in students if p["id"] not in fixed and p["id"] not in desk]
    rng.shuffle(order)
    order.sort(key=lambda i: i not in lock)
    for g in GRADES:
        same = [i for i in order if info[i]["grade"] == g]
        for i in range(0, len(same) - 1, 2):
            a, b = same[i], same[i + 1]
            desk[a], desk[b] = b, a
            info[b].update(cls=info[a]["cls"], teacher=info[a]["teacher"])
    for a, b in FIXED_DESK.items():
        if a in FRIENDS or b in FRIENDS:           # 两个都入库了才配；后一个搬进前一个的班
            if a in info and b in info:
                desk[a], desk[b] = b, a
                info[b].update(grade=info[a]["grade"], cls=info[a]["cls"], date=info[a]["date"], teacher=info[a]["teacher"])
            continue
        desk[a] = b
    # 久玲芭：高三(9)班 8 号（学生卡 No.0908），同桌跟着她搬进 9 班
    if JIU in info:
        info[JIU].update(grade="高三", cls=9, date=GRADES["高三"], teacher=TEACHERS[8], seat=8)
        if JIU in desk:
            info[desk[JIU]].update(cls=9, teacher=TEACHERS[8])
    # 同班座号撞了（同桌搬班时带着原来的座号，学号就重了）：后面那位换到下一个空着的座号，学号跟着变。久玲芭的 8 号先占着。
    taken = {}
    for i in sorted(info, key=lambda i: i != JIU):
        d = info[i]
        if "cls" not in d:
            continue
        seats = taken.setdefault((d["grade"], d["cls"]), set())
        while d["seat"] in seats:
            d["seat"] = d["seat"] % 50 + 1
        seats.add(d["seat"])


    memes, roster = [], []
    for p in people:
        pid, d, t = p["id"], info[p["id"]], p["type"]
        idle = "res://Art/memes/people/%s.png" % pid
        rain = "res://Art/memes/people/%s_rain.png" % pid
        # 学生卡上随机的小东西（情绪、体温、随身、来的理由……）：锁里有就照抄，新人按原来的顺序抽
        if pid in lock:
            x = lock[pid]["rand"]
        else:
            r = own.get(pid, rng)
            x = {}
            (x["m1"], x["m2"]), x["pct"], x["lo"] = r.choice(MOODS), r.choice([60, 70, 80, 90]), round(r.uniform(36.2, 36.6), 1)
            if t == "工作人员":
                x["from"] = r.choice(["家里，就在附近。", "刚下夜班。", "从后门那边绕过来的。"])
            else:
                x["carry"] = r.choice(["学生卡、水杯", "学生卡、饭卡", "学生卡、作业本", "学生卡、钥匙"])
                if t not in ("嘉豪", "嘉欣"):
                    x["why"] = r.choice(WHY_DAY)
            x["no"] = r.randint(1, 99)
        d["rand"] = x
        m1, m2, pct, lo = x["m1"], x["m2"], x["pct"], x["lo"]
        if t == "工作人员":
            cls_text = d["job"]
            file_ = ["职务：%s" % d["job"], "工作证：有", "随身：%s" % ("钥匙串" if d["job"] in ("保安", "宿管阿姨", "维修工") else "手机、水杯")]
            note = ["%s，%s 年来学校。" % (d["job"], d["date"][:4]), "进出刷工作证。"]
            answers = {Q_NAME: "%s，学校的%s。" % (d["name"], d["job"]),
                       Q_DATE: "%s 年 %d 月来的，好多年了。" % (d["date"][:4], int(d["date"][5:])),
                       Q_FROM: x["from"],
                       Q_WHY: WHY_STAFF.get(d["job"], "有点事。")}
            form_from = "教职工"
            friends, rel = [], {}
        else:
            cls_text = "%s(%d)班" % (d["grade"], d["cls"])
            board = "住校" if d["board"] else "走读"
            carry = {"嘉豪": "手机、耳机", "嘉欣": "手机、镜子"}.get(t, "学生卡、掌机" if pid == JIU else CARD_EXTRA.get(pid, {}).get("carry", x["carry"]))
            file_ = ["班主任：%s" % d["teacher"], "%s · %d 号" % (board, d["seat"]), "随身：%s" % carry]
            if t == "嘉豪":
                note = ["隔壁班的。", "帽子、口罩从来不摘，", "自己觉得很帅。"]
            elif t == "嘉欣":
                note = ["隔壁班的。", "一身黑，口罩不摘，", "觉得自己很酷。"]
            else:
                mate = desk.get(pid, "")
                mate_name = {"gaoxiaoxing": "高小星", "mumu": "林木木"}.get(mate) or info.get(mate, {}).get("name", "无")
                note = ["%s学生，%s。" % (cls_text, board), "同桌：%s" % mate_name]
                if pid == GODDESS:
                    note.append("全校公认的女神。")
                if pid == JIU:                         # 作者 2026-10-23：网名 1-908，游戏全服第一
                    note += ["网名「1-908」，", "游戏全服第一。"]
                if pid in CARD_EXTRA:
                    note += CARD_EXTRA[pid]["note"]
            if t == "嘉豪":
                answers = {Q_NAME: "%s的，%s。记住这个名字。" % (cls_text, d["name"]),
                           Q_DATE: "%s 年 %d 月。那天全校都看见我了。" % (d["date"][:4], int(d["date"][5:])),
                           Q_FROM: "外面。外面的世界你不懂。",
                           Q_TEACHER: "%s。她管不了我。" % d["teacher"],
                           Q_WHY: "想来就来。"}
            elif t == "嘉欣":
                answers = {Q_NAME: "%s。%s。别念错。" % (d["name"], cls_text),
                           Q_DATE: "%s 年 %d 月。" % (d["date"][:4], int(d["date"][5:])),
                           Q_FROM: "你管我。",
                           Q_TEACHER: "%s。" % d["teacher"],
                           Q_WHY: "拿东西。别问了。"}
            else:
                answers = {Q_NAME: "%s的，%s。" % (cls_text, d["name"]),
                           Q_DATE: "%s 年 %d 月入学的。" % (d["date"][:4], int(d["date"][5:])),
                           Q_FROM: "宿舍。" if d["board"] else "家里，我走读。",
                           Q_TEACHER: "%s。" % d["teacher"],
                           Q_WHY: x["why"]}
                if pid == JIU:
                    answers[Q_NAME] = "%s的，%s。网上都叫我 1-908，全服第一那个。" % (cls_text, d["name"])
                if pid in CARD_EXTRA:
                    answers[Q_NAME] = CARD_EXTRA[pid]["answer"] % cls_text
            form_from = board
            friends = [desk[pid]] if pid in desk else []
            rel = {desk[pid]: "同桌"} if pid in desk else {}
        memes.append({
            "id": pid, "no": "%02d%02d" % (d.get("cls", 0), d.get("seat", x["no"])), "name": d["name"],
            "fields": [d["name"], d["date"], "人类", cls_text, "%s %d%%" % (m1, pct)],
            "file": file_, "note": note,
            "stats": ["情绪：%s%d%% %s%d%%" % (m1, pct, m2, 100 - pct), "热度：%.1f~%.1f℃" % (lo, lo + 0.5)],
            "sound": "", "photo": idle, "friends": friends, "relations": rel, "kind": "人类", "people": t,
        })
        r = {
            "meme": pid, "label": d["name"], "idle": idle, "talk": [idle],
            "voice": "", "answers": answers, "looks": looks_of(p), "tic": "",
            "form": {"name": d["name"], "date": d["date"], "kind": "人类", "from": form_from, "unit": "A",
                     "cls": cls_text, "sign": "后勤处" if t == "工作人员" else d["teacher"],
                     "note": ["进校事由：", answers.get(Q_WHY, "有事。")]},
            "points": {k: {kk: vv for kk, vv in pts.get(k, {}).items() if not kk.startswith("_")} for k in (idle, rain)},
            "voice_tells": False, "stands": False, "own_art": True, "asym": True,
            "rain_gear": p.get("rain", "撑伞"), "people": t,
        }
        has_rain = os.path.exists(os.path.join(CAMPUS, "Art/memes/people/%s_rain.png" % pid))
        if has_rain:                       # 没有下雨版的（Codex 还没画）：下雨天不来校门（VisitorGen.night）
            r["rain_art"] = rain
        else:
            r["points"].pop(rain, None)
        squat = "res://Art/memes/people/%s_squat.png" % pid
        if os.path.exists(os.path.join(CAMPUS, "Art/memes/people/%s_squat.png" % pid)):
            # 嘉豪经典蹲姿：来的时候有一半机会蹲着（VisitorGen._fresh），下雨换淋湿的蹲姿
            r["squat"] = squat
            r["points"][squat] = {kk: vv for kk, vv in pts.get(squat, {}).items() if not kk.startswith("_")}
            sr = squat[:-4] + "_rain.png"
            if os.path.exists(os.path.join(CAMPUS, "Art/memes/people/%s_squat_rain.png" % pid)):
                r["squat_rain"] = sr
                r["points"][sr] = {kk: vv for kk, vv in pts.get(sr, {}).items() if not kk.startswith("_")}
        if t == "学生" and os.path.exists(os.path.join(CAMPUS, "Art/memes/people/%s_uni.png" % pid)):
            # 换细节（Anomaly._swap，subtle）：穿了别的年级的校服；对照校规里的校服颜色
            r["swaps"] = [{"id": "uniform", "name": "穿了别的年级的校服（%s）" % ("蓝白" if p.get("uniform") == "红白" else "红白"),
                           "obvious": False, "slot": "身子",
                           "map": {k: k[:-4] + "_uni.png" for k in ((idle, rain) if has_rain else (idle,))}}]
            for k in ((idle, rain) if has_rain else (idle,)):
                r["points"][k[:-4] + "_uni.png"] = r["points"][k]
        roster.append(r)

    # 特殊人物（每天最后一位）
    mates = {b: [a] for a, b in FIXED_DESK.items() if b in SPECIALS}   # 特殊人物的同桌（高小星 ← 奥斯卡）
    for p in specials:
        pid, sp = p["id"], SPECIALS[p["id"]]
        idle = "res://Art/memes/people/%s.png" % pid
        rain = "res://Art/memes/people/%s_rain.png" % pid
        if not os.path.exists(os.path.join(CAMPUS, idle[6:])):
            continue                                  # 图还没到
        staff = sp.get("staff", False)
        a = sp["answers"]
        answers = {Q_NAME: a["name"], Q_DATE: a["date"], Q_FROM: a["from"], Q_WHY: a["why"]}
        if "teacher" in a:
            answers[Q_TEACHER] = a["teacher"]
        answers.update(sp.get("extra", {}))           # 特殊人物自己的问题（坤坤「你练了多久了？」）
        m1, pct, m2 = sp["mood"]
        memes.append({
            "id": pid, "no": "SP%02d" % (81 + list(SPECIALS).index(pid)), "name": sp["name"],   # 固定编号，加人不变
            "fields": [sp["name"], sp["date"], sp["kind"], sp["role"], "%s %d%%" % (m1, pct)],
            "file": sp["file"], "note": sp["note"],
            "stats": ["情绪：%s%d%% %s%d%%" % (m1, pct, m2, 100 - pct), "热度：%.1f~%.1f℃" % (sp["temp"], sp["temp"] + 0.5)],
            "sound": "", "photo": idle, "friends": mates.get(pid, []), "relations": {m: "同桌" for m in mates.get(pid, [])},
            "kind": sp["kind"], "people": "学生" if pid in mates else "特殊",
        })
        r = {
            "meme": pid, "label": sp["name"], "idle": idle, "talk": [idle], "voice": "", "answers": answers,
            "looks": {}, "tic": "", "greet_fixed": sp["greet"], "rain_lines": sp["rain"],
            "form": {"name": sp["name"], "date": sp["date"], "kind": sp["kind"], "from": "教职工" if staff else "走读",
                     "unit": "A", "cls": sp["role"], "sign": "后勤处" if staff else sp.get("teacher", ""),
                     "note": ["进校事由：", a["why"]]},
            "points": {k: {kk: vv for kk, vv in pts.get(k, {}).items() if not kk.startswith("_")} for k in (idle, rain)},
            "voice_tells": False, "stands": False, "own_art": True, "asym": True,
            "rain_gear": p.get("rain", ""), "people": "特殊", "special": True,
        }
        if os.path.exists(os.path.join(CAMPUS, rain[6:])):
            r["rain_art"] = rain
        else:
            r["points"].pop(rain, None)
        if sp.get("always_fake"):
            r["always_fake"] = True
            r["fake_tell"] = sp["fake_tell"]
        if sp.get("must_tell"):                       # 假的一定带上这一条（VisitorGen.make）
            r["must_tell"] = sp["must_tell"]
        roster.append(r)

    # 热梗伪人的老梗角色不要了（作者 2026-10-23：老梗都删掉）。来访名单里一个不留；
    # 学生卡里只留木木（第 5 天和 AI 姐姐来）。Maggie、Zpbrqols 也不要了（作者 2026-10-23；奥斯卡已经是学生 ousikai）。
    old_roster = []
    old_memes = [m for m in json.load(open(os.path.join(ORIG, "memes.json"), encoding="utf-8")) if m["id"] == "mumu"]
    for m in old_memes:
        if m["id"] == "mumu":
            m["friends"] = [f for f in m.get("friends", []) if f not in ("xian", "zpbrqols")]
            rel = m.get("relations", {})
            rel.pop("zpbrqols", None)
            rel.pop("xian", None)
            # 第二天三位 AI 姐姐送他来上学（night.gd 的 _mumu）：学生卡换成新生
            gid = [a for a, b in FIXED_DESK.items() if b == "mumu"][0]
            g = info[gid]                             # 跟同桌（女神）同一个班
            m["name"] = "林木木"
            m["photo"] = "res://Art/memes/mumu_school.png"   # 从「我和 AI 姐姐」合照里抠出来的木木（Art/memes/mumu.png 留给开发人员页的头像）
            m["fields"] = ["林木木", "2026.10", "人类", "%s(%d)班 · 新生" % (g["grade"], g["cls"]), "困 88%"]
            m["file"] = ["班主任：%s" % g["teacher"], "AI 送来的 · 走读", "同桌：全校最美丽的女神"]
            m["friends"] = [gid] + [f for f in m["friends"] if f != gid]
            m.setdefault("relations", {})[gid] = "同桌"
            m["note"] = ["本游戏开发者。", "立绘和大部分代码", "都让 AI 做了，", "回来重新上学。"]

    add_twins(memes, roster)
    assert not any(banned(m["name"]) for m in memes), "名单里出现了不能用的名字"
    json.dump({p["id"]: dict(info[p["id"]], desk=desk.get(p["id"], "")) for p in people},
              open(LOCK, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    _pinyin_key(*[m["name"] for m in memes + old_memes])                   # 先一次转完，免得一个名字调一次 osascript
    memes = sorted(memes + old_memes, key=lambda m: _pinyin_key(m["name"]))   # 学生卡查询的名单按拼音首字母排（作者 2026-10-23）
    json.dump(memes, open(os.path.join(CAMPUS, "Data/memes.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    json.dump(roster + old_roster, open(os.path.join(CAMPUS, "Data/roster.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)

    # 别的数据里的问话也换成新说法
    for f in ("specials.json", "test_dummy.json", "test_visitors.json", "anomalies.json"):
        p = os.path.join(CAMPUS, "Data", f)
        s = open(p, encoding="utf-8").read()
        for a, b in Q.items():
            s = s.replace(a, b)
        open(p, "w", encoding="utf-8").write(s)
    print("档案 %d 条（其中人 %d），来访资料 %d 条" % (len(memes) + len(old_memes), len(memes), len(roster) + len(old_roster)))


if __name__ == "__main__":
    main()
