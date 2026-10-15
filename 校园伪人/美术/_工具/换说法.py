"""校园版：把热梗伪人的说法换成学校的（只换代码里引号中的字和数据里的字，注释不动）。
可以反复跑：换过的不会再换。换完打印每一处改动，人工看一遍。
用法：python3 换说法.py
"""
import os, re, glob

HERE = os.path.dirname(os.path.abspath(__file__))
CAMPUS = os.path.normpath(os.path.join(HERE, "../../campus"))

# 按顺序替换（长的在前）
MAP = [
    ("在老员工小铺", "在校门口小卖部"), ("老员工小铺", "校门口小卖部"), ("laoyuangong.shop/夜班专供", "木城一中 · 校门口小卖部"),
    ("夜班同事专供，明晚上班前送到", "值班专供，明晚上班前送到门卫室"),
    ("白班调令", "转正通知"),
    ("馆规（老员工手抄）", "校规（老员工手抄）"), ("馆规", "校规"),
    ("馆长考评", "校长考评"), ("馆长警告", "校长警告"), ("馆长通知", "校长通知"), ("馆长", "校长"),
    ("入馆申请单", "出入请假条"), ("申请单", "请假条"),
    ("档案馆", "学校"), ("档案科", "教务处"), ("档案室", "门卫室"),
    ("档案热度", "卡上体温"), ("档案情绪", "卡上情绪"), ("电话本（档案亲友）", "电话本"),
    ("打给档案里的亲友，问问本尊在哪。关系对不对，要靠它。", "打给同桌、班主任、宿管，问问本人在哪。"),
    ("点开，对准它测体温，和档案热度对照。", "点开，对准额头测体温，和学生卡上的体温对照。"),
    ("读它的情绪，和档案数值页的情绪对照。", "读它的情绪，和学生卡数值页的情绪对照。"),
    ("的档案里没有亲友。", "的学生卡上没有能打的电话。"),
    ("你们档案没写？", "你们学生卡上没写？"),
    ("去档案「", "去学生卡「"), ("和档案一样", "和学生卡一样"), ("对一对档案", "对一对学生卡"),
    ("走廊里没人", "校门口没人"), ("刚在走廊里", "刚在校门口"),
    ("已归档", "已放行"), ("渴望被归档", "渴望被放行"),
    ("封不了。封存系统认不出它。", "拦不住。门禁认不出它。"),
    ("封错的真梗", "拦错的真人"), ("封错 3 个真梗", "拦错 3 个真人"), ("封错的第一个真梗", "拦错的第一个真人"),
    ("封存过", "拦下过"), ("封存了", "拦下了"), ("一共封存", "一共拦下"), ("封存十个", "拦下十个"), ("封存", "拦下"),
    ("你封存了", "你拦下了"),
    ("第 %d 轮夜班结束", "第 %d 轮值班结束"), ("夜班交班单", "值班交班单"), ("夜班老手", "值班老手"), ("夜班之神", "门卫之神"),
    ("熬过第一个正式夜班", "熬过第一个正式值班的晚上"), ("值夜班的", "值班的"), ("夜班", "值班"),
    ("今夜快讯", "今晚快讯"), ("第 %d 夜", "第 %d 晚"), ("第 1 夜", "第 1 晚"), ("第一夜", "第一晚"), ("这么多个夜里", "这么多个晚上"),
    ("去商店", "去小卖部"),
    ("嫌梗图糊？", "嫌图糊？"), ("下一张梗图起变清晰", "下一张图起变清晰"),
    ("一晚封错", "一晚拦错"),
]

FILES = [f for f in glob.glob(os.path.join(CAMPUS, "Scenes/*.gd")) + glob.glob(os.path.join(CAMPUS, "Shared/*.gd"))
         if not re.search(r"(playthrough|curve_check|dev_panel|soak|hitch_check|story_check|_check|test)\.gd$", f)]
DATA = [os.path.join(CAMPUS, "Data", f) for f in ("story.json", "memes.json", "chapters.json")]
SKIP_LINES = {("archive_ui.gd", 'const TAB_NAMES := ["档案", "备注", "数值"]')}


def sub(s):
    for a, b in MAP:
        s = s.replace(a, b)
    return s


def main():
    changes = []
    for f in FILES:
        lines = open(f, encoding="utf-8").read().split("\n")
        for i, line in enumerate(lines):
            if line.lstrip().startswith("#") or (os.path.basename(f), line.strip()) in SKIP_LINES:
                continue
            new = re.sub(r'"((?:[^"\\]|\\.)*)"', lambda m: '"' + sub(m.group(1)) + '"', line)
            if new != line:
                changes.append((os.path.basename(f), i + 1, line.strip(), new.strip()))
                lines[i] = new
        open(f, "w", encoding="utf-8").write("\n".join(lines))
    for f in DATA:
        s = open(f, encoding="utf-8").read()
        new = re.sub(r'"((?:[^"\\]|\\.)*)"', lambda m: '"' + sub(m.group(1)) + '"', s)
        if new != s:
            changes.append((os.path.basename(f), 0, "", "（数据文件）"))
            open(f, "w", encoding="utf-8").write(new)
    for c in changes:
        print("%s:%d\n  - %s\n  + %s" % c)


if __name__ == "__main__":
    main()
