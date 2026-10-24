"""运动会号码布别在哪（作者 2026-10-24：号码布像飘在半空的小白牌，压在手和掌机上）。

对 roster 里每个同学（学生、嘉豪、嘉欣）的每张图（正常、下雨、换校服、蹲姿）：
  按五官标点算眼距 d、下巴，躯干长 T（下巴到腰），理想位置在下巴往下 0.42T、脸的正下方，宽 1.5d（限在 0.3～0.42T）；
  在附近一圈找一块「在人身上、没有手（肤色）、没有道具和头发（细线密）」的平整衣服，找不到就缩小一点再找；
  再记下肩膀的倾角（两眼连线）和这张图里白色衣服有多亮（号码布跟着变暗）。
写 campus/Data/bibs.json：{图的 res 路径: [中心 x, 中心 y, 宽（都按图的宽高归一）, 倾角（度）, 白有多亮 0～1]}。
游戏里 CctvFeed._place_bib 按它放；没有的图退回按嘴往下的老算法。

换图、加人以后：跑完 同学入库.py、生成名单.py 再跑这个。
检查：python3 号码布位置.py --check <文件夹>：每 40 张拼一张检查图（框是号码布的位置）。
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
CAMPUS = os.path.normpath(os.path.join(HERE, "../../campus"))
OUT = os.path.join(CAMPUS, "Data/bibs.json")
TYPES = ("学生", "嘉豪", "嘉欣")
ASPECT = 0.62          # 号码布高 / 宽（和 CctvFeed.Bib 一样）


def res_to_file(path):
    return os.path.join(CAMPUS, path.replace("res://", ""))


def integral(a):
    return np.pad(a.cumsum(0).cumsum(1), ((1, 0), (1, 0)))


def rect_mean(ii, x0, y0, x1, y1):
    s = ii[y1, x1] - ii[y0, x1] - ii[y1, x0] + ii[y0, x0]
    return s / max(1, (x1 - x0) * (y1 - y0))


def rect_box(ii, r):
    """每个像素周围 (2r+1)² 的平均（用积分图）。"""
    H, W = ii.shape[0] - 1, ii.shape[1] - 1
    ys, xs = np.arange(H), np.arange(W)
    y0, y1 = np.clip(ys - r, 0, H), np.clip(ys + r + 1, 0, H)
    x0, x1 = np.clip(xs - r, 0, W), np.clip(xs + r + 1, 0, W)
    s = ii[y1][:, x1] - ii[y0][:, x1] - ii[y1][:, x0] + ii[y0][:, x0]
    return s / ((y1 - y0)[:, None] * (x1 - x0)[None, :])


def props(rgb, alpha, chin, ex, H, W, d):
    """躯干上不是衣服的地方（掌机、手机、书、水杯、钥匙扣……）：躯干的颜色聚成 6 类，占不到 12% 的那几类都算。"""
    y0 = int(min(H - 2, max(0, chin)))
    x0, x1 = int(max(0, ex - 3 * d)), int(min(W, ex + 3 * d))
    region = rgb[y0:, x0:x1][alpha[y0:, x0:x1] > 0.5]
    if len(region) < 200:
        return np.zeros(alpha.shape, dtype=bool)
    rng = np.random.default_rng(0)
    sample = region[rng.choice(len(region), min(6000, len(region)), replace=False)]
    centers = sample[rng.choice(len(sample), 6, replace=False)]
    for _ in range(12):                               # k-means
        lab = np.argmin(((sample[:, None, :] - centers[None]) ** 2).sum(2), 1)
        for k in range(6):
            if (lab == k).any():
                centers[k] = sample[lab == k].mean(0)
    share = np.bincount(lab, minlength=6) / len(lab)
    cloth = centers[share >= 0.12]
    dist = np.sqrt(((rgb[..., None, :] - cloth[None, None]) ** 2).sum(-1)).min(-1)
    out = (dist > 0.2) & (alpha > 0.5)
    out[:y0, :] = False
    return out


def analyse(img, pts):
    """返回 [cx, cy, w, 倾角, 白] （归一），算不出来返回 None。"""
    eyes = pts.get("eyes", [])
    a = np.asarray(img.convert("RGBA"), dtype=np.float32) / 255.0
    H, W = a.shape[:2]
    rgb, alpha = a[..., :3], a[..., 3]
    if len(eyes) < 2:                                 # 没标五官的（同学入库没认出脸）：按人形估一双眼睛
        rows = np.where((alpha > 0.5).any(1))[0]
        if len(rows) == 0:
            return None
        top = rows[0]
        band = alpha[top:top + int(0.12 * H)] > 0.5
        cx = float(np.where(band.any(0))[0].mean())
        ey = top + 0.2 * (H - top)
        eyes = [[(cx - 0.07 * W) / W, ey / H], [(cx + 0.07 * W) / W, ey / H]]
    e1 = np.array([eyes[0][0] * W, eyes[0][1] * H])
    e2 = np.array([eyes[1][0] * W, eyes[1][1] * H])
    d = float(np.linalg.norm(e2 - e1))
    ex, ey = (e1 + e2) / 2
    m = pts.get("mouth", [])
    chin = (m[1] * H + 0.45 * d) if len(m) == 4 else ey + 1.05 * d
    # 每个像素有多「不能盖」：人外面、肤色（手）、细线密的地方（道具、头发、手指）
    mx, mn = rgb.max(2), rgb.min(2)
    v = mx
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    skin = (r > g) & (g > b) & (s > 0.12) & (s < 0.62) & (v > 0.55) & ((r - g) < 0.35 * v)
    lum = rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    gy, gx = np.gradient(lum)
    edge = np.clip(np.hypot(gx, gy) / 0.08, 0, 1)
    foreign = props(rgb, alpha, chin, ex, H, W, d)
    bad = np.where(alpha < 0.5, 3.0, 0.0) + skin * 2.0 + edge * 0.6 + foreign * 1.5
    ii = integral(bad)
    ii_skin = integral(skin.astype(np.float32) + (alpha < 0.5))
    r = max(2, int(0.15 * d))                         # 道具往外扩一圈：号码布离道具留点空
    near = rect_box(integral(foreign.astype(np.float32)), r) > 0.15
    ii_prop = integral(near.astype(np.float32))
    # 躯干：下巴到腰（半身像的图底；加宽画布的下雨版是正常版画布的底）。头小身子长的人（久玲芭）按眼距算会太靠上，
    # 所以位置、大小都按躯干长 T 算：理想在下巴往下 0.42T；蹲着的（图底是脚）还是按眼距算
    fr = pts.get("frame", [])
    bottom = (fr[1] + fr[3]) * H if len(fr) == 4 else H
    T = bottom - chin
    squat = pts.get("_squat", False)
    if squat or T < 2 * d:
        T = 4.0 * d
    row = int(min(H - 1, chin + 0.42 * T))            # 躯干中线：胸口那一行人形的左右正中（脸可能偏一边）
    xs = np.where(alpha[row] > 0.5)[0]
    mid = float((xs[0] + xs[-1]) / 2) if len(xs) else ex
    if squat:
        mid = ex
    best = None
    for skin_max, prop_max in ((0.03, 0.02), (0.05, 0.06), (0.1, 0.15), (1.0, 1.0)):   # 找不到干净的地方就一级一级放宽
        for scale in (1.0, 0.85, 0.72):
            w = float(np.clip(1.5 * d, 0.3 * T, 0.42 * T)) * scale
            h = w * ASPECT
            for fy in np.arange(0.22, 0.66, 0.02):
                for dx in np.arange(-0.2, 0.21, 0.02):
                    cx, cy = mid + dx * T, chin + fy * T
                    x0, y0 = int(cx - w / 2), int(cy - h / 2)
                    x1, y1 = int(cx + w / 2), int(cy + h / 2)
                    if x0 < 0 or y0 < 0 or x1 >= W or y1 >= H:
                        continue
                    if rect_mean(ii_skin, x0, y0, x1, y1) > skin_max or rect_mean(ii_prop, x0, y0, x1, y1) > prop_max:   # 盖到手、道具、伸出人外面：不要
                        continue
                    score = rect_mean(ii, x0, y0, x1, y1) + 6.0 * (fy - 0.42) ** 2 + 4.0 * dx ** 2 + 0.4 * (1 - scale)
                    if best is None or score < best[0]:
                        best = (score, cx, cy, w, h)
            if best is not None and best[0] < 0.3:   # 够干净了，不用再缩
                break
        if best is not None:
            break
    if best is None:
        return None
    _, cx, cy, w, h = best
    tilt = math.degrees(math.atan2(e2[1] - e1[1], e2[0] - e1[0])) * 0.6
    body = (alpha > 0.5)
    body[: int(min(H - 1, chin)), :] = False         # 下巴以下的衣服里最亮的那一截，就是这张图的「白」
    white = float(np.percentile(lum[body], 95)) if body.any() else 1.0
    return [round(cx / W, 4), round(cy / H, 4), round(w / W, 4), round(tilt, 1), round(white, 3)]


def main():
    roster = json.load(open(os.path.join(CAMPUS, "Data/roster.json"), encoding="utf-8"))
    out = {}
    for r in roster:
        if r.get("people") not in TYPES:
            continue
        for path, pts in r.get("points", {}).items():
            if path in out or not os.path.exists(res_to_file(path)):
                continue
            res = analyse(Image.open(res_to_file(path)), dict(pts, _squat="_squat" in path))
            if res is not None:
                out[path] = res
    json.dump(out, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("号码布位置：%d 张图" % len(out))
    if "--check" in sys.argv:
        check(out, sys.argv[sys.argv.index("--check") + 1])


def check(out, folder):
    os.makedirs(folder, exist_ok=True)
    items = sorted(out.items())
    TH = 220
    for k in range(0, len(items), 40):
        tiles = []
        for path, (cx, cy, w, tilt, white) in items[k:k + 40]:
            im = Image.open(res_to_file(path)).convert("RGBA")
            bg = Image.new("RGBA", im.size, (92, 150, 214, 255))
            bg.alpha_composite(im)
            dr = ImageDraw.Draw(bg)
            W, H = im.size
            bw, bh = w * W, w * W * ASPECT
            dr.rectangle([cx * W - bw / 2, cy * H - bh / 2, cx * W + bw / 2, cy * H + bh / 2], outline=(255, 30, 30), width=4)
            t = bg.resize((int(W * TH / H), TH))
            ImageDraw.Draw(t).text((3, 3), os.path.basename(path)[:-4], fill=(255, 255, 255))
            tiles.append(t)
        cols = 10
        cw = max(t.width for t in tiles)
        sheet = Image.new("RGB", (cw * cols, TH * math.ceil(len(tiles) / cols)), (40, 40, 40))
        for i, t in enumerate(tiles):
            sheet.paste(t, ((i % cols) * cw, (i // cols) * TH))
        sheet.save(os.path.join(folder, "bibs_%02d.png" % (k // 40)))


if __name__ == "__main__":
    main()
