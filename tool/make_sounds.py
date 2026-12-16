"""Tổng hợp 3 âm báo cho app (không dùng file của bên thứ ba).

Chạy: python tool/make_sounds.py
Ghi ra: android/app/src/main/res/raw/*.wav và ios/Runner/*.wav
(WAV PCM 16-bit mono 22.05 kHz, dưới 30 giây để iOS phát được.)
"""
import math
import os
import random
import struct
import wave

RATE = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIRS = [
    os.path.join(ROOT, "android", "app", "src", "main", "res", "raw"),
    os.path.join(ROOT, "ios", "Runner"),
]


def strike(buf, start_s, partials, decay_s, amp, attack_s=0.004):
    """Một tiếng gõ: tổng các họa âm (tần số, biên độ tương đối, hệ số tắt dần)."""
    start = int(start_s * RATE)
    length = int(decay_s * 6 * RATE)
    for i in range(length):
        idx = start + i
        if idx >= len(buf):
            break
        t = i / RATE
        env = min(1.0, t / attack_s) * math.exp(-t / decay_s)
        s = 0.0
        for f, a, d in partials:
            s += a * math.exp(-t / (decay_s * d)) * math.sin(2 * math.pi * f * t)
        buf[idx] += amp * env * s


def write(name, buf):
    peak = max(1e-9, max(abs(x) for x in buf))
    data = b"".join(struct.pack("<h", int(32767 * 0.85 * x / peak)) for x in buf)
    for d in OUT_DIRS:
        os.makedirs(d, exist_ok=True)
        with wave.open(os.path.join(d, name + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(data)
    print("ghi", name, round(len(buf) / RATE, 1), "giây")


def chuong_gio():
    rnd = random.Random(7)
    buf = [0.0] * int(6 * RATE)
    notes = [1318.5, 1568.0, 1760.0, 2093.0, 2349.3]  # thang ngũ cung
    t = 0.0
    for _ in range(14):
        f = rnd.choice(notes)
        strike(buf, t, [(f, 1.0, 1.0), (f * 2.76, 0.35, 0.5), (f * 5.4, 0.12, 0.3)], 0.55, 0.6)
        t += rnd.uniform(0.12, 0.38)
        if t > 4.2:
            break
    return buf


def chuong_chua():
    buf = [0.0] * int(14 * RATE)
    f = 196.0  # nốt Sol trầm
    partials = [(f * 0.5, 0.5, 1.6), (f, 1.0, 1.0), (f * 2.0, 0.55, 0.7), (f * 2.4, 0.4, 0.6),
                (f * 3.0, 0.25, 0.45), (f * 4.2, 0.15, 0.3), (f * 1.003, 0.6, 1.0)]
    for start in (0.0, 4.5, 9.0):
        strike(buf, start, partials, 1.7, 0.7, attack_s=0.008)
    return buf


def mo_go():
    buf = [0.0] * int(4 * RATE)
    t = 0.0
    for gap in [0.55, 0.55, 0.55, 0.4, 0.3, 0.22, 0.18, 0.15, 0.15]:
        strike(buf, t, [(520.0, 1.0, 1.0), (1180.0, 0.45, 0.6), (2050.0, 0.15, 0.4)], 0.045, 0.8, attack_s=0.001)
        t += gap
    return buf


if __name__ == "__main__":
    write("chuong_gio", chuong_gio())
    write("chuong_chua", chuong_chua())
    write("mo_go", mo_go())
