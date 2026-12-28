"""Synthesises all Arrow Escape sound effects and the background music loop.

Everything is generated procedurally with numpy so the repository carries no
third-party audio. Run from the project root:

    python tool/audio/gen_audio.py
"""

from __future__ import annotations

import os
import wave

import numpy as np

SR = 44100
OUT_DIR = os.path.join("assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)

rng = np.random.default_rng(20261228)


def t(duration: float, sr: int = SR) -> np.ndarray:
    return np.arange(int(duration * sr)) / sr


def env_ad(t_: np.ndarray, attack: float, decay: float) -> np.ndarray:
    """Attack (linear) into exponential decay."""
    e = np.exp(-np.maximum(t_ - attack, 0) / decay)
    a = np.clip(t_ / max(attack, 1e-5), 0, 1)
    return a * e


def sweep(f0: float, f1: float, duration: float, curve: float = 1.0) -> np.ndarray:
    t_ = t(duration)
    k = (t_ / duration) ** curve
    f = f0 + (f1 - f0) * k
    phase = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(phase)


def tone(freq: float, duration: float, harmonics=((1.0, 1.0),), decay: float = 0.2,
         attack: float = 0.004, detune: float = 0.0) -> np.ndarray:
    t_ = t(duration)
    out = np.zeros_like(t_)
    for mult, amp in harmonics:
        f = freq * mult * (1 + detune)
        out += amp * np.sin(2 * np.pi * f * t_)
    return out * env_ad(t_, attack, decay)


def noise(duration: float, lowpass: int = 0) -> np.ndarray:
    n = rng.uniform(-1, 1, int(duration * SR))
    if lowpass > 0:
        # cheap moving average low-pass
        kernel = np.ones(lowpass) / lowpass
        n = np.convolve(n, kernel, mode="same")
    return n


def pad_to(x: np.ndarray, duration: float) -> np.ndarray:
    n = int(duration * SR)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def add(parts: list[tuple[np.ndarray, float]], duration: float) -> np.ndarray:
    """Mixes (signal, offset_seconds) pairs into one buffer."""
    out = np.zeros(int(duration * SR))
    for sig, off in parts:
        start = int(off * SR)
        end = min(start + len(sig), len(out))
        if end > start:
            out[start:end] += sig[: end - start]
    return out


def fade(x: np.ndarray, ms_in: float = 3, ms_out: float = 12) -> np.ndarray:
    n_in = min(len(x), int(SR * ms_in / 1000))
    n_out = min(len(x), int(SR * ms_out / 1000))
    y = x.copy()
    if n_in > 0:
        y[:n_in] *= np.linspace(0, 1, n_in)
    if n_out > 0:
        y[-n_out:] *= np.linspace(1, 0, n_out)
    return y


def normalize(x: np.ndarray, peak: float = 0.85) -> np.ndarray:
    m = np.max(np.abs(x))
    return x if m < 1e-9 else x * (peak / m)


def write_wav(name: str, x: np.ndarray, sr: int = SR, peak: float = 0.85) -> None:
    x = normalize(np.nan_to_num(x), peak)
    pcm = np.int16(x * 32767)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes(pcm.tobytes())
    print(f"wrote {path} ({len(pcm) / sr:.2f}s, {os.path.getsize(path) // 1024} KB)")


# ---------------------------------------------------------------------------
# Sound effects
# ---------------------------------------------------------------------------

def sfx_click() -> np.ndarray:
    click = tone(1250, 0.05, ((1, 1.0), (2, 0.25)), decay=0.012, attack=0.001)
    tick = noise(0.03, lowpass=4) * env_ad(t(0.03), 0.0005, 0.006) * 0.5
    body = tone(620, 0.06, ((1, 0.6),), decay=0.02)
    return fade(add([(click, 0), (tick, 0), (body, 0)], 0.07), 1, 8)


def sfx_tap() -> np.ndarray:
    pop = sweep(760, 1020, 0.09, 0.7) * env_ad(t(0.09), 0.002, 0.028)
    air = noise(0.06, lowpass=6) * env_ad(t(0.06), 0.001, 0.015) * 0.35
    return fade(add([(pop, 0), (air, 0)], 0.1), 1, 10)


def sfx_escape() -> np.ndarray:
    dur = 0.36
    glide = sweep(430, 1380, 0.2, 1.3) * env_ad(t(0.2), 0.012, 0.11) * 0.75
    air = noise(0.3, lowpass=3) * env_ad(t(0.3), 0.05, 0.085) * 0.5
    ping = tone(1568, 0.22, ((1, 1.0), (2.0, 0.25), (3.0, 0.08)), decay=0.07, attack=0.002) * 0.55
    sub = sweep(220, 520, 0.16, 1.0) * env_ad(t(0.16), 0.005, 0.07) * 0.35
    return fade(add([(glide, 0), (air, 0), (sub, 0), (ping, 0.13)], dur), 2, 25)


def sfx_error() -> np.ndarray:
    def buzz(freq: float) -> np.ndarray:
        raw = np.sin(2 * np.pi * freq * t(0.09)) + 0.45 * np.sin(2 * np.pi * freq * 2.01 * t(0.09))
        raw += 0.25 * np.sign(np.sin(2 * np.pi * freq * 0.5 * t(0.09)))
        return np.tanh(raw * 1.8) * env_ad(t(0.09), 0.004, 0.05)
    return fade(add([(buzz(165) * 0.8, 0), (buzz(124) * 0.8, 0.105)], 0.23), 2, 20)


def bell(freq: float, duration: float, decay: float, amp: float = 1.0) -> np.ndarray:
    return amp * tone(
        freq, duration,
        ((1, 1.0), (2.0, 0.38), (3.01, 0.16), (4.12, 0.08), (5.4, 0.04)),
        decay=decay, attack=0.003,
    )


def sfx_level_complete() -> np.ndarray:
    notes = [523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98]
    parts = []
    for i, f in enumerate(notes):
        parts.append((bell(f, 0.9 if i < 5 else 1.1, 0.22 if i < 5 else 0.34), i * 0.085))
    # soft pad to glue the arpeggio together
    pad = sum(tone(f, 0.95, ((1, 0.2), (2, 0.05)), decay=0.55, attack=0.2) for f in (261.63, 329.63, 392.0))
    parts.append((pad * 0.55, 0.02))
    shimmer = noise(1.1, lowpass=2) * env_ad(t(1.1), 0.25, 0.35) * 0.07
    parts.append((shimmer, 0.1))
    return fade(add(parts, 1.45), 3, 120)


def sfx_star() -> np.ndarray:
    ding = bell(1567.98, 0.6, 0.14)
    sparkle = bell(2349.3, 0.5, 0.1) * 0.4
    return fade(add([(ding, 0), (sparkle, 0)], 0.62), 2, 80)


def sfx_coin() -> np.ndarray:
    def blip(f: float) -> np.ndarray:
        s = tone(f, 0.09, ((1, 1), (3, 0.25), (5, 0.08)), decay=0.03, attack=0.001)
        return s * env_ad(t(0.09), 0.001, 0.04)
    return fade(add([(blip(987.77), 0), (blip(1318.51), 0.07)], 0.28), 1, 40)


def sfx_hint() -> np.ndarray:
    parts = []
    for i, f in enumerate((1567.98, 2093.0, 2637.02)):
        parts.append((bell(f, 0.5, 0.1) * 0.6, i * 0.07))
    parts.append((noise(0.45, lowpass=2) * env_ad(t(0.45), 0.08, 0.12) * 0.06, 0.02))
    return fade(add(parts, 0.62), 2, 80)


def sfx_undo() -> np.ndarray:
    d = sweep(920, 470, 0.16, 0.8) * env_ad(t(0.16), 0.004, 0.06)
    tick = bell(1318.5, 0.13, 0.035) * 0.25
    return fade(add([(d, 0), (tick, 0.02)], 0.2), 2, 20)


def sfx_unlock() -> np.ndarray:
    a = bell(783.99, 0.5, 0.12) * 0.8
    b = bell(1174.66, 0.6, 0.15) * 0.8
    return fade(add([(a, 0), (b, 0.09)], 0.8), 2, 90)


# ---------------------------------------------------------------------------
# Background music (seamless loop, 24 bars, 96 BPM, 60 s)
# ---------------------------------------------------------------------------

def marimba(freq: float, duration: float, amp: float = 1.0, decay: float = 0.22) -> np.ndarray:
    t_ = t(duration)
    x = (np.sin(2 * np.pi * freq * t_) * np.exp(-t_ / decay)
         + 0.32 * np.sin(2 * np.pi * freq * 3.93 * t_) * np.exp(-t_ / (decay * 0.35))
         + 0.10 * np.sin(2 * np.pi * freq * 9.8 * t_) * np.exp(-t_ / (decay * 0.12)))
    attack = np.clip(t_ / 0.004, 0, 1)
    rel = np.clip((duration - t_) / 0.03, 0, 1)
    return amp * x * attack * rel


def soft_bass(freq: float, duration: float, amp: float = 1.0) -> np.ndarray:
    t_ = t(duration)
    x = np.sin(2 * np.pi * freq * t_) + 0.25 * np.sin(2 * np.pi * freq * 2 * t_)
    e = np.clip(t_ / 0.02, 0, 1) * np.exp(-t_ / (duration * 0.55)) * np.clip((duration - t_) / 0.06, 0, 1)
    return amp * x * e


def soft_pad(freqs: list[float], duration: float, amp: float = 1.0) -> np.ndarray:
    t_ = t(duration)
    x = np.zeros_like(t_)
    for f in freqs:
        x += np.sin(2 * np.pi * f * t_ + 0.3) + 0.3 * np.sin(2 * np.pi * f * 2.003 * t_)
        x += 0.18 * np.sin(2 * np.pi * f * 1.003 * t_)
    e = np.clip(t_ / 0.9, 0, 1) * np.clip((duration - t_) / 0.9, 0, 1)
    return amp * x * e / len(freqs)


def build_music() -> np.ndarray:
    bpm = 96.0
    beat = 60.0 / bpm
    bar = 4 * beat
    bars = 24
    total = bars * bar  # 60.0 s
    n = int(total * SR)
    buf = np.zeros(n)

    def put(sig: np.ndarray, at: float, gain: float = 1.0) -> None:
        start = int((at % total) * SR)
        idx = (start + np.arange(len(sig))) % n  # wrap → seamless loop
        np.add.at(buf, idx, sig * gain)

    def midi(m: float) -> float:
        return 440.0 * 2 ** ((m - 69) / 12)

    # vi – IV – I – V in C major (A minor feel, warm and hopeful)
    progression = [
        # (bass root midi, chord tones midi, melody scale shift)
        (45, [57, 60, 64, 67], 0),    # Am7
        (41, [53, 57, 60, 64], 0),    # Fmaj7
        (48, [60, 64, 67, 72], 0),    # C
        (43, [55, 59, 62, 67], 0),    # G
    ]

    # Pentatonic melody motif (midi offsets relative to C5=72) using A minor pentatonic
    # 16 eighth-notes per bar; -1 means rest.
    melodies = [
        [69, -1, 72, 76, -1, 74, 72, -1, 69, -1, 67, 69, 72, -1, 76, -1],
        [77, -1, 76, 72, -1, 69, 72, -1, 74, -1, 72, 69, 67, -1, 69, -1],
        [72, -1, 76, 79, -1, 76, 74, -1, 72, -1, 74, 76, 79, -1, 76, -1],
        [74, -1, 72, 69, -1, 67, 69, -1, 72, -1, 74, 76, 72, -1, 69, -1],
        [76, -1, 79, 81, -1, 79, 76, -1, 74, -1, 76, 79, 76, -1, 72, -1],
        [69, -1, 72, 76, -1, 79, 76, -1, 74, -1, 72, 69, 72, -1, -1, -1],
    ]

    for b in range(bars):
        bar_start = b * bar
        root, chord, _ = progression[b % 4]
        phrase = (b // 4) % len(melodies)
        melody = melodies[phrase]

        # Pad: one long chord per bar (slightly overlapping)
        put(soft_pad([midi(m) for m in chord], bar + 0.6, amp=0.20), bar_start, 1.0)

        # Bass: root on beat 1, fifth-ish pickup on beat 3
        put(soft_bass(midi(root - 12), beat * 1.8, amp=0.42), bar_start)
        put(soft_bass(midi(root - 12), beat * 1.2, amp=0.28), bar_start + 2 * beat)
        put(soft_bass(midi(root - 5), beat * 0.9, amp=0.22), bar_start + 3.5 * beat)

        # Soft shaker on eighth notes, accenting off-beats
        for e in range(16):
            if b < 2 and e % 2 == 0:
                continue  # sparser intro
            g = 0.030 if e % 2 == 0 else 0.048
            sh = noise(0.05, lowpass=2) * env_ad(t(0.05), 0.002, 0.012) * g
            put(sh, bar_start + e * beat / 2)

        # Kick-ish soft thump on beats 1 and 3 from bar 2 onwards
        if b >= 2:
            for beat_idx in (0, 2):
                th = sweep(120, 48, 0.16, 0.6) * env_ad(t(0.16), 0.003, 0.06) * 0.30
                put(th, bar_start + beat_idx * beat)

        # Marimba chords on beats 1 and 3 (broken chord feel)
        arp = [chord[0], chord[1], chord[2], chord[3]]
        pattern = [0, 1, 2, 3, 2, 1, 2, 1]
        for i, idx in enumerate(pattern):
            g = 0.11 if i % 2 == 0 else 0.075
            put(marimba(midi(arp[idx]), beat * 0.9, amp=g, decay=0.28), bar_start + i * beat / 2)

        # Melody (enters at bar 3 / phrase 0 after intro bars)
        if b >= 2:
            for i, m in enumerate(melody):
                if m < 0:
                    continue
                vel = 0.30 if i % 4 == 0 else 0.22
                put(marimba(midi(m), beat * 1.6, amp=vel, decay=0.42), bar_start + i * beat / 2)
                # gentle octave sparkle on accents
                if i % 8 == 2:
                    put(marimba(midi(m + 12), beat * 0.8, amp=0.055, decay=0.25), bar_start + i * beat / 2 + 0.01)

    # Gentle low-pass warmth (global one-pole smoothing) and normalisation
    alpha = 0.72
    smooth = np.copy(buf)
    for _ in range(1):
        smooth = alpha * smooth + (1 - alpha) * np.concatenate([[smooth[-1]], smooth[:-1]])
    # Mix smoothed and raw to keep some brightness
    buf = 0.55 * buf + 0.55 * smooth

    # Soft-knee limit to glue it together, keep loop peak ~0.62
    buf = np.tanh(buf * 1.15) / 1.15
    peak = np.max(np.abs(buf))
    return buf * (0.62 / peak)


def main() -> None:
    write_wav("sfx_click.wav", sfx_click(), peak=0.7)
    write_wav("sfx_tap.wav", sfx_tap(), peak=0.6)
    write_wav("sfx_escape.wav", sfx_escape(), peak=0.82)
    write_wav("sfx_error.wav", sfx_error(), peak=0.62)
    write_wav("sfx_level_complete.wav", sfx_level_complete(), peak=0.85)
    write_wav("sfx_star.wav", sfx_star(), peak=0.75)
    write_wav("sfx_coin.wav", sfx_coin(), peak=0.7)
    write_wav("sfx_hint.wav", sfx_hint(), peak=0.7)
    write_wav("sfx_undo.wav", sfx_undo(), peak=0.6)
    write_wav("sfx_unlock.wav", sfx_unlock(), peak=0.75)
    music = build_music()
    # Music at 32 kHz keeps the asset light while staying clean for a casual loop.
    pcm = np.int16(np.clip(music, -1, 1) * 32767)
    path = os.path.join(OUT_DIR, "music_main.wav")
    target_sr = 32000
    # resample by linear interpolation
    src_idx = np.linspace(0, len(pcm) - 1, int(len(pcm) * target_sr / SR))
    resampled = np.interp(src_idx, np.arange(len(pcm)), pcm).astype(np.int16)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(target_sr)
        f.writeframes(resampled.tobytes())
    print(f"wrote {path} ({len(resampled) / target_sr:.2f}s, {os.path.getsize(path) // 1024} KB)")


if __name__ == "__main__":
    main()
