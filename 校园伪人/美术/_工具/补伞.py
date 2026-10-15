"""补伞：Codex 画的伞几乎每把都比画布宽，左右或上面被切掉了（游戏里是一道直直的切口）；
有的人还缺下雨版（Codex 额度用完了）。这个脚本用 Codex 自己画的伞，给所有撑伞的人换上一把完整的伞。

1. 伞：挑几张左半边和伞尖都完整的下雨版，拿下雨版减正常版抠出伞面；以伞尖为中线，左半边镜像到右边，拼成一把完整对称的伞。
   头挡住的那几列，伞里面用伞里面的颜色补上，伞沿的高度按两边插值（伞在人后面，补上是为了换了人头型不同时不露底）。
2. 贴伞：按两眼的位置和间距把伞缩放、对准头顶，放在人后面；伞太宽就缩到放得进画布，伞顶出了画布就整把往下挪。
   伞柄从伞尖往下画一根，大半被头挡住，看着像伞搭在肩上。
3. 输出（不覆盖 Codex 的原图）：生成图/<id>_rain_fix.png（同学入库.py 优先用它）；
   生成图/补伞.json 记下哪些人补了、用的哪把伞（生成名单.py 按这个把雨具记成「撑伞」）。
给谁补：people.json 里雨具是「撑伞」「黑伞」的、或者根本没有下雨版的（嘉豪不打伞，不补）。
用法：python3 补伞.py（再跑 同学入库.py、生成名单.py）
"""
import os, json, importlib.util
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "../生成图"))
V2 = {"student_%03d" % i for i in range(1, 7)}
DONORS = ["student_028", "staff_010", "student_004"]   # 左半边和伞尖都完整的几把（颜色各不一样）
DARK = ["staff_010", "student_028"]                                  # 黑伞（嘉欣）用这几把
MAX_W = 0.88         # 伞宽占画布宽的多少
TOP_MARGIN = 10      # 伞顶离画布上边至少留这么多像素（1024 宽的图）

_spec = importlib.util.spec_from_file_location("ruku", os.path.join(HERE, "同学入库.py"))
ruku = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ruku)
_POINTS = json.load(open(os.path.join(HERE, "五官.json"), encoding="utf-8")) if os.path.exists(os.path.join(HERE, "五官.json")) else {}


def stem(pid):
    return pid + ("_v2" if pid in V2 else "")


def load(path):
    return np.asarray(Image.open(path).convert("RGBA"))


def anchor(img, pid=None):
    """两眼中点和眼距（原图坐标）。入过库的用 五官.json 里标好的，新人自动找。"""
    k = img.shape[1] / ruku.W
    e = _POINTS.get("res://Art/memes/people/%s.png" % pid, {}).get("eyes") if pid else None
    if not e:
        small = Image.fromarray(img).resize((ruku.W, ruku.H), Image.LANCZOS)
        e = (ruku.face_points(small) or {}).get("eyes")
    if not e:
        return None
    return ((e[0][0] + e[1][0]) / 2 * ruku.W * k, (e[0][1] + e[1][1]) / 2 * ruku.H * k, (e[1][0] - e[0][0]) * ruku.W * k)


def umbrella(pid):
    """一把完整对称的伞（RGBA 数组，裁到伞的大小）和伞尖那一列在伞图里的 x。"""
    base = load(os.path.join(SRC, stem(pid) + ".png")).astype(int)
    rain = load(os.path.join(SRC, stem(pid) + "_rain.png")).astype(int)
    diff = np.abs(rain[..., :3] - base[..., :3]).sum(-1)
    m = (rain[..., 3] > 40) & ((diff > 90) | (base[..., 3] < 40))
    m = ndimage.binary_opening(m, iterations=2)
    lab, n = ndimage.label(m)
    sizes = ndimage.sum(m, lab, range(1, n + 1))
    canopy = lab == int(np.argmax(sizes)) + 1
    ys, xs = np.nonzero(canopy)
    tip_y = ys.min()
    tip_x = int(np.median(xs[ys <= tip_y + 3]))
    left = xs.min()
    h, w = canopy.shape
    # 伞沿：每一列伞面最低的点；被人挡住的列（伞面下面紧挨着就是人）按两边插值
    rim = np.full(w, -1)
    blocked = np.zeros(w, bool)
    for x in range(left, tip_x + 1):
        col = np.nonzero(canopy[:, x])[0]
        if len(col):
            y = col.max()
            rim[x] = y
            blocked[x] = y + 3 < h and base[y + 3, x, 3] > 40
        else:
            blocked[x] = True
    good = np.nonzero((rim >= 0) & ~blocked)[0]
    good = good[(good >= left) & (good <= tip_x)]
    for x in range(left, tip_x + 1):
        if blocked[x] or rim[x] < 0:
            rim[x] = int(np.interp(x, good, rim[good]))
    # 伞里面的颜色：伞沿往上一点的伞面像素
    samples = []
    for x in good[:: max(1, len(good) // 40)]:
        a, b = max(rim[x] - 30, 0), max(rim[x] - 8, 0)
        seg = rain[a:b, x]
        seg = seg[canopy[a:b, x]]
        if len(seg):
            samples.append(seg[:, :3])
    fill = np.median(np.concatenate(samples), 0) if samples else np.array([40, 40, 48])
    # 左半边：伞面像素照抄，被挡住的补颜色
    half = np.zeros((h, tip_x - left + 1, 4), np.uint8)
    for x in range(left, tip_x + 1):
        col = np.nonzero(canopy[:, x])[0]
        top = col.min() if len(col) else rim[x]
        for y in range(top, rim[x] + 1):
            if canopy[y, x]:
                half[y, x - left] = rain[y, x]
            else:
                half[y, x - left, :3] = fill
                half[y, x - left, 3] = 255
    full = np.concatenate([half, half[:, ::-1][:, 1:]], 1)   # 以伞尖那一列为中线镜像
    rows = np.nonzero(full[..., 3].any(1))[0]
    return full[rows.min():rows.max() + 1], tip_x - left


def paste(person, umb, pid):
    a = anchor(person, pid)
    if a is None:
        return None
    img, tx = umb
    h, w = person.shape[:2]
    k = w * MAX_W / img.shape[1]                                     # 伞宽 = 画布宽的 MAX_W（和 Codex 画的伞差不多大，只是不出画布）
    uw, uh = int(img.shape[1] * k), int(img.shape[0] * k)
    um = Image.fromarray(img).resize((uw, uh), Image.LANCZOS)
    x0 = max(4, min(w - uw - 4, int(a[0] - tx * k)))                # 伞尖对准两眼中点
    cols = person[:, max(0, int(a[0] - a[2])):int(a[0] + a[2]), 3]   # 头顶：两眼中间这一段，头发实心（不透明超过 60%）的第一行
    head_top = int(np.argmax((cols > 40).mean(1) > 0.6))          # （翘起来的几根头发不算，不然伞会飘在半空）
    y0 = max(TOP_MARGIN, int(head_top + a[2] * 0.55 - uh))         # 伞沿压到头顶下面半个眼距（藏在头后面）
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    sx = x0 + int(tx * k)                                           # 伞柄：伞尖往下，被头挡住大半
    d.line([(sx, y0 + uh // 2), (sx, int(a[1] + a[2] * 1.5))], fill=(40, 38, 42, 255), width=max(4, int(a[2] * 0.06)))
    layer.alpha_composite(um, (x0, y0))
    layer.alpha_composite(Image.fromarray(person))                  # 人在伞前面
    return layer


def main():
    people = json.load(open(os.path.join(SRC, "people.json"), encoding="utf-8"))
    umbs = {d: umbrella(d) for d in DONORS}
    report = {}
    for i, p in enumerate(people):
        pid = p["id"]
        base_path = os.path.join(SRC, stem(pid) + ".png")
        if not os.path.exists(base_path) or p.get("type") == "嘉豪":
            continue
        has_rain = os.path.exists(os.path.join(SRC, stem(pid) + "_rain.png"))
        if has_rain and p.get("rain") not in ("撑伞", "黑伞"):
            continue                                                # 雨衣、拉帽子的：Codex 画的是完整的
        pool = DARK if p.get("type") == "嘉欣" or p.get("rain") == "黑伞" else DONORS
        donor = pool[i % len(pool)]
        img = paste(load(base_path), umbs[donor], pid)
        if img is None:
            print("找不到眼睛，跳过", pid)
            continue
        out = os.path.join(SRC, stem(pid) + "_rain_fix.png")
        img.save(out)
        report[pid] = {"file": os.path.basename(out), "donor": donor, "was": "伞被切掉了" if has_rain else "没有下雨版"}
        print("补好", os.path.basename(out), report[pid]["was"])
    json.dump(report, open(os.path.join(SRC, "补伞.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
