"""背景音乐：作者的循环.wav 做成「原版」和四个单元各自的「远处的老唱片」、一层黑胶底噪，还有 D 区的紧张声。照《不散》的 Music/make_versions.py 的做法：
效果直接烘焙进文件，不放在 Music 总线上（Toy 网页版按 sample 放声音，总线效果在网页上不生效，只有编辑器里听得到）。
F 区（禁区）不用这里的东西：它只放《不散》原版的紧张声（Audio/music/tension_loop、tiktak_loop、tension_glass/rise/thud，从 Linger 拷来的）。

    python3 Audio/music/make_music.py

读（都在 meme/素材/ 里，项目外面，不会被导出）：
  素材/bgm/循环.wav           作者的背景音乐（87.6 秒，81 秒以后是静音）
  素材/音效/黑胶底噪.mp3       黑胶唱片的沙沙声（vinyl-effect-loop-110210.mp3，和《不散》的 noise.mp3 是同一个文件）
写（NightMusic 按监控画面切到的单元放哪一首）：
  所有单元都先把结尾的静音剪到只剩 TAIL_GAP 秒（停一口气再从头来），然后各自（UNITS）：
    降几个半音（同时变慢，像唱机转慢了）、唱片走音多厉害（wow）、放进什么样的空间（各频段混响时间）、
    闷到哪里、原声留多少；有的倒着放（reverse），有的从一个小喇叭里出来（radio）。
  Audio/music/unit_A.mp3   A 人类（普通楼道）    隔壁屋一台小收音机在放：只有中频、有点破、沙沙的，单声道，小房间
  Audio/music/unit_B.mp3   B 画中人（线稿）      又高又薄、飘在一片很亮很长的回声里，底下的低音全抽掉，像八音盒
  Audio/music/unit_C.mp3   C 动物（有爪印）      隔着一堵墙：只剩低音，又慢又沉，闷在一个大的暗空间里
  Audio/music/original.mp3 原版（开始菜单、一晚结束的字卡、商店）：作者最喜欢的那版：降两个半音、走音、放在很远很暗的地方
  Audio/music/unit_E.mp3   E 实体（透视是歪的）  倒着放，走音走得厉害，远处
  混响的尾巴都绕回开头，所以循环起来没有接缝；音高飘动在一圈里刚好走整数个来回，接缝处也对得上。
  响度都和原曲一样，游戏里由 NightMusic.RECORD_DB 各自压低。
  Audio/music/vinyl.mp3    黑胶底噪：截 VINYL_LEN 秒，尾巴等功率交叉淡化到开头，能无缝循环。A～E 都垫着它，F 区没有。
D 区（画中兽）是紧张声，作者说「非常帅」的那套，材料都是这个游戏自己的：
  Audio/music/tension_drone.mp3   这张唱片自己被拉长：原曲 DRONE_FROM 起的一段（最平稳、和声最满的地方）降一个八度，
                                  用 paulstretch 拉成 DRONE_LEN 秒的一片暗音，放进比唱片还暗的空间；首尾交叉淡化，无缝循环
  Audio/music/ghost_<梗>.mp3      梗的幽灵：Data/memes.json 里每个梗的声音样本（sound），降 GHOST_DOWN 个半音、拉成 GHOST_LEN 秒
                                  的低语，只留中频（像隔着墙），放进混响；无缝循环。没有声音样本的梗没有幽灵
  Audio/sfx/scan_ping.mp3         人脸识别的声呐：低低的一声「咚」，后面一条长长的暗尾巴（NightMusic 一下一下地放，越来越密）
  Audio/sfx/record_skip.mp3       唱片跳针：原版唱片的一小段卡住、连跳几下，每下一个咔，最后一下往下掉
  Audio/sfx/reverse_swell.mp3     倒放的一小段原版唱片：从无到有涨起来，到最响的地方突然断掉
音乐改了就重跑一次。要 ffmpeg（带 libmp3lame）、numpy、scipy。噪声有固定种子，同样的输入出同样的文件。
"""

import subprocess
from pathlib import Path

import numpy as np
from scipy import signal

HERE = Path(__file__).resolve().parent
SOURCES = HERE.parent.parent.parent / "素材"
MUSIC_SRC = SOURCES / "bgm" / "循环.wav"
VINYL_SRC = SOURCES / "音效" / "黑胶底噪.mp3"
VINYL = HERE / "vinyl.mp3"
RATE = 44100

# 原曲到第几秒还有声音（之后是静音），剪掉静音后留多少秒空白再从头来
MUSIC_END = 81.5
TAIL_GAP = 1.5
# 混响的频段（Hz，分开低到高）；每个单元的 ring 是各段响多久（RT60 秒）
BANDS = [200, 800, 2500, 6000]
# 每个单元怎么处理：
#   down     降几个半音（负数是升）           wow       走音：[(目标频率 Hz, 音高上下飘多少)]
#   ring     各频段混响时间                  predelay  混响晚多久回来（秒，越晚越像远处的墙）
#   lowpass  混响闷到哪里（Hz）               highpass  底下去到哪里
#   dry      原声留多少                       dry_lp    原声闷到哪里（None：不闷）
#   reverse  倒着放                          radio     从一个小喇叭里出来（RADIO_*）
#   mono     单声道（一个小喇叭、隔着墙）
UNITS = {
    "A": {"down": 1.0, "wow": [(0.3, 0.003)], "ring": [0.9, 0.8, 0.7, 0.5, 0.3], "predelay": 0.02,
          "lowpass": 4000.0, "highpass": 250.0, "dry": 0.65, "dry_lp": None, "radio": True, "mono": True},
    "B": {"down": -5.0, "wow": [(0.22, 0.004)], "ring": [3.0, 5.0, 6.5, 7.0, 6.0], "predelay": 0.06,
          "lowpass": 9000.0, "highpass": 420.0, "dry": 0.15, "dry_lp": None},
    "C": {"down": 4.0, "wow": [(0.12, 0.004)], "ring": [6.0, 4.5, 2.0, 0.8, 0.4], "predelay": 0.12,
          "lowpass": 600.0, "highpass": 40.0, "dry": 0.35, "dry_lp": 350.0, "mono": True},
    "original": {"down": 2.0, "wow": [(0.18, 0.005), (0.47, 0.0025)], "ring": [6.0, 5.0, 3.5, 2.0, 1.0], "predelay": 0.1,
          "lowpass": 2200.0, "highpass": 110.0, "dry": 0.2, "dry_lp": 900.0},
    "E": {"down": 3.0, "wow": [(0.35, 0.012), (0.9, 0.004)], "ring": [5.0, 5.0, 4.0, 2.5, 1.5], "predelay": 0.15,
          "lowpass": 2800.0, "highpass": 90.0, "dry": 0.25, "dry_lp": 1500.0, "reverse": True},
}
REVERB_LEN = 7.0
LOOP_PAD = 2.0        # 秒：循环的东西滤波时前后各接上多少（filtered_loop）
# 小喇叭（A）：只放得出这一段（Hz），中间这段鼓一点（从、到、加多少），推多狠（软削波），沙沙声和噼啪（多响、每秒几下）
RADIO_BAND = (350.0, 3200.0)
RADIO_HONK = (800.0, 1800.0, 0.6)
RADIO_DRIVE = 2.5
RADIO_HISS = 0.06
RADIO_CRACKLES = 1.5
# 黑胶底噪：从第几秒截，截多长，交叉淡化多长
VINYL_FROM = 6.0
VINYL_LEN = 40.0
VINYL_FADE = 2.0
# 紧张声的底子：从原曲第几秒截、截几秒，降几个八度（0.5 = 一个），拉成多长、交叉淡化多长，暗到哪里
DRONE_FROM = 26.0
DRONE_TAKE = 6.0
DRONE_SPEED = 0.5
DRONE_LEN = 60.0
DRONE_FADE = 4.0
DRONE_LOWPASS = 1400.0
DRONE_RING = [7.0, 6.0, 4.0, 2.0, 1.0]
# 梗的幽灵：样本最多取几秒，降几个半音，拉成多长、交叉淡化多长，留哪一段频率（像隔着墙听）
GHOST_TAKE = 6.0
GHOST_DOWN = 5.0
GHOST_LEN = 16.0
GHOST_FADE = 3.0
GHOST_BAND = (250.0, 2800.0)
GHOST_RING = [2.5, 3.0, 3.0, 2.5, 2.0]
# 声呐：多高（Hz），往下滑到多少，尾巴多长
PING_HZ = (392.0, 370.0)
PING_TAIL = 3.0
# 跳针：从远处唱片第几秒截、每跳一下多长、跳几下
SKIP_FROM = 41.3
SKIP_LEN = 0.32
SKIPS = 4
# 倒放：从远处唱片第几秒截、多长
REVERSE_FROM = 55.0
REVERSE_LEN = 3.5
MEMES = HERE.parent.parent / "Data" / "memes.json"
SFX = HERE.parent / "sfx"
QUALITY = 5           # lame 的 VBR 质量：0 最好 .. 9 最小
HALF_RATE = 22050     # 音乐闷掉以后没有高频，存半采样率（网页上省内存）；黑胶要留高频的噼啪声，存全采样率


def decode(path: Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def encode(audio: np.ndarray, path: Path, rate: int, loop: bool = True) -> None:
    """写成 mp3。loop = True（要循环的文件）：降采样用 FFT 做（FFT 把文件当成一个圈），
    交给 ffmpeg 降的话它把首尾当成静音，接缝处会咔一下。只放一遍的（声呐、跳针、倒放）交给 ffmpeg 降。"""
    if loop and rate != RATE:
        audio = signal.resample(audio, int(round(len(audio) * rate / RATE)), axis=0)
    src_rate = rate if loop else RATE
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(src_rate), "-ac", "2", "-i", "-",
                    "-ar", str(rate), "-c:a", "libmp3lame", "-q:a", str(QUALITY), str(path)],
                   check=True, input=audio.astype(np.float32).tobytes())


def rms(audio: np.ndarray) -> float:
    return float(np.sqrt((audio ** 2).mean()))


def filtered(audio: np.ndarray, kind: str, hz, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, hz, kind, fs=RATE, output="sos")
    return signal.sosfiltfilt(sos, audio, axis=0)


def filtered_loop(audio: np.ndarray, kind: str, hz, order: int = 2) -> np.ndarray:
    """循环的东西按「一个圈」滤：前后各接上 LOOP_PAD 秒的另一头再滤，滤完切掉。
    直接滤的话滤波器把首尾当成断开的，结尾正响着的（倒放的 E）接缝处会咔一下。"""
    k = min(int(RATE * LOOP_PAD), len(audio))
    padded = np.concatenate([audio[-k:], audio, audio[:k]])
    return filtered(padded, kind, hz, order)[k:k + len(audio)]


def impulse(ring: list, seconds: float, predelay: float, attack: float, seed: int) -> np.ndarray:
    """立体声混响的冲激：每个频段的噪声按自己的 RT60 衰减，左右耳不一样；predelay 后在 attack 里涨起来（远处的墙回过来）。"""
    rng = np.random.default_rng(seed)
    n = int(RATE * seconds)
    t = np.arange(n) / RATE
    edges = [None] + BANDS + [None]
    out = np.zeros((n, 2))
    for i, rt in enumerate(ring):
        lo, hi = edges[i], edges[i + 1]
        if lo is None:
            sos = signal.butter(4, hi, "lowpass", fs=RATE, output="sos")
        elif hi is None:
            sos = signal.butter(4, lo, "highpass", fs=RATE, output="sos")
        else:
            sos = signal.butter(4, [lo, hi], "bandpass", fs=RATE, output="sos")
        band = signal.sosfilt(sos, rng.standard_normal((n, 2)), axis=0)
        out += band * (10.0 ** (-3.0 * t / rt))[:, None]
    out *= (1.0 - np.exp(-t / attack))[:, None]
    out = np.concatenate([np.zeros((int(RATE * predelay), 2)), out])
    return out / np.sqrt((out ** 2).sum(axis=0)).mean()


def detune(music: np.ndarray, down: float, wow: list) -> np.ndarray:
    """降调变慢 + 走音，一圈首尾相接：按一个绕圈的读头位置在原曲上插值。"""
    n = len(music)
    m = int(round(n * 2.0 ** (down / 12.0)))           # 变慢以后多长
    i = np.arange(m)
    pos = i * (n / m)
    for hz, depth in wow:
        k = max(1, round(hz * m / RATE))                 # 一圈里整数个来回，接缝处对得上
        pos = pos + depth * n / (2 * np.pi * k) * np.sin(2 * np.pi * k * i / m)
    ring = np.concatenate([music, music[:2]])            # 读头绕回开头
    pos = np.mod(pos, n)
    return np.stack([np.interp(pos, np.arange(n + 2), ring[:, c]) for c in range(2)], axis=1)


def radio(audio: np.ndarray, seed: int) -> np.ndarray:
    """一个小喇叭：只剩中频、中间鼓一点、推到有点破，加一层沙沙声和偶尔的噼啪（照《不散》的 music_radio）。"""
    rng = np.random.default_rng(seed)
    n = len(audio)
    mono = audio.mean(axis=1)
    band = filtered(mono, "bandpass", list(RADIO_BAND), 4)
    band += RADIO_HONK[2] * filtered(mono, "bandpass", list(RADIO_HONK[:2]), 2)
    out = np.tanh(RADIO_DRIVE * band / np.abs(band).max())
    noise = rng.standard_normal(n) * RADIO_HISS * rms(out)
    clicks = np.zeros(n)
    at = rng.integers(0, n, int(n / RATE * RADIO_CRACKLES))
    clicks[at] = rng.uniform(0.2, 1.0, len(at)) * rng.choice([-1.0, 1.0], len(at)) * 0.5 * np.abs(out).max()
    clicks = signal.lfilter([1.0], [1.0, -0.6], clicks)
    out = filtered(out + noise + clicks, "bandpass", list(RADIO_BAND), 4)
    return np.stack([out, out], axis=1)


def speed(audio: np.ndarray, times: float) -> np.ndarray:
    """放快 times 倍（小于 1 就是又慢又低，像唱机转慢了）。"""
    n = len(audio)
    m = int(n / times)
    pos = np.arange(m) * (n - 1) / max(m - 1, 1)
    return np.stack([np.interp(pos, np.arange(n), audio[:, c]) for c in range(audio.shape[1])], axis=1)


def paulstretch(audio: np.ndarray, stretch: float, window: float, seed: int) -> np.ndarray:
    """把 audio 拉长 stretch 倍、音高不变：每一小窗只留频谱的大小、相位打乱，糊成一片长音（和《不散》的玻璃长音同一个办法）。"""
    rng = np.random.default_rng(seed)
    win = int(window * RATE) // 2 * 2
    shape = (1.0 - np.linspace(-1.0, 1.0, win) ** 2) ** 1.25
    hop = win // 4
    padded = np.concatenate([np.zeros((win, 2)), audio, np.zeros((win, 2))])
    length = int(len(audio) * stretch)
    out = np.zeros((length + win, 2))
    at, o = 0.0, 0
    while o < length and int(at) + win <= len(padded):
        piece = padded[int(at):int(at) + win]
        for c in range(2):
            mag = np.abs(np.fft.rfft(piece[:, c] * shape))
            out[o:o + win, c] += np.fft.irfft(mag * np.exp(1j * rng.uniform(0.0, 2.0 * np.pi, len(mag))), win) * shape
        o += hop
        at += hop / stretch
    return out[:length]


def wrap_reverb(audio: np.ndarray, ring: list, seconds: float, seed: int) -> np.ndarray:
    """放进混响，尾巴绕回开头（循环的东西用）。"""
    n = len(audio)
    wet = np.stack([signal.oaconvolve(audio[:, c], ir) for c, ir in
                    enumerate(impulse(ring, seconds, 0.05, 0.1, seed).T)], axis=1)
    tail = wet[n:]
    wet = wet[:n].copy()
    wet[:len(tail)] += tail[:n]
    return wet


def seamless(audio: np.ndarray, length: float, fade: float) -> np.ndarray:
    """截 length 秒，后面 fade 秒等功率交叉淡化到开头：糊成一片的声音首尾不相关，等功率才不会凹下去。"""
    n, f = int(RATE * length), int(RATE * fade)
    body = audio[:n].copy()
    k = np.linspace(0.0, np.pi / 2, f)[:, None]
    body[:f] = body[:f] * np.sin(k) + audio[n:n + f] * np.cos(k)
    return body


def fit(audio: np.ndarray, peak: float = 0.9) -> np.ndarray:
    return audio * (peak / max(np.abs(audio).max(), 1e-9))


def make_drone(src: np.ndarray) -> None:
    piece = src[int(RATE * DRONE_FROM):int(RATE * (DRONE_FROM + DRONE_TAKE))]
    low = speed(piece, DRONE_SPEED)
    stretched = paulstretch(low, (DRONE_LEN + DRONE_FADE) / (len(low) / RATE) + 0.05, 0.5, seed=5)
    stretched = filtered(filtered(stretched, "lowpass", DRONE_LOWPASS), "highpass", 45.0)
    loop = seamless(stretched, DRONE_LEN, DRONE_FADE)
    wet = wrap_reverb(loop, DRONE_RING, 8.0, seed=6)
    drone = 0.6 * wet / rms(wet) + 0.4 * loop / rms(loop)
    drone *= rms(src[:int(RATE * MUSIC_END)]) / rms(drone)   # 和原曲一样响，NightMusic 再压
    out = HERE / "tension_drone.mp3"
    encode(fit(drone, 0.95) if np.abs(drone).max() > 0.95 else drone, out, HALF_RATE)
    print(f"{out.name}: {DRONE_LEN:.0f} 秒")


def make_ghosts() -> None:
    import json
    for m in json.loads(MEMES.read_text()):
        sound = str(m.get("sound", ""))
        if not sound.startswith("res://"):
            continue
        voice = decode(HERE.parent.parent / sound.removeprefix("res://"))[:int(RATE * GHOST_TAKE)]
        low = speed(voice, 2.0 ** (-GHOST_DOWN / 12.0))
        stretched = paulstretch(low, (GHOST_LEN + GHOST_FADE) / (len(low) / RATE) + 0.05, 0.25, seed=7)
        stretched = filtered(stretched, "bandpass", list(GHOST_BAND), 2)
        loop = seamless(stretched, GHOST_LEN, GHOST_FADE)
        wet = wrap_reverb(loop, GHOST_RING, 4.0, seed=8)
        ghost = 0.7 * wet / rms(wet) + 0.3 * loop / rms(loop)
        ghost *= 0.1 / rms(ghost)                    # 每个梗一样响（平均 -20 dB）
        out = HERE / f"ghost_{m['id']}.mp3"
        encode(fit(ghost, 0.9) if np.abs(ghost).max() > 0.9 else ghost, out, HALF_RATE)
        print(f"{out.name}: 来自 {Path(sound).name}")


def make_ping() -> None:
    t = np.arange(int(RATE * 0.6)) / RATE
    hz = PING_HZ[1] + (PING_HZ[0] - PING_HZ[1]) * np.exp(-t / 0.15)
    phase = 2 * np.pi * np.cumsum(hz) / RATE
    tone = (np.sin(phase) + 0.25 * np.sin(2 * phase)) * np.exp(-t / 0.18) * np.minimum(t / 0.004, 1.0)
    dry = np.stack([tone, tone], axis=1)
    dry = np.concatenate([dry, np.zeros((int(RATE * PING_TAIL), 2))])
    wet = np.stack([signal.oaconvolve(dry[:, c], ir)[:len(dry)] for c, ir in
                    enumerate(impulse([3.0, 2.8, 2.0, 1.2, 0.6], PING_TAIL, 0.03, 0.02, seed=9).T)], axis=1)
    ping = 0.55 * dry / np.abs(dry).max() + 0.45 * wet / np.abs(wet).max()
    f = int(RATE * 0.3)
    ping[-f:] *= np.linspace(1.0, 0.0, f)[:, None]
    encode(fit(ping, 0.7), SFX / "scan_ping.mp3", HALF_RATE, loop=False)
    print("scan_ping.mp3")


def make_skip(far: np.ndarray) -> None:
    a, n = int(RATE * SKIP_FROM), int(RATE * SKIP_LEN)
    chunk = far[a:a + n].copy()
    edge = int(RATE * 0.006)
    chunk[:edge] *= np.linspace(0.0, 1.0, edge)[:, None]
    chunk[-edge:] *= np.linspace(1.0, 0.0, edge)[:, None]
    click = np.zeros((int(RATE * 0.004), 2))
    click[0] = 0.9
    click[1] = -0.6
    parts = []
    for i in range(SKIPS):
        part = chunk if i < SKIPS - 1 else speed(chunk, 0.8)   # 最后一下往下掉
        if i == SKIPS - 1:
            part = part * np.linspace(1.0, 0.0, len(part))[:, None]
        hit = part.copy()
        hit[:len(click)] += click * np.abs(chunk).max()
        parts.append(hit)
    out = np.concatenate(parts)
    encode(fit(out, 0.8), SFX / "record_skip.mp3", RATE, loop=False)
    print("record_skip.mp3")


def make_reverse(far: np.ndarray) -> None:
    a, n = int(RATE * REVERSE_FROM), int(RATE * REVERSE_LEN)
    piece = far[a:a + n][::-1].copy()
    piece *= np.linspace(0.0, 1.0, n)[:, None] ** 2          # 从无到有
    f = int(RATE * 0.015)
    piece[-f:] *= np.linspace(1.0, 0.0, f)[:, None]          # 到最响的地方断掉
    encode(fit(piece, 0.8), SFX / "reverse_swell.mp3", HALF_RATE, loop=False)
    print("reverse_swell.mp3")


def make_unit(unit: str, how: dict, near: np.ndarray, loud: float, seed: int) -> np.ndarray:
    music = near
    if how.get("reverse"):
        music = near[::-1].copy()
        f = int(RATE * 0.02)                             # 原曲是一下子进来的，倒过来就是一刀切断：淡一下，接缝才不咔
        music[-f:] *= np.linspace(1.0, 0.0, f)[:, None]
    slow = detune(music, how["down"], how["wow"])
    if how.get("radio"):
        slow = radio(slow, seed)
    elif how.get("mono"):
        slow = np.repeat(slow.mean(axis=1, keepdims=True), 2, axis=1)
    n = len(slow)
    wet = np.stack([signal.oaconvolve(slow[:, c], ir) for c, ir in
                    enumerate(impulse(how["ring"], REVERB_LEN, how["predelay"], 0.12, seed=seed).T)], axis=1)
    tail = wet[n:]                                       # 尾巴绕回开头：循环时它本来就会响进下一圈
    wet = wet[:n]
    wet[:len(tail)] += tail
    wet = filtered_loop(filtered_loop(wet, "lowpass", how["lowpass"]), "highpass", how["highpass"])
    wet *= rms(slow) / rms(wet)
    dry = filtered_loop(slow, "lowpass", how["dry_lp"]) if how["dry_lp"] else filtered_loop(slow, "highpass", how["highpass"])
    dry *= rms(slow) / rms(dry)
    out = (1.0 - how["dry"]) * wet + how["dry"] * dry
    out *= loud / rms(out)                               # 和原曲一样响，游戏里再压低
    peak = np.abs(out).max()
    if peak > 0.98:
        out *= 0.98 / peak
    path = HERE / (f"{unit}.mp3" if len(unit) > 1 else f"unit_{unit}.mp3")
    encode(out, path, HALF_RATE)
    print(f"{path.name}: {n / RATE:.2f} 秒（降 {how['down']} 个半音{'，倒放' if how.get('reverse') else ''}）")
    return out


def make_units() -> np.ndarray:
    """做所有唱片，返回原版的（跳针、倒放从它上面截）。"""
    src = decode(MUSIC_SRC)
    near = src[:int(RATE * (MUSIC_END + TAIL_GAP))].copy()
    fade = int(RATE * 0.5)                               # 剪掉的地方本来就是静音，保险起见淡一下
    near[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    loud = rms(src[:int(RATE * MUSIC_END)])
    original = None
    for k, (unit, how) in enumerate(UNITS.items()):
        out = make_unit(unit, how, near, loud, seed=1 if unit == "original" else 10 + k)   # 原版用最早的种子：作者喜欢的那版不变
        if unit == "original":
            original = out
    return original


def make_vinyl() -> None:
    src = decode(VINYL_SRC)
    a, n, f = int(RATE * VINYL_FROM), int(RATE * VINYL_LEN), int(RATE * VINYL_FADE)
    body = src[a:a + n].copy()
    tail = src[a + n:a + n + f]
    k = np.linspace(0.0, np.pi / 2, f)[:, None]          # 噪声互不相关：等功率交叉淡化
    body[:f] = body[:f] * np.sin(k) + tail * np.cos(k)
    encode(body, VINYL, RATE)
    print(f"{VINYL.name}: {n / RATE:.2f} 秒")


if __name__ == "__main__":
    original = make_units()
    make_vinyl()
    make_drone(decode(MUSIC_SRC))
    make_ghosts()
    make_ping()
    make_skip(original)
    make_reverse(original)
