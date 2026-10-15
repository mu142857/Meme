"""校园版天气要用的素材：
  campus/Art/feed/rain.png      雨丝，242×212（监控画面大小），上下左右能接上，Godot 里平铺、往下滚
  campus/Art/feed/umbrella.png  来访者头上的伞（深色伞面 + 伞骨 + 一小截伞柄），按 2 倍画，Godot 里按身宽缩放
  campus/Audio/sfx/rain.mp3     雨声，12 秒，首尾接得上，RoomTone 按天气调大小
用法：python3 天气.py（雨声要 ffmpeg 转 mp3）
"""
import os, math, random, subprocess, tempfile, wave
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
CAMPUS = os.path.normpath(os.path.join(HERE, "../../campus"))


def rain():
    W, H = 242, 212
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd = random.Random(3)
    for _ in range(90):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        L = rnd.uniform(7, 15)
        a = int(rnd.uniform(70, 150))
        dx = L * 0.18                                  # 雨往左下斜一点
        for ox in (-W, 0, W):                          # 画三遍，左右、上下都接得上
            for oy in (-H, 0, H):
                d.line([(x + ox, y + oy), (x + ox - dx, y + oy + L)], fill=(220, 228, 236, a), width=1)
    img.save(os.path.join(CAMPUS, "Art/feed/rain.png"))


def umbrella():
    W, H = 320, 210
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, base, top, half = W // 2, 150, 34, 150
    # 伞面：上半个椭圆，下沿一个个小弧（伞布在伞骨之间往上收）
    canopy = [(cx + half * math.cos(t), base - (base - top) * math.sin(t)) for t in np.linspace(math.pi, 0, 60)]
    n = 8
    edge = []
    for i in range(n):
        x0 = cx + half - (2 * half) * i / n
        x1 = cx + half - (2 * half) * (i + 1) / n
        for t in np.linspace(0, 1, 8)[1:]:
            edge.append((x0 + (x1 - x0) * t, base - 12 * math.sin(math.pi * t)))
    d.polygon(canopy + edge[::-1][::-1], fill=(44, 52, 70, 255))
    # 受光的一侧亮一点（左上）
    hl = [(cx + (half - 6) * math.cos(t), base - 4 - (base - top - 6) * math.sin(t)) for t in np.linspace(math.pi, math.pi * 0.55, 30)]
    d.line(hl, fill=(86, 98, 122, 255), width=5)
    # 伞骨：从顶上放到下沿每个尖
    for i in range(n + 1):
        x = cx + half - (2 * half) * i / n
        d.line([(cx, top), (x, base)], fill=(30, 36, 50, 255), width=2)
    # 顶尖、伞柄（只露伞面下面一小截，再往下就挡到脸了）
    d.line([(cx, top - 14), (cx, top)], fill=(150, 150, 150, 255), width=4)
    d.line([(cx, base - 10), (cx, base + 8)], fill=(120, 116, 110, 255), width=5)
    img.save(os.path.join(CAMPUS, "Art/feed/umbrella.png"))


def rain_sound():
    sr, secs = 22050, 12
    n = sr * secs
    rng = np.random.default_rng(5)
    white = rng.normal(0, 1, n + sr)
    # 粉红一点的噪声：几层不同长度的平滑叠起来（沙沙的底）
    def smooth(x, k):
        return np.convolve(x, np.ones(k) / k, mode="same")
    noise = white - smooth(white, 3) * 0.6
    noise = smooth(noise, 2) * 0.6 + smooth(white, 8) * 0.8
    # 雨点：零星的小「嗒」
    drops = np.zeros_like(noise)
    for _ in range(secs * 40):
        i = rng.integers(0, len(drops) - 400)
        env = np.exp(-np.arange(300) / rng.uniform(20, 60))
        drops[i:i + 300] += env * rng.normal(0, 1, 300) * rng.uniform(0.6, 2.0)
    x = noise * 0.5 + smooth(drops, 2) * 0.35
    # 首尾交叉淡化 1 秒，循环时接得上
    fade = sr
    head, body = x[:fade], x[fade:fade + n]
    t = np.linspace(0, 1, fade)
    body[-fade:] = body[-fade:] * (1 - t) + head * t
    body = body / np.max(np.abs(body)) * 0.7
    pcm = (body * 32767).astype(np.int16)
    tmp = os.path.join(tempfile.mkdtemp(), "rain.wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(pcm.tobytes())
    out = os.path.join(CAMPUS, "Audio/sfx/rain.mp3")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libmp3lame", "-b:a", "64k", out], check=True)


if __name__ == "__main__":
    rain(); umbrella(); rain_sound()
    print("写好 rain.png、umbrella.png、rain.mp3")
