"""伞柄对中：Codex 把伞缩小画进画布时，伞面整个偏到一边，手握的伞柄不在伞面正中（像伞柄插在伞边上）。
这个脚本只挪伞面，不动人、手和伞柄：
1. 把正常版和下雨版对齐（下雨版常常整体高了一截），两张一减，下雨版多出来的东西 = 伞（和雨衣、雨滴）。
2. 伞面：多出来的东西里，最上面那一大块；伞沿 = 伞面最宽那一行往下、宽度掉到一半的地方。
3. 伞柄：伞沿下面多出来的、细长竖着的那一条，取它的 x。
4. 伞面左右平移，让伞面中心（伞沿最左和最右的中点）落在伞柄正上方；放不进画布就以伞柄为中线缩小（伞沿高度不变）。
   伞面挪走后空出来的地方用正常版补回（多半是透明的）。
   人在伞前面，挡住伞面的头发照原样。
只处理伞面完整在画布里的（伞面碰到画布边的挪了会露出切口，不动）；伞柄已经在正中（差不到 2% 画布宽）的不动。
输出 生成图/<id>_rain_fix.png（不覆盖 Codex 原图），同学入库.py 优先用它。检查图存在系统临时文件夹。
用法：python3 伞柄对中.py（再跑 同学入库.py、生成名单.py）
"""
import os, json, tempfile
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "../生成图"))
CHECK = os.path.join(tempfile.gettempdir(), "伞柄对中检查.png")   # 看一眼就扔的检查图，不放进项目
V2 = {"student_%03d" % i for i in range(1, 7)}
MIN_SHIFT = 0.02        # 伞面中心和伞柄差不到画布宽这么多就不挪
EDGE = 12               # 伞面离画布左右边至少留这么多像素


def stem(pid):
    return pid + ("_v2" if pid in V2 else "")


def offset(normal, rain):
    """下雨版相对正常版整体挪了多少（拿正常版胸口以下那一截去下雨版里找）。"""
    import cv2
    g = lambda a: cv2.cvtColor(a[..., :3].astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32)
    h, w = normal.shape[:2]
    y0, y1, x0, x1 = int(h * 0.55), int(h * 0.85), int(w * 0.2), int(w * 0.8)
    tpl = g(normal)[y0:y1, x0:x1]
    R = 100
    area = g(rain)[max(0, y0 - R):min(h, y1 + R), max(0, x0 - R):min(w, x1 + R)]
    r = cv2.matchTemplate(area, tpl, cv2.TM_CCOEFF_NORMED)
    _, score, _, loc = cv2.minMaxLoc(r)
    return loc[0] - (x0 - max(0, x0 - R)), loc[1] - (y0 - max(0, y0 - R)), score


def shift(a, dx, dy):
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
    xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
    out[yd, xd] = a[ys, xs]
    return out


def fix(pid):
    normal = np.asarray(Image.open(os.path.join(SRC, stem(pid) + ".png")).convert("RGBA")).astype(int)
    rain = np.asarray(Image.open(os.path.join(SRC, stem(pid) + "_rain.png")).convert("RGBA")).astype(int)
    h, w = rain.shape[:2]
    dx, dy, score = offset(normal, rain)
    base = shift(normal, dx, dy)                                   # 正常版挪到和下雨版对齐
    diff = np.abs(rain[..., :3] - base[..., :3]).sum(-1)
    extra = (rain[..., 3] > 40) & ((diff > 80) | (base[..., 3] < 40))
    raw = extra.copy()                                             # 没去噪的：伞骨、描边这些细线也在里面
    extra = ndimage.binary_opening(extra, iterations=2)
    lab, n = ndimage.label(extra)
    if n == 0:
        return None
    sizes = ndimage.sum(extra, lab, range(1, n + 1))
    big = [i + 1 for i in range(n) if sizes[i] > h * w * 0.01]
    if not big:
        return None
    canopy_id = min(big, key=lambda i: np.nonzero(lab == i)[0].min())   # 最上面那一大块
    comp = lab == canopy_id
    ys, xs = np.nonzero(comp)
    # 伞沿：每一行最左到最右的跨度；伞面很宽，伞柄只有几像素宽，跨度掉到最宽的 25% 以下就是伞面到底了
    span = np.zeros(h)
    for y in np.unique(ys):
        row = np.nonzero(comp[y])[0]
        span[y] = row.max() - row.min()
    widest = int(np.argmax(span))
    rows = np.arange(h)
    below = rows[(rows > widest) & (span < span[widest] * 0.25)]
    rim = int(below.min()) - 1 if len(below) else int(ys.max())
    canopy = comp.copy()
    canopy[rim + 2:] = False
    cys, cxs = np.nonzero(canopy)
    left, right, top = cxs.min(), cxs.max(), cys.min()
    if left <= 2 or right >= w - 3 or top <= 2:
        return {"skip": "伞面碰到画布边"}
    # 伞柄：伞沿下面 extra 里细长的竖条（每一列连续很多行都是 extra，但很窄）
    band = extra[rim + 6:min(h, rim + int(h * 0.25))]
    col = band.sum(0).astype(float)
    if col.max() < 20:
        return {"skip": "找不到伞柄"}
    stick_x = int(np.argmax(ndimage.uniform_filter1d(col, 5)))
    center = (left + right) / 2
    move = int(round(stick_x - center))
    if abs(move) < w * MIN_SHIFT:
        return {"skip": "伞柄已经在中间（差 %d 像素）" % move}
    # 伞面以伞柄为中线：放不下就缩小（伞沿高度不变，伞柄顶在伞面正中）
    half = max(center - left, right - center)
    k = min(1.0, (stick_x - EDGE) / half, (w - EDGE - stick_x) / half)
    out = rain.copy()
    # 伞面挪走：伞面周围一圈的细线（伞骨尖、描边）一起带走；空出来的地方用对齐后的正常版补（多半是透明）
    gone = ndimage.binary_dilation(canopy, iterations=6) & raw
    gone[rim + 8:] = False
    out[gone] = base[gone]
    # 伞面里被头挡住的那块：每一行伞面最左到最右之间、本来是人的像素，用伞面颜色补上（挪开后不露缺口）
    whole = canopy.copy()
    for y in range(top, rim + 2):
        xs_row = np.nonzero(canopy[y])[0]
        if len(xs_row):
            whole[y, xs_row.min():xs_row.max() + 1] = True
    hole = whole & ~canopy
    hole = ndimage.binary_closing(hole, iterations=2) & whole
    inner = rain[canopy & (np.arange(h)[:, None] > top + (rim - top) * 0.5)][:, :3]
    fill = np.median(inner, 0) if len(inner) else np.array([40, 40, 48])
    src = rain.copy()
    src[hole, :3] = fill
    src[hole, 3] = 255
    keep = canopy | hole | (ndimage.binary_dilation(canopy, iterations=6) & raw & whole)
    cut = src[top:rim + 2, left:right + 1].copy()
    cut[~keep[top:rim + 2, left:right + 1]] = 0
    piece = Image.fromarray(cut.astype(np.uint8), "RGBA")
    pw, ph = max(1, int(piece.width * k)), max(1, int(piece.height * k))
    piece = piece.resize((pw, ph), Image.LANCZOS)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    layer.alpha_composite(piece, (int(round(stick_x - (center - left) * k)), rim + 2 - ph))
    # 伞面在人后面：先放伞，再把人（下雨版里不是伞面的部分，包括手和伞柄）盖上去
    layer.alpha_composite(Image.fromarray(out.astype(np.uint8), "RGBA"))
    move = int(round(stick_x - center))
    return {"img": layer, "scale": round(k, 2), "move": move, "stick": stick_x, "center": center, "rim": rim, "score": round(score, 2)}


def main():
    people = json.load(open(os.path.join(SRC, "people.json"), encoding="utf-8"))
    shots, report = [], {}
    for p in people:
        pid = p["id"]
        if p.get("rain") not in ("撑伞", "黑伞") or not os.path.exists(os.path.join(SRC, stem(pid) + "_rain.png")):
            continue
        r = fix(pid)
        out = os.path.join(SRC, stem(pid) + "_rain_fix.png")
        if r is None or "skip" in r:
            if os.path.exists(out):
                os.remove(out)
            print("不动", pid, (r or {}).get("skip", "抠不出伞"))
            continue
        r["img"].save(out)
        report[pid] = {"move": r["move"], "scale": r["scale"]}
        print("对中", pid, "伞面挪了", r["move"], "像素，缩到", r["scale"])
        before = Image.open(os.path.join(SRC, stem(pid) + "_rain.png")).convert("RGBA").crop((0, 0, 1024, 1000)).resize((205, 200))
        after = r["img"].crop((0, 0, 1024, 1000)).resize((205, 200))
        shots.append((pid, before, after))
    json.dump(report, open(os.path.join(SRC, "伞柄对中.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if shots:
        sheet = Image.new("RGBA", (420 * 3, ((len(shots) + 2) // 3) * 216), (60, 60, 60, 255))
        d = ImageDraw.Draw(sheet)
        for i, (pid, a, b) in enumerate(shots):
            x, y = (i % 3) * 420, (i // 3) * 216
            for k, im in enumerate((a, b)):
                bg = Image.new("RGBA", im.size, (90, 110, 95, 255))
                bg.alpha_composite(im)
                sheet.paste(bg, (x + k * 207, y))
            d.text((x + 3, y + 202), pid + "  原图 → 对中", fill=(255, 255, 255, 255))
        sheet.convert("RGB").save(CHECK)


if __name__ == "__main__":
    main()
