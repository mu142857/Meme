"""生成仪器的电子音。

    python3 Audio/sfx/make_sounds.py

别的音效是从《不散》（Linger/house-rules/Sound Effects）拷过来的录音；这里几个是监控设备自己的声音，
用不着录：读数窗的「嘀」、封存的警报、对讲机的沙沙声，直接合成，听起来就是小喇叭里出来的。
写进本目录（Shared/sfx.gd 按名字取）：
  beep.wav     读数出结果：一声「嘀」
  blip.wav     读数窗闪的时候：很短的一下
  alarm.wav    封存：两个音来回的警报，和屏幕闪红一样长（约 1.3 秒）
  purge.wav    「清除成功」：一低一高两声
  ding.wav     传送抽屉到件：一声小铃
  ptt.wav      按下对讲机：一下沙沙的静噪
  ptt_off.wav  对讲机松开：更短、更轻的一下
  type.wav     字幕一个字一个字出来：很轻的一下「嗒」
"""

import os
import wave

import numpy as np

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))

rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def env(n, attack, release):
    """线性起、线性收的包络，attack / release 单位是秒。"""
    e = np.ones(n)
    a = max(1, int(RATE * attack))
    r = max(1, int(RATE * release))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def tone(freq, seconds, harmonics=(1.0,), attack=0.003, release=0.02):
    """小喇叭的音：基音加几个奇次谐波（越多越像方波）。"""
    x = t(seconds)
    y = sum(a * np.sin(2 * np.pi * freq * (2 * k + 1) * x) for k, a in enumerate(harmonics))
    return y / sum(harmonics) * env(len(x), attack, release)


def band_noise(seconds, lo, hi):
    """lo～hi 赫兹的噪声（频域里把别的频率清零）。"""
    n = int(RATE * seconds)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec[(f < lo) | (f > hi)] = 0
    y = np.fft.irfft(spec, n)
    return y / np.max(np.abs(y))


def write(name, y, gain):
    y = np.clip(y * gain, -1, 1)
    with wave.open(os.path.join(HERE, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((y * 32767).astype("<i2").tobytes())


def main():
    write("beep.wav", tone(1600, 0.09, (1.0, 0.25)), 0.4)
    write("blip.wav", tone(2400, 0.025, (1.0,), 0.002, 0.012), 0.22)

    # 警报：960 / 720 赫兹各 0.16 秒，来回四次，最后一个音拖长慢慢收
    parts = []
    for i in range(4):
        parts.append(tone(960, 0.16, (1.0, 0.35, 0.15), 0.004, 0.01))
        parts.append(tone(720, 0.16 if i < 3 else 0.3, (1.0, 0.35, 0.15), 0.004, 0.01 if i < 3 else 0.2))
    write("alarm.wav", np.concatenate(parts), 0.32)

    write("purge.wav", np.concatenate([tone(784, 0.09, (1.0, 0.2)), np.zeros(int(RATE * 0.03)),
                                       tone(1175, 0.18, (1.0, 0.2), 0.003, 0.08)]), 0.35)

    # 小铃：基音按指数衰减，加一个不成整数倍的泛音（金属味）
    x = t(0.6)
    bell = (np.sin(2 * np.pi * 1320 * x) + 0.4 * np.sin(2 * np.pi * 1320 * 2.76 * x) * np.exp(-x * 9)) * np.exp(-x * 6)
    write("ding.wav", bell * env(len(x), 0.002, 0.05), 0.3)

    # 对讲机：带通噪声，开头一下咔，很快收掉
    n = band_noise(0.14, 700, 3200)
    n *= np.exp(-t(0.14) * 18) * env(len(n), 0.002, 0.03)
    n[:int(RATE * 0.004)] += 0.8 * np.sign(np.sin(np.linspace(0, 6 * np.pi, int(RATE * 0.004))))
    write("ptt.wav", n, 0.35)
    m = band_noise(0.08, 900, 3000) * np.exp(-t(0.08) * 30) * env(int(RATE * 0.08), 0.002, 0.02)
    write("ptt_off.wav", m, 0.22)

    tick = band_noise(0.03, 2500, 7000) * np.exp(-t(0.03) * 150)
    write("type.wav", tick, 0.18)


if __name__ == "__main__":
    main()
