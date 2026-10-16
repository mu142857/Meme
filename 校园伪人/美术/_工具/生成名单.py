"""校园版的人：按 生成图/people.json（Codex 画图时写的）和 五官.json（同学入库.py 找的），
生成每个人的档案（campus/Data/memes.json）和来访资料（campus/Data/roster.json），
格式和热梗伪人的梗一样，游戏里的问话、仪器、电话、怪异都照常能用。

- 学生：姓名、班级（高一～高三，1～8 班）、入学年月、走读/住校、班主任、同桌（另一位同学，电话本里能打）、情绪、体温。
- 工作人员：职务、入职年月、工作证。
- 嘉豪、嘉欣：也是学生，档案里写着「隔壁班」，说话自以为很酷；嘉豪下雨不打伞。
- 热梗伪人的梗角色留着当彩蛋（每天最多来一个，见 Shared/visitor_gen.gd）。显某人换成 Maggie。
- 问话改成学校里的说法（「报上名来。」→「叫什么名字？哪个班的？」等），所有数据和代码里一起改。
名字、班级用固定种子随机，重跑结果一样。
用法：python3 生成名单.py（先跑 同学入库.py）
"""
import os, json, random

HERE = os.path.dirname(os.path.abspath(__file__))
CAMPUS = os.path.normpath(os.path.join(HERE, "../../campus"))
PEOPLE = os.path.normpath(os.path.join(HERE, "../生成图/people.json"))
POINTS = os.path.join(HERE, "五官.json")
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

SURNAMES = list("王李张刘陈杨黄赵吴周徐孙马朱胡郭何林罗高郑梁谢宋唐许韩冯邓曹彭曾萧田董潘袁蔡蒋余于杜叶程魏苏吕丁任沈姚卢傅钟姜崔谭陆汪范金石廖贾夏韦付方白邹孟熊秦邱江尹薛闫段雷侯龙史陶黎贺顾毛郝龚邵万钱严覃武戴莫孔向汤")
BOY = ["子豪", "浩然", "宇轩", "梓轩", "俊杰", "博文", "一鸣", "思远", "天佑", "皓宇", "明哲", "嘉懿", "晨阳", "子航", "奕辰", "泽宇", "雨泽", "铭轩", "睿", "强", "磊", "鹏", "凯", "旭", "昊天", "文博", "家乐", "志远", "立诚", "书恒"]
GIRL = ["欣怡", "梓涵", "诗涵", "雨桐", "可馨", "语嫣", "思琪", "佳怡", "若曦", "梦瑶", "一诺", "雨萱", "紫萱", "婉清", "心悦", "晓彤", "静怡", "安然", "子琪", "文静", "芊芊", "璐", "颖", "婷", "悦", "嘉琪", "沐晴", "听雨", "清禾", "知夏"]
TEACHERS = ["王老师", "李老师", "张老师", "刘老师", "陈老师", "周老师", "孙老师", "胡老师"]   # 1～8 班的班主任（每个年级一样）
GRADES = {"高一": "2026.09", "高二": "2025.09", "高三": "2024.09"}

WHY_DAY = ["回来拿作业，明天要交。", "晚自习落了东西在教室。", "宿舍门禁前回来。", "去医务室拿药。",
           "班主任让我回来一趟。", "物理竞赛加训，刚结束。", "篮球队训练完了，回宿舍。", "给同桌送伞。"]
WHY_STAFF = {"保安": "换班。", "保洁": "明早要打扫，先来准备。", "食堂师傅": "明天早饭要备料。", "送货员": "给食堂送货，单子在这。",
             "维修工": "三楼的灯坏了，来修。", "宿管阿姨": "查寝。", "校医": "有学生发烧，叫我来看看。", "老师": "回办公室批作业。",
             "体育老师": "器材室忘锁了。", "后勤": "检查水电。"}
MOODS = [("平静", "困"), ("困", "烦"), ("平静", "紧张"), ("开心", "困"), ("烦", "饿"), ("紧张", "困"), ("平静", "饿")]

MAGGIE = {
    "id": "maggie", "no": "0250", "name": "Maggie",
    "fields": ["Maggie", "2026.??", "人类", "美术担当", "专注 99%"],
    "file": ["口头禅：再改最后一版", "合法：本校全部立绘", "随身：数位笔、没削过的铅笔"],
    "note": ["本校美术担当。", "每个同学的样子", "都是她画的，", "谁不对她一眼就知道。"],
    "stats": ["情绪：专注99% 饿1%", "热度：36.6℃"],
    "sound": "", "photo": "", "friends": ["mumu"], "relations": {"mumu": "甲方"}, "kind": "人类",
}


def rekey(ans):
    return {Q.get(k, k): v for k, v in ans.items()}


def looks_of(p):
    """外貌问话：每一格的真话（Anomaly.LOOK_ORDER 里的格子）。"""
    ex = p.get("extras", [])
    out = {}
    if "眼镜" in ex or any("眼镜" in e for e in ex):
        out["眼睛"] = "戴眼镜，近视四百多度。"
    else:
        out["眼睛"] = "黑的，就是有点没睡醒。"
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


def main():
    rng = random.Random(20261015)
    people = json.load(open(PEOPLE, encoding="utf-8"))
    pts = json.load(open(POINTS, encoding="utf-8"))
    used_names = set()

    def name_for(gender):
        while True:
            n = rng.choice(SURNAMES) + rng.choice(BOY if gender == "男" else GIRL)
            if n not in used_names:
                used_names.add(n)
                return n

    students = [p for p in people if p["type"] in ("学生", "嘉豪", "嘉欣")]
    info = {}
    for p in people:
        pid = p["id"]
        d = {"name": name_for(p.get("gender", "男"))}
        if p["type"] == "工作人员":
            d["job"] = p.get("job", "后勤")
            d["date"] = "%d.%02d" % (rng.randint(2008, 2025), rng.randint(1, 12))
        else:
            # 校规：高一、高三穿蓝白，高二穿红白（嘉豪嘉欣一身黑，不按校服分）
            uni = p.get("uniform", "")
            grade = "高二" if uni == "红白" else (rng.choice(["高一", "高三"]) if uni == "蓝白" else rng.choice(list(GRADES)))
            cls = rng.randint(1, 8)
            d.update(grade=grade, cls=cls, date=GRADES[grade], teacher=TEACHERS[cls - 1],
                     board=rng.random() < 0.5, seat=rng.randint(1, 50))
        info[pid] = d
    # 同桌：同学之间两两配对（嘉豪嘉欣的同桌是普通同学）
    order = [p["id"] for p in students]
    rng.shuffle(order)
    desk = {}
    for i in range(0, len(order) - 1, 2):
        desk[order[i]], desk[order[i + 1]] = order[i + 1], order[i]

    memes, roster = [], []
    for p in people:
        pid, d, t = p["id"], info[p["id"]], p["type"]
        idle = "res://Art/memes/people/%s.png" % pid
        rain = "res://Art/memes/people/%s_rain.png" % pid
        m1, m2 = rng.choice(MOODS)
        pct = rng.choice([60, 70, 80, 90])
        lo = round(rng.uniform(36.2, 36.6), 1)
        if t == "工作人员":
            cls_text = d["job"]
            file_ = ["职务：%s" % d["job"], "工作证：有", "随身：%s" % ("钥匙串" if d["job"] in ("保安", "宿管阿姨", "维修工") else "手机、水杯")]
            note = ["%s，%s 年来学校。" % (d["job"], d["date"][:4]), "进出刷工作证。"]
            answers = {Q_NAME: "%s，学校的%s。" % (d["name"], d["job"]),
                       Q_DATE: "%s 年 %d 月来的，好多年了。" % (d["date"][:4], int(d["date"][5:])),
                       Q_FROM: rng.choice(["家里，就在附近。", "刚下夜班。", "从后门那边绕过来的。"]),
                       Q_WHY: WHY_STAFF.get(d["job"], "有点事。")}
            form_from = "教职工"
            friends, rel = [], {}
        else:
            cls_text = "%s(%d)班" % (d["grade"], d["cls"])
            board = "住校" if d["board"] else "走读"
            carry = {"嘉豪": "手机、耳机", "嘉欣": "手机、镜子"}.get(t, rng.choice(["学生卡、水杯", "学生卡、饭卡", "学生卡、作业本", "学生卡、钥匙"]))
            file_ = ["班主任：%s" % d["teacher"], "%s · %d 号" % (board, d["seat"]), "随身：%s" % carry]
            if t == "嘉豪":
                note = ["隔壁班的。", "帽子、口罩从来不摘，", "自己觉得很帅。"]
            elif t == "嘉欣":
                note = ["隔壁班的。", "一身黑，口罩不摘，", "觉得自己很酷。"]
            else:
                note = ["%s学生，%s。" % (cls_text, board), "同桌：%s" % info.get(desk.get(pid, ""), {}).get("name", "无")]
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
                           Q_WHY: rng.choice(WHY_DAY)}
            form_from = board
            friends = [desk[pid]] if pid in desk else []
            rel = {desk[pid]: "同桌"} if pid in desk else {}
        memes.append({
            "id": pid, "no": "%02d%02d" % (d.get("cls", 0), d.get("seat", rng.randint(1, 99))), "name": d["name"],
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

    # 梗角色：留着当彩蛋，问话换成新说法
    old_roster = json.load(open(os.path.join(ORIG, "roster.json"), encoding="utf-8"))
    for r in old_roster:
        r["answers"] = rekey(r.get("answers", {}))
        r["meme_cameo"] = True
    old_memes = json.load(open(os.path.join(ORIG, "memes.json"), encoding="utf-8"))
    for m in old_memes:
        if m["id"] == "mumu":
            m["friends"] = ["maggie" if f == "xian" else f for f in m.get("friends", [])]
            rel = m.get("relations", {})
            if "xian" in rel:
                rel.pop("xian")
                rel["maggie"] = "画师大人"
            # 第二天三位 AI 姐姐送他来上学（night.gd 的 _mumu）：学生卡换成新生
            m["fields"] = ["小名是木木", "2026.10", "人类", "新生 · 未分班", "困 88%"]
            m["file"] = ["班主任：还没分", "AI 送来的 · 走读", "随身：无糖可乐、笔记本"]
            m["note"] = ["本游戏开发者。", "立绘和大部分代码", "都让 AI 做了，", "回来重新上学。"]
    old_memes = [MAGGIE if m["id"] == "xian" else m for m in old_memes]

    json.dump(memes + old_memes, open(os.path.join(CAMPUS, "Data/memes.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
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
