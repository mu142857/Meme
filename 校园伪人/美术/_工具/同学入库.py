"""把 Codex 画的人（生成图/）放进校园版工程，顺便找出眼睛和嘴的位置。

1. 缩小：1024×1536 → 512×768，存到 campus/Art/memes/people/<id>.png 和 <id>_rain.png
   （放在 Art/memes 下面，美术/_工具/预算图.gd 会顺带算切边和档案缩略图）。
   student_001～006 用 _v2 那版（第一版是按旧提示词画的：有染发、戴耳机的）。
2. 五官：在脸上找两只眼睛（深色的瞳孔块）和嘴（脸下半部正中的深色小块），
   写进 美术/_工具/五官.json：{图的 res 路径: {"eyes": [[x, y, 半径], ...], "mouth": [x, y, 宽, 高]}}，
   坐标都是贴图坐标 0～1，半径按宽度算（和梗图的 points 一样，见 Shared/visitor_fx.gdshader）。
   五官.json 里手改过的（"manual": true）不会被覆盖。
3. 检查图：每个人的脸放大，画上找到的眼睛（绿圈）和嘴（红框），存到系统临时文件夹（不放进项目）。
用法：python3 同学入库.py
"""
import os, glob, json, tempfile
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "../生成图"))
DST = os.path.normpath(os.path.join(HERE, "../../campus/Art/memes/people"))
POINTS = os.path.join(HERE, "五官.json")
SHEET = os.path.join(tempfile.gettempdir(), "五官检查.png")   # 看一眼就扔的检查图，不放进项目
W, H = 512, 768
V2 = {"student_%03d" % i for i in range(1, 7)}
ISLANDS = {"ousikai"}  # 背景没抠干净（四角有半透明的黑块，和人不连着）：入库时把碰到画布边、又不是人身上的块去掉
SKIP = set()   # 不入库的 id（草稿、被打回的图）；久玲芭 05:21 重画成半身了，已经拿出去（2026-10-23）


def people():
    known = {p["id"] for p in json.load(open(os.path.join(SRC, "people.json"), encoding="utf-8"))}   # 只要名单上的人（草稿图不进）
    ids = sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(SRC, "*.png"))
                 if "_rain" not in f and "_v2" not in f and "_squat" not in f)   # 嘉豪蹲姿另做
    ids = [i for i in ids if i in known and i not in SKIP]
    return ids


def source(pid, rain):
    stem = pid + ("_v2" if pid in V2 else "") + ("_rain" if rain else "")
    return os.path.join(SRC, stem + ".png")


## 自动找不准的，手标（512×768 图上的像素）：眼睛 [x, y]、嘴 [x, y, 宽, 高]（没写嘴的沿用自动找的）。
## 口罩挡着的没有嘴。看检查图（入库时打印的路径）发现不对就加在这里。
MANUAL = {
    # 2026-10-23 正式版前最后一批（自动找的眼睛跑到别处或没找到）
    "zhangwei": {"eyes": None, "mouth": [260, 360, 47, 10]},                              # 嘴在胡子下面那条线
    "biantongtong": {"eyes": [[248, 275], [301, 261]], "mouth": [281, 320, 20, 8]},       # 1:1 画布（768 宽）：x 按 512 宽换算过（×2/3）
    "luomate": {"eyes": [[233, 295], [298, 292]], "mouth": [267, 366, 20, 6]},
    "biantongtong_rain": {"eyes": [[189, 374], [230, 359]], "mouth": [217, 405, 20, 6]},  # 下雨版画布加宽、人缩小，自动对不上；同样 ×2/3
    "student_082": {"eyes": [[213, 294], [299, 294]], "mouth": [260, 364, 21, 6]},
    "student_084": {"eyes": [[207, 297], [297, 282]], "mouth": [280, 347, 30, 8]},
    "student_085": {"eyes": [[208, 292], [309, 287]], "mouth": [270, 354, 31, 8]},
    "student_087": {"eyes": [[213, 294], [301, 294]], "mouth": [260, 370, 23, 6]},
    "ousikai": {"eyes": [[215, 205], [300, 190]], "mouth": [272, 252, 70, 30]},           # 新形象（2026-10-23）：笑眯眼、眼镜
    "gaoxiaoxing": {"eyes": [[257, 157], [335, 177]], "mouth": [280, 233, 70, 25]},       # 新形象（2026-10-23）：歪头、叼烟
    "jiahao_01": {"eyes": [[224, 294], [300, 279]]},
    "jiahao_02": {"eyes": [[214, 282], [294, 268]]},
    "jiahao_03": {"eyes": [[220, 283], [298, 274]]},
    "jiahao_04": {"eyes": [[222, 286], [299, 272]]},
    "jiaxin_01": {"eyes": [[222, 332], [303, 327]]},
    "jiaxin_02": {"eyes": [[222, 325], [304, 329]]},
    "jiaxin_03": {"eyes": [[218, 351], [303, 341]]},
    "jiaxin_04": {"eyes": [[224, 316], [307, 321]]},
    "staff_003": {"eyes": [[225, 290], [303, 286]], "mouth": [265, 351, 30, 8]},
    "staff_005": {"eyes": None, "mouth": [260, 334, 28, 7]},           # 自动找的嘴落在胡子上
    "staff_008": {"eyes": [[224, 280], [289, 269]], "mouth": [259, 338, 28, 8]},
    "student_002": {"eyes": None, "mouth": [260, 437, 14, 6]},
    "student_029": {"eyes": None, "mouth": [262, 342, 14, 6]},          # 自动找的落在下巴轮廓上
    "student_009": {"eyes": [[223, 331], [303, 326]]},
    "student_011": {"eyes": [[222, 334], [302, 321]]},
    "student_025": {"eyes": [[230, 304], [297, 298]], "mouth": [267, 357, 18, 7]},
    "student_041": {"eyes": [[223, 267], [288, 275]], "mouth": [258, 321, 30, 8]},   # 第二批：皮肤黑一点，自动找不到脸
    "student_042": {"eyes": None, "mouth": [252, 338, 18, 7]},
    "student_047": {"eyes": [[221, 281], [295, 269]], "mouth": [265, 338, 24, 8]},
    "student_059": {"eyes": [[218, 292], [305, 290]], "mouth": [271, 350, 22, 7]},   # 黑框眼镜被当成了眼睛
    "gugu_tomori": {"eyes": None, "mouth": [288, 340, 64, 42]},
    "gugu_admin": {"eyes": None, "mouth": [302, 322, 22, 26]},
    "zhuangzhuang": {"eyes": None, "mouth": [258, 330, 110, 60]},
    "laoda": {"eyes": [[246, 135], [309, 130]], "mouth": [286, 210, 30, 14]},
    "chengjisiji": {"eyes": [[221, 185], [291, 180]], "mouth": [256, 225, 40, 12]},
    "student_057": {"eyes": [[232, 314], [309, 297]], "mouth": [305, 379, 18, 7]},   # 自动找的落在眉毛上
}
## 2.0（2026-10-24）：061～080 那批 768×768 的图、几个特殊人物、叶倩的点整个错了（眼睛标在头发、脖子上），
## 直接在 五官.json 里手改并标了 "manual": true（这里的坐标按 512 宽换算，768 宽的图不适用），重跑不会覆盖。
EYE_R = 10              # 手标的眼睛半径（像素）
SQUAT_EYES = {          # 嘉豪蹲姿两只眼睛（512×768 图上的像素；下雨版同一个姿势，照抄）
    "jiahao_01": [[231, 260], [288, 242]],
    "jiahao_02": [[243, 258], [309, 248]],
    "jiahao_03": [[238, 235], [287, 225]],      # 2.0 重标：原来的点落在口罩上
    "jiahao_04": [[229, 247], [283, 237]],
}
SQUAT_EYES_RAIN = {     # 下雨版姿势和正常版对不上的，单独手标（2.0）
    "jiahao_03": [[232, 220], [288, 210]],
    "jiahao_04": [[238, 253], [297, 240]],
}


def _manual(pid, auto):
    m = MANUAL.get(pid)
    if m is None:
        return auto
    out = {"eyes": [[round(x / W, 3), round(y / H, 3), round(EYE_R / W, 3)] for x, y in m["eyes"]]} \
        if m.get("eyes") else {"eyes": auto.get("eyes", [])}               # eyes 写 None：眼睛用自动找的
    if "mouth" in m:
        x, y, w, h = m["mouth"]
        out["mouth"] = [round(x / W, 3), round(y / H, 3), round(w / W, 3), round(h / H, 3)]
    elif "mouth" in auto and not pid.startswith(MASKED):
        out["mouth"] = auto["mouth"]
    out["_face"] = auto.get("_face")
    return out


MASKED = ("jiahao_", "jiaxin_")


## 下雨版里人相对正常版怎么变了：缩放 s 和平移 (tx, ty)，正常版的点 (x, y) 在下雨版里是 (s·x + tx, s·y + ty)（像素）。
## Codex 第二批下雨版整体高了一截；重画伞的那批（2026-10-17）还把人缩小、挪到伞柄旁边。
## 先拿两张图的特征点配对（SIFT + RANSAC，只算缩放和平移），配不上再退回到只找平移（两眼一带的模板比对）。
def _face_offset(normal, rain, p):
    import cv2
    g = lambda im: cv2.cvtColor(np.asarray(_on_gray(im)), cv2.COLOR_RGB2GRAY)
    a, b = g(normal), g(rain)
    sift = cv2.SIFT_create()
    ka, da = sift.detectAndCompute(a, None)
    kb, db = sift.detectAndCompute(b, None)
    if da is not None and db is not None and len(ka) > 20 and len(kb) > 20:
        m = cv2.BFMatcher().knnMatch(da, db, k=2)
        good = [x[0] for x in m if len(x) == 2 and x[0].distance < 0.7 * x[1].distance]
        if len(good) >= 20:
            pa = np.float32([ka[x.queryIdx].pt for x in good])
            pb = np.float32([kb[x.trainIdx].pt for x in good])
            M, inl = cv2.estimateAffinePartial2D(pa, pb, method=cv2.RANSAC, ransacReprojThreshold=3.0)
            if M is not None and inl is not None and inl.sum() >= 15:
                sc = float(np.hypot(M[0, 0], M[1, 0]))
                if 0.3 < sc < 1.5:
                    return (sc, float(M[0, 2]), float(M[1, 2]))
    # 退回：只找平移
    e = p["eyes"]
    cx, cy = (e[0][0] + e[1][0]) / 2 * W, (e[0][1] + e[1][1]) / 2 * H
    sep = max((e[1][0] - e[0][0]) * W, 30)
    x0, x1 = int(cx - sep), int(cx + sep)
    y0, y1 = int(cy - sep * 0.5), int(cy + sep * 0.9)
    tpl = a.astype(np.float32)[y0:y1, x0:x1]
    R = 40
    area = b.astype(np.float32)[max(0, y0 - R):y1 + R, max(0, x0 - R):x1 + R]
    if tpl.size == 0 or area.shape[0] < tpl.shape[0] or area.shape[1] < tpl.shape[1]:
        return (1.0, 0.0, 0.0)
    r = cv2.matchTemplate(area, tpl, cv2.TM_CCOEFF_NORMED)
    _, score, _, loc = cv2.minMaxLoc(r)
    if score < 0.5:
        return (1.0, 0.0, 0.0)
    return (1.0, float(loc[0] - (x0 - max(0, x0 - R))), float(loc[1] - (y0 - max(0, y0 - R))))


## 加宽画布的下雨版：人被 Codex 重画、缩放、挪到伞柄旁边。拿正常版两眼到嘴那一块，缩放 0.45～1.1 倍在下雨版里找，
## 找到以后把正常版的五官按同样的缩放和平移换算过去，再除以这张图自己的宽高（贴图坐标 0～1）。
def _wide_points(normal, rain, p):
    import cv2
    g = lambda im: cv2.cvtColor(np.asarray(_on_gray(im)), cv2.COLOR_RGB2GRAY).astype(np.float32)
    a, b = g(normal), g(rain)
    e = p["eyes"]
    cx, cy = (e[0][0] + e[1][0]) / 2 * W, (e[0][1] + e[1][1]) / 2 * H
    sep = max((e[1][0] - e[0][0]) * W, 30)
    x0, x1 = int(cx - sep * 1.1), int(cx + sep * 1.1)
    y0, y1 = int(cy - sep * 0.6), int(cy + sep * 1.3)
    tpl0 = a[y0:y1, x0:x1]
    best = None
    for sc in np.arange(0.45, 1.12, 0.03):
        tpl = cv2.resize(tpl0, (max(8, int(tpl0.shape[1] * sc)), max(8, int(tpl0.shape[0] * sc))))
        if tpl.shape[0] >= b.shape[0] or tpl.shape[1] >= b.shape[1]:
            continue
        r = cv2.matchTemplate(b, tpl, cv2.TM_CCOEFF_NORMED)
        _, score, _, loc = cv2.minMaxLoc(r)
        if best is None or score > best[0]:
            best = (score, sc, loc)
    score, sc, loc = best
    tx, ty = loc[0] - x0 * sc, loc[1] - y0 * sc
    rw, rh = rain.size
    eyes = []
    lum = cv2.GaussianBlur(b, (0, 0), 2)
    for q in e:                                 # 换算出的位置附近找最暗的一块（瞳孔），吸过去：重画的眼睛形状不完全一样
        ex, ey, er = q[0] * W * sc + tx, q[1] * H * sc + ty, max(q[2] * W * sc, 4)
        R = int(er * 0.9)                       # 只在眼睛本身范围里吸，不然会吸到眉毛、眼眶的黑线上
        x0w, y0w = max(0, int(ex - R)), max(0, int(ey - R))
        win = lum[y0w:int(ey + R) + 1, x0w:int(ex + R) + 1]
        if win.size:
            m = win < np.percentile(win, 15)    # 最暗的一小撮的中心（瞳孔），比单个最暗点稳
            ys_, xs_ = np.nonzero(m)
            ex, ey = x0w + xs_.mean(), y0w + ys_.mean()
        eyes.append([round(ex / rw, 3), round(ey / rh, 3), round(q[2] * W * sc / rw, 3)])
    out = {"eyes": eyes,
           "_shift": [round(float(sc), 3), round(float(tx)), round(float(ty)), round(float(score), 2)],
           # 游戏里换成这张图时，按正常版的大小和位置放（CctvFeed._place）：正常版画布在这张图里的左上角和缩放，都按这张图的比例记
           "frame": [round(float(tx) / rw, 4), round(float(ty) / rh, 4), round(float(sc) * W / rw, 4), round(float(sc) * H / rh, 4)]}
    if "mouth" in p:
        m = p["mouth"]
        out["mouth"] = [round((m[0] * W * sc + tx) / rw, 3), round((m[1] * H * sc + ty) / rh, 3), round(m[2] * W * sc / rw, 3), round(m[3] * H * sc / rh, 3)]
    return out


def _drop_islands(img):
    """去掉碰到画布边、又不是人的那些不透明块（Codex 抠图剩下的背景）。人是最大的那块；雨滴不碰边，留着。"""
    a = np.array(img)
    lab, n = ndimage.label(a[..., 3] > 16)
    if n <= 1:
        return img
    body = 1 + int(np.argmax(ndimage.sum(np.ones(lab.shape), lab, range(1, n + 1))))
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0, body}
    near = ndimage.binary_dilation(lab == body, iterations=3)
    drop = (np.isin(lab, list(edge)) | (a[..., 3] <= 16)) & ~near      # 黑块本身 + 黑块边上那圈几乎透明的
    a[..., 3][ndimage.binary_dilation(drop, iterations=2) & ~near] = 0
    return Image.fromarray(a)


def _on_gray(im):
    bg = Image.new("RGBA", im.size, (128, 128, 128, 255))
    bg.alpha_composite(im)
    return bg.convert("RGB")


def _shifted(p, off):
    sc, tx, ty = off
    out = dict(p)
    out["eyes"] = [[round((e[0] * W * sc + tx) / W, 3), round((e[1] * H * sc + ty) / H, 3), round(e[2] * sc, 3)] for e in p["eyes"]]
    if "mouth" in p:
        m = p["mouth"]
        out["mouth"] = [round((m[0] * W * sc + tx) / W, 3), round((m[1] * H * sc + ty) / H, 3), round(m[2] * sc, 3), round(m[3] * sc, 3)]
    if abs(sc - 1) > 0.01 or abs(tx) > 1 or abs(ty) > 1:
        out["_shift"] = [round(sc, 3), round(tx), round(ty)]
    return out


def face_points(img, masked=False):
    a = np.asarray(img).astype(float)
    rgb, al = a[..., :3], a[..., 3]
    lum = rgb @ np.array([0.3, 0.59, 0.11])
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    skin = (al > 200) & (r > 200) & (g > 168) & (b > 145) & (r >= g - 2) & (g >= b - 8) & (r - b < 80)
    # 脸：头部那一块（横向中间、纵向 18%～55%）里最大的皮肤块，补上里面的洞（眼睛、嘴）
    zone = np.zeros_like(skin)
    zone[int(H * 0.18):int(H * (0.42 if masked else 0.55)), int(W * 0.22):int(W * 0.78)] = True
    lab, n = ndimage.label(ndimage.binary_opening(skin & zone, iterations=2))
    if n == 0:
        return None
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    face = lab == (int(np.argmax(sizes)) + 1)
    ys, xs = np.nonzero(face)
    # 脖子会连着脸往下长：脸框的下沿取「这一行的皮肤宽度还超过最宽处 55%」的最后一行
    widths = face.sum(1)
    rows = np.nonzero(widths > widths.max() * 0.55)[0]
    fy0, fy1 = ys.min(), rows.max()
    if masked:                                  # 口罩上沿就是能看见的脸的下沿：按脸宽补出整张脸的下巴
        fy1 = int(fy0 + (xs.max() - xs.min()) * 1.05)
    fx0, fx1 = xs.min(), xs.max()
    fw, fh = fx1 - fx0, fy1 - fy0
    fcx = (fx0 + fx1) / 2
    out = {"face": [int(fx0), int(fy0), int(fx1), int(fy1)]}
    # 眼睛：深色、去掉细发丝以后还剩的实心块（瞳孔）
    dark = (lum < 118) & (al > 200)
    solid = ndimage.binary_opening(dark, structure=np.ones((5, 5)))
    box = np.zeros_like(solid)
    box[fy0 + int(fh * 0.12):fy0 + int(fh * 0.75), fx0 + 2:fx1 - 2] = True
    lab, n = ndimage.label(solid & box)
    cands = []
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if sl is None:
            continue
        y0, y1, x0, x1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
        bw, bh = x1 - x0, y1 - y0
        area = int((lab[sl] == i).sum())
        if bw < 6 or bh < 6 or bw > fw * 0.32 or bh > fh * 0.3:
            continue
        if y0 <= fy0 + int(fh * 0.12) + 1 or x0 <= fx0 + 3 or x1 >= fx1 - 3:   # 顶着框边：刘海、鬓角
            continue
        cands.append((area, (x0 + x1) / 2, (y0 + y1) / 2, bw, bh))
    best = _by_template(lum, fx0, fx1, fy0, fy1, fw)
    if best is None:
        best = _by_ratio(lum, al, skin, fx0, fx1, fy1, fw)
    if best is None:
        best = _pair(cands, fh, fw, fcx)
    if best:
        _, l, rr = best
        out["eyes"] = [[round(c[1] / W, 3), round(c[2] / H, 3), round(max(c[3], c[4]) * 0.62 / W, 3)] for c in (l, rr)]
        ey = (l[2] + rr[2]) / 2
        cx = (l[1] + rr[1]) / 2
        sep = rr[1] - l[1]
        if not masked:
            _mouth(out, lum, al, skin, ey, cx, sep, fy1)
    return out


## 模板匹配：眼睛模板/ 里是几张找对了的眼睛（按脸宽 100 缩放过），把脸缩到同样尺度，
## 每个模板在脸的上半部分做归一化相关，取最像的两处（左右分开、高度差不多、在脸中线两边）。
_TEMPLATES = None


def _templates():
    global _TEMPLATES
    if _TEMPLATES is None:
        import cv2
        _TEMPLATES = [cv2.imread(f, cv2.IMREAD_GRAYSCALE).astype(np.float32)
                      for f in sorted(glob.glob(os.path.join(HERE, "眼睛模板", "*.png")))]
    return _TEMPLATES


def _by_template(lum, fx0, fx1, fy0, fy1, fw):
    import cv2
    k = 100.0 / fw
    y0, y1 = max(0, int(fy0 - fw * 0.1)), int(fy1 - fw * 0.25)
    x0, x1 = max(0, int(fx0 - fw * 0.05)), min(W, int(fx1 + fw * 0.05))
    roi = lum[y0:y1, x0:x1].astype(np.float32)
    roi = cv2.resize(roi, (max(1, int(roi.shape[1] * k)), max(1, int(roi.shape[0] * k))), interpolation=cv2.INTER_AREA)
    resp = None
    for t in _templates():
        for sc in (0.85, 1.0, 1.15):
            tt = cv2.resize(t, (max(4, int(t.shape[1] * sc)), max(4, int(t.shape[0] * sc))))
            if tt.shape[0] >= roi.shape[0] or tt.shape[1] >= roi.shape[1]:
                continue
            r = cv2.matchTemplate(roi, tt, cv2.TM_CCOEFF_NORMED)
            full = np.full(roi.shape, -1.0, np.float32)            # 响应挪到模板中心
            oy, ox = tt.shape[0] // 2, tt.shape[1] // 2
            full[oy:oy + r.shape[0], ox:ox + r.shape[1]] = r
            resp = full if resp is None else np.maximum(resp, full)
    if resp is None:
        return None
    # 找几个峰
    peaks = []
    rr = resp.copy()
    for _ in range(8):
        iy, ix = np.unravel_index(int(np.argmax(rr)), rr.shape)
        if rr[iy, ix] < 0.35:
            break
        peaks.append((float(rr[iy, ix]), ix, iy))
        rr[max(0, iy - 9):iy + 10, max(0, ix - 9):ix + 10] = -1
    cx = (fx1 - fx0) / 2 * k + (fx0 - x0) * k
    best = None
    for i in range(len(peaks)):
        for j in range(i + 1, len(peaks)):
            a, b = sorted([peaks[i], peaks[j]], key=lambda p: p[1])
            sep = b[1] - a[1]
            if abs(a[2] - b[2]) > 9 or not (30 < sep < 70) or abs((a[1] + b[1]) / 2 - cx) > 16:
                continue
            sc = a[0] + b[0]
            if best is None or sc > best[0]:
                best = (sc, a, b)
    if best is None:
        return None
    def back(p):
        return (p[0], x0 + p[1] / k, y0 + p[2] / k, fw * 0.16, fw * 0.16)
    return (best[0], back(best[1]), back(best[2]))


## 按比例先猜（找对的几张量出来的：眼睛在脸宽的 24%、76%，下巴往上 0.6 个脸宽），
## 再在猜的位置附近找瞳孔里的高光（亮点、周围一圈很暗），瞳孔中心在高光偏下一点。
def _by_ratio(lum, al, skin, fx0, fx1, fy1, fw):
    ey0 = fy1 - fw * 0.6
    dark = ndimage.uniform_filter((lum < 105).astype(float), 9)
    eyes = []
    for fx in (0.24, 0.76):
        gx, gy = fx0 + fw * fx, ey0
        x0, x1 = int(gx - fw * 0.14), int(gx + fw * 0.14)
        y0, y1 = int(gy - fw * 0.16), int(gy + fw * 0.14)
        win_l = lum[y0:y1, x0:x1]
        win_d = dark[y0:y1, x0:x1]
        hl = (win_l > 200) & (win_d > 0.45)
        if not hl.any():
            return None
        ys, xs = np.nonzero(hl)
        k = int(np.argmax(win_d[ys, xs] - 0.002 * np.hypot(xs + x0 - gx, ys + y0 - gy)))
        hx, hy = xs[k] + x0, ys[k] + y0
        # 瞳孔：高光附近的暗块
        r = int(fw * 0.09)
        sub = (lum[hy - r:hy + r * 2, hx - r * 2:hx + r * 2] < 110)
        lab, n = ndimage.label(sub)
        if n == 0:
            return None
        cy, cx = ndimage.center_of_mass(sub)
        ys2, xs2 = np.nonzero(sub)
        bw = min(xs2.max() - xs2.min(), fw * 0.22)
        bh = min(ys2.max() - ys2.min(), fw * 0.22)
        eyes.append((0, hx - r * 2 + cx, hy - r + cy, bw, bh))
    if abs(eyes[0][2] - eyes[1][2]) > fw * 0.1:
        return None
    return (0, eyes[0], eyes[1])


def _pair(cands, fh, fw, fcx):
    best = None
    for i in range(len(cands)):
        for j in range(i + 1, len(cands)):
            l, rr = sorted([cands[i], cands[j]], key=lambda c: c[1])
            sep = rr[1] - l[1]
            mid = (l[1] + rr[1]) / 2
            if abs(l[2] - rr[2]) > fh * 0.1 or not (fw * 0.22 < sep < fw * 0.75) or abs(mid - fcx) > fw * 0.18:
                continue
            score = min(l[0], rr[0]) - abs(l[0] - rr[0]) * 0.3
            if best is None or score > best[0]:
                best = (score, l, rr)
    return best


def _mouth(out, lum, al, skin, ey, cx, sep, fy1):
    # 嘴：两眼中点正下方 0.6～1.3 个眼距，比周围皮肤暗一截的横向小块（嘴线常常很淡，用相对亮度）。
    # 鼻子是更靠上、更小的一点；下巴轮廓线在两边，都排除。
    y0, y1 = int(ey + sep * 0.6), int(min(fy1 + 4, ey + sep * 1.3))
    x0, x1 = int(cx - sep * 0.3), int(cx + sep * 0.3)
    win = lum[y0:y1, x0:x1]
    if win.size == 0:
        return
    base = float(np.median(win))
    pick = None
    for drop, off in ((28, 0.18), (18, 0.28)):     # 先严后松：淡的、偏一点的嘴第二轮再找
        if pick is not None:
            break
        pick = _mouth_pick(win, al[y0:y1, x0:x1], base - drop, x0, y0, cx, sep, off)
    if pick:
        _, px0, py0, px1, py1 = pick
        out["mouth"] = [round((px0 + px1) / 2 / W, 3), round((py0 + py1) / 2 / H, 3),
                        round(max(px1 - px0, 10) * 1.4 / W, 3), round(max(py1 - py0, 5) * 1.8 / H, 3)]


def _mouth_pick(win, al, thresh, x0, y0, cx, sep, off):
    lab, n = ndimage.label((win < thresh) & (al > 200))
    pick = None
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if sl is None:
            continue
        a0, a1, b0, b1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
        area = int((lab[sl] == i).sum())
        bw, bh = b1 - b0, a1 - a0
        mx = x0 + (b0 + b1) / 2
        if area < 3 or bw > sep * 0.7 or bh > sep * 0.35 or abs(mx - cx) > sep * off:
            continue
        score = bw * 2.0 + (a0 + a1) / 2 * 0.15 - abs(mx - cx) * 0.8 - (6 if bw <= bh else 0)
        if pick is None or score > pick[0]:
            pick = (score, x0 + b0, y0 + a0, x0 + b1, y0 + a1)
    return pick


## 校服红蓝对调（「穿了别的年级的校服」）：饱和的红（色相 340°～15°）换成蓝（225°），饱和的蓝（195°～250°）换成红（355°）。
## 皮肤、腮红饱和度低，不动。只给穿校服的学生做（people.json 里 type 学生）。
def swap_uniform(img):
    a = np.asarray(img).astype(float) / 255.0
    rgb, al = a[..., :3], a[..., 3:]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    s = np.where(mx == 0, 0, d / np.where(mx == 0, 1, mx))
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    safe = np.where(d == 0, 1, d)
    h = np.where(mx == r, ((g - b) / safe) % 6, np.where(mx == g, (b - r) / safe + 2, (r - g) / safe + 4)) * 60.0
    h = np.where(d == 0, 0, h)
    red = (s > 0.42) & (mx > 0.25) & ((h >= 340) | (h <= 15))
    blue = (s > 0.35) & (mx > 0.2) & (h >= 195) & (h <= 250)
    nh = np.where(red, 225.0, np.where(blue, 355.0, h))
    c = mx * s
    hp = (nh % 360) / 60.0
    x = c * (1 - np.abs(hp % 2 - 1))
    z = np.zeros_like(c)
    conds = [hp < 1, hp < 2, hp < 3, hp < 4, hp < 5, hp >= 5]
    nr = np.select(conds, [c, x, z, z, x, c]); ng = np.select(conds, [x, c, c, x, z, z]); nb = np.select(conds, [z, z, x, c, c, x])
    m = mx - c
    new = np.stack([nr + m, ng + m, nb + m], -1)
    out = np.where((red | blue)[..., None], new, rgb)
    return Image.fromarray((np.concatenate([out, al], -1) * 255 + 0.5).clip(0, 255).astype(np.uint8), "RGBA")


def main():
    os.makedirs(DST, exist_ok=True)
    students = {p["id"] for p in json.load(open(os.path.join(SRC, "people.json"), encoding="utf-8")) if p.get("type") == "学生"}
    old = json.load(open(POINTS, encoding="utf-8")) if os.path.exists(POINTS) else {}
    pts = {}
    shots = []
    written = set()
    for pid in people():
        for rain in (False, True):
            src = source(pid, rain)
            if not os.path.exists(src):
                continue
            img = Image.open(src).convert("RGBA")
            if pid in ISLANDS:
                img = _drop_islands(img)
            wide = img.size != (1024, 1536)            # Codex 重画伞时把画布加宽了：按原宽高比缩一半，不硬拉
            img = img.resize((img.width // 2, img.height // 2) if wide else (W, H), Image.LANCZOS)
            if not rain:
                normal_img = img
            name = pid + ("_rain" if rain else "")
            img.save(os.path.join(DST, name + ".png"))
            written.add(name + ".png")
            if pid in students:
                swap_uniform(img).save(os.path.join(DST, name + "_uni.png"))
                written.add(name + "_uni.png")
            key = "res://Art/memes/people/%s.png" % name
            if old.get(key, {}).get("manual"):
                pts[key] = old[key]
            else:
                p = face_points(img, pid.startswith(MASKED)) or {}
                auto = {k: v for k, v in p.items() if k != "face"}
                auto["_face"] = p.get("face")
                pts[key] = _manual(pid, auto)
                if rain:                                # 下雨版是拿正常版改的：五官照抄正常版，按脸挪了多少平移过去
                    base = pts.get("res://Art/memes/people/%s.png" % pid, {})
                    if base.get("eyes"):
                        if wide:                        # 画布不一样、人也缩放过：拿正常版的脸多尺度去找
                            pts[key] = _wide_points(normal_img, img, base)
                        else:
                            pts[key] = _shifted(base, _face_offset(normal_img, img, base))
                if name in MANUAL:                      # 下雨版自动对不上的，单独手标（MANUAL 里写 <id>_rain）
                    pts[key] = _manual(name, pts[key])
            if pid in students:                         # 换了校服颜色的图：五官一样
                pts["res://Art/memes/people/%s_uni.png" % name] = dict(pts[key])
            shots.append((name, img, dict(pts[key], face=pts[key].get("_face"))))
    # 嘉豪蹲姿（全身入镜，蹲在地上）：脸小，眼睛按 SQUAT_EYES 手标，口罩挡着没有嘴
    for sid, dry_eyes in SQUAT_EYES.items():
        for suf in ("", "_rain"):
            eyes = SQUAT_EYES_RAIN.get(sid, dry_eyes) if suf else dry_eyes
            src = os.path.join(SRC, "%s_squat%s.png" % (sid, suf))
            if not os.path.exists(src):
                continue
            name = "%s_squat%s" % (sid, suf)
            img = Image.open(src).convert("RGBA").resize((W, H), Image.LANCZOS)
            bottom = img.getbbox()[3] if img.getbbox() else H        # 鞋底下面的空白裁掉：游戏按图的底边放脚
            img = img.crop((0, 0, W, bottom))
            img.save(os.path.join(DST, name + ".png"))
            written.add(name + ".png")
            pts["res://Art/memes/people/%s.png" % name] = {
                "eyes": [[round(x / W, 3), round(y / bottom, 3), round(6 / W, 3)] for x, y in eyes]}
    for f in os.listdir(DST):                   # 原图已经没有了的（删掉的、改名的）：工程里那份也删掉
        if f.endswith(".png") and f not in written:
            os.remove(os.path.join(DST, f))
            if os.path.exists(os.path.join(DST, f + ".import")):
                os.remove(os.path.join(DST, f + ".import"))
            print("删掉旧图", f)
    json.dump(pts, open(POINTS, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    # 检查图：只放正常版（下雨版脸的位置一样）
    shots = [s for s in shots if not s[0].endswith("_rain")]
    cols, tw, th = 8, 220, 220
    sheet = Image.new("RGB", (cols * tw, ((len(shots) + cols - 1) // cols) * (th + 14)), (50, 50, 50))
    d = ImageDraw.Draw(sheet)
    for i, (name, img, p) in enumerate(shots):
        f = p.get("face") or [128, 160, 384, 416]
        cxf, cyf = (f[0] + f[2]) // 2, (f[1] + f[3]) // 2
        x0, y0 = cxf - 110, cyf - 110
        crop = img.crop((x0, y0, x0 + 220, y0 + 220))
        bg = Image.new("RGBA", crop.size, (120, 140, 125, 255)); bg.alpha_composite(crop)
        dd = ImageDraw.Draw(bg)
        for e in p.get("eyes", []):
            cx, cy, r = e[0] * W - x0, e[1] * H - y0, e[2] * W
            dd.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(0, 255, 0, 255), width=3)
        if "mouth" in p:
            m = p["mouth"]
            cx, cy, mw, mh = m[0] * W - x0, m[1] * H - y0, m[2] * W, m[3] * H
            dd.rectangle([cx - mw / 2, cy - mh / 2, cx + mw / 2, cy + mh / 2], outline=(255, 40, 40, 255), width=3)
        bx, by = (i % cols) * tw, (i // cols) * (th + 14)
        sheet.paste(bg.convert("RGB").resize((tw, th)), (bx, by))
        d.text((bx + 3, by + th), name + ("" if p.get("eyes") else " 无眼") + ("" if p.get("mouth") else " 无嘴"), fill=(255, 255, 255))
    sheet.save(SHEET)
    print("入库 %d 张，检查图 %s" % (len(pts), SHEET))


if __name__ == "__main__":
    main()
