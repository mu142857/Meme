"""把作者的背景音乐做成「远处、走了调的老唱片」，再做一层黑胶底噪；还有走廊里有人时的紧张声，全用这个游戏自己的声音做。照《不散》的 Music/make_versions.py 的做法：
效果直接烘焙进文件，不放在 Music 总线上（Toy 网页版按 sample 放声音，总线效果在网页上不生效，只有编辑器里听得到）。

    python3 Audio/music/make_music.py

读（都在 meme/素材/ 里，项目外面，不会被导出）：
  素材/bgm/循环.wav           作者的背景音乐（87.6 秒，81 秒以后是静音）
  素材/音效/黑胶底噪.mp3       黑胶唱片的沙沙声（vinyl-effect-loop-110210.mp3，和《不散》的 noise.mp3 是同一个文件）
写：
  Audio/music/night.mp3       背景音乐：
                              1. 结尾的静音剪到只剩 TAIL_GAP 秒（停一口气再从头来）
                              2. 降 PITCH_DOWN 个半音，像唱机转慢了（又低又慢）
                              3. 唱片走音（wow）：音高慢慢地上下飘，两条不同快慢的正弦叠在一起，不那么规律
                              4. 远处：放进一个很暗的大空间（各频段混响时间 RING，高频死得快），只留一点点原声（DRY，也闷掉）
                              混响的尾巴绕回开头，所以循环起来没有接缝；音高飘动在一圈里刚好走整数个来回，接缝处也对得上。
                              响度和原曲一样，游戏里由 NightMusic.MUSIC_DB 压低。
  Audio/music/vinyl.mp3       黑胶底噪：截 VINYL_LEN 秒，尾巴等功率交叉淡化到开头，能无缝循环。
                              和音乐不一样长，两个各自循环，噼啪声不会每圈落在同一个音上。
走廊里有人时（NightMusic.tense）。和《不散》的紧张声（低频脉动 + 钟表 + 玻璃）故意不一样，材料都是这个游戏自己的：
  Audio/music/tension_drone.mp3   这张唱片自己被拉长：原曲 DRONE_FROM 起的一段（最平稳、和声最满的地方）降一个八度，
                                  用 paulstretch 拉成 DRONE_LEN 秒的一片暗音，放进比唱片还暗的空间；首尾交叉淡化，无缝循环
  Audio/music/ghost_<梗>.mp3      梗的幽灵：Data/memes.json 里每个梗的声音样本（sound），降 GHOST_DOWN 个半音、拉成 GHOST_LEN 秒
                                  的低语，只留中频（像隔着墙），放进混响；无缝循环。没有声音样本的梗没有幽灵
  Audio/sfx/scan_ping.mp3         人脸识别的声呐：低低的一声「咚」，后面一条长长的暗尾巴（NightMusic 一下一下地放，越来越密）
  Audio/sfx/record_skip.mp3       唱片跳针：远处唱片的一小段卡住、连跳几下，每下一个咔，最后一下往下掉
  Audio/sfx/reverse_swell.mp3     倒放的一小段远处唱片：从无到有涨起来，到最响的地方突然断掉
音乐改了就重跑一次。要 ffmpeg（带 libmp3lame）、numpy、scipy。混响的噪声有固定种子，同样的输入出同样的文件。
"""

import subprocess
from pathlib import Path

import numpy as np
from scipy import signal

HERE = Path(__file__).resolve().parent
SOURCES = HERE.parent.parent.parent / "素材"
MUSIC_SRC = SOURCES / "bgm" / "循环.wav"
VINYL_SRC = SOURCES / "音效" / "黑胶底噪.mp3"
NIGHT = HERE / "night.mp3"
VINYL = HERE / "vinyl.mp3"
RATE = 44100

# 原曲到第几秒还有声音（之后是静音），剪掉静音后留多少秒空白再从头来
MUSIC_END = 81.5
TAIL_GAP = 1.5
# 降几个半音（同时变慢：像唱机转速不够）
PITCH_DOWN = 2.0
# 走音：(每圈来回几次的目标频率 Hz, 音高上下飘多少：0.004 = 0.4%)，两条叠在一起
WOW = [(0.18, 0.005), (0.47, 0.0025)]
# 远处的空间：各频段（BANDS 分开，低到高）响多久（RT60 秒）；高频死得快，所以暗
BANDS = [200, 800, 2500, 6000]
RING = [6.0, 5.0, 3.5, 2.0, 1.0]
REVERB_LEN = 7.0
LOWPASS = 2200.0      # 混响整个闷掉
HIGHPASS = 110.0      # 底下太浑的也去掉
DRY = 0.2             # 原声留多少
DRY_LOWPASS = 900.0   # 原声也闷掉，只听得出旋律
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


def encode(audio: np.ndarray, path: Path, rate: int, loop: bool = False) -> None:
    """写成 mp3。loop = True：要循环的文件，降采样在这里用 FFT 做（FFT 把文件当成一个圈），
    交给 ffmpeg 降的话它把首尾当成静音，接缝处会咔一下。"""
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


def detune(music: np.ndarray) -> np.ndarray:
    """降调变慢 + 走音，一圈首尾相接：按一个绕圈的读头位置在原曲上插值。"""
    n = len(music)
    m = int(round(n * 2.0 ** (PITCH_DOWN / 12.0)))     # 变慢以后多长
    i = np.arange(m)
    pos = i * (n / m)
    for hz, depth in WOW:
        k = max(1, round(hz * m / RATE))                 # 一圈里整数个来回，接缝处对得上
        pos = pos + depth * n / (2 * np.pi * k) * np.sin(2 * np.pi * k * i / m)
    ring = np.concatenate([music, music[:2]])            # 读头绕回开头
    pos = np.mod(pos, n)
    return np.stack([np.interp(pos, np.arange(n + 2), ring[:, c]) for c in range(2)], axis=1)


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
    encode(fit(drone, 0.95) if np.abs(drone).max() > 0.95 else drone, out, HALF_RATE, loop=True)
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
        encode(fit(ghost, 0.9) if np.abs(ghost).max() > 0.9 else ghost, out, HALF_RATE, loop=True)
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
    encode(fit(ping, 0.7), SFX / "scan_ping.mp3", HALF_RATE)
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
    encode(fit(out, 0.8), SFX / "record_skip.mp3", RATE)
    print("record_skip.mp3")


def make_reverse(far: np.ndarray) -> None:
    a, n = int(RATE * REVERSE_FROM), int(RATE * REVERSE_LEN)
    piece = far[a:a + n][::-1].copy()
    piece *= np.linspace(0.0, 1.0, n)[:, None] ** 2          # 从无到有
    f = int(RATE * 0.015)
    piece[-f:] *= np.linspace(1.0, 0.0, f)[:, None]          # 到最响的地方断掉
    encode(fit(piece, 0.8), SFX / "reverse_swell.mp3", HALF_RATE)
    print("reverse_swell.mp3")


def make_night() -> np.ndarray:
    src = decode(MUSIC_SRC)
    near = src[:int(RATE * (MUSIC_END + TAIL_GAP))].copy()
    fade = int(RATE * 0.5)                               # 剪掉的地方本来就是静音，保险起见淡一下
    near[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    slow = detune(near)
    n = len(slow)
    wet = np.stack([signal.oaconvolve(slow[:, c], ir) for c, ir in
                    enumerate(impulse(RING, REVERB_LEN, 0.1, 0.12, seed=1).T)], axis=1)
    tail = wet[n:]                                       # 尾巴绕回开头：循环时它本来就会响进下一圈
    wet = wet[:n]
    wet[:len(tail)] += tail
    wet = filtered(filtered(wet, "lowpass", LOWPASS), "highpass", HIGHPASS)
    wet *= rms(slow) / rms(wet)
    dry = filtered(slow, "lowpass", DRY_LOWPASS)
    dry *= rms(slow) / rms(dry)
    far = (1.0 - DRY) * wet + DRY * dry
    far *= rms(src[:int(RATE * MUSIC_END)]) / rms(far)  # 和原曲一样响，游戏里再压低
    peak = np.abs(far).max()
    if peak > 0.98:
        far *= 0.98 / peak
    encode(far, NIGHT, HALF_RATE, loop=True)
    print(f"{NIGHT.name}: {n / RATE:.2f} 秒（原曲 {len(near) / RATE:.2f} 秒，降 {PITCH_DOWN} 个半音）")
    return far


def make_vinyl() -> None:
    src = decode(VINYL_SRC)
    a, n, f = int(RATE * VINYL_FROM), int(RATE * VINYL_LEN), int(RATE * VINYL_FADE)
    body = src[a:a + n].copy()
    tail = src[a + n:a + n + f]
    k = np.linspace(0.0, np.pi / 2, f)[:, None]          # 噪声互不相关：等功率交叉淡化
    body[:f] = body[:f] * np.sin(k) + tail * np.cos(k)
    encode(body, VINYL, RATE, loop=True)
    print(f"{VINYL.name}: {n / RATE:.2f} 秒")


if __name__ == "__main__":
    far = make_night()
    make_vinyl()
    make_drone(decode(MUSIC_SRC))
    make_ghosts()
    make_ping()
    make_skip(far)
    make_reverse(far)
