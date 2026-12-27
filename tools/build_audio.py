"""Procedural analog Cold War military radio & Foley audio generator.

Pure Python DSP using numpy and wave. Exports 44.1 kHz, 16-bit PCM mono WAV
files into assets/audio/. Peak-normalized with zero clipping.
"""

import os
import wave
import numpy as np

SR = 44100
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets",
    "audio",
)


def _t(dur):
    return np.linspace(0.0, dur, int(SR * dur), endpoint=False, dtype=np.float64)


def _noise(n, seed=0):
    rng = np.random.default_rng(seed)
    return rng.uniform(-1.0, 1.0, n)


def _bandpass_fft(sig, low_hz, high_hz):
    freqs = np.fft.rfftfreq(len(sig), d=1.0 / SR)
    spec = np.fft.rfft(sig)
    mask = (freqs >= low_hz) & (freqs <= high_hz)
    # Soft cosine roll-off edges
    filt = np.zeros_like(freqs)
    filt[mask] = 1.0
    bw = max(40.0, (high_hz - low_hz) * 0.15)
    lo_edge = (freqs >= max(0.0, low_hz - bw)) & (freqs < low_hz)
    hi_edge = (freqs > high_hz) & (freqs <= high_hz + bw)
    filt[lo_edge] = 0.5 * (1.0 - np.cos(np.pi * (freqs[lo_edge] - (low_hz - bw)) / bw))
    filt[hi_edge] = 0.5 * (1.0 + np.cos(np.pi * (freqs[hi_edge] - high_hz) / bw))
    return np.fft.irfft(spec * filt, n=len(sig))


def _lowpass_fft(sig, cutoff_hz):
    return _bandpass_fft(sig, 0.0, cutoff_hz)


def _highpass_fft(sig, cutoff_hz):
    return _bandpass_fft(sig, cutoff_hz, SR * 0.49)


def _normalize(sig, peak_db=-1.5):
    peak = float(np.max(np.abs(sig)))
    if peak < 1e-8:
        return sig
    target = 10.0 ** (peak_db / 20.0)
    return sig * (target / peak)


def _fade_edges(sig, fade_in_ms=4.0, fade_out_ms=12.0):
    out = sig.copy()
    fi = min(len(out) // 2, int(SR * fade_in_ms / 1000.0))
    fo = min(len(out) // 2, int(SR * fade_out_ms / 1000.0))
    if fi > 1:
        out[:fi] *= np.linspace(0.0, 1.0, fi)
    if fo > 1:
        out[-fo:] *= np.linspace(1.0, 0.0, fo)
    return out


def _save_wav(name, sig, peak_db=-1.5):
    os.makedirs(OUT_DIR, exist_ok=True)
    sig = _fade_edges(sig)
    sig = _normalize(sig, peak_db=peak_db)
    pcm = np.clip(sig * 32767.0, -32767, 32767).astype(np.int16)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    return path


# ---------------------------------------------------------------------------
# 5 Mandatory Distinguishable Blind-Fire Cues
# ---------------------------------------------------------------------------
def build_sfx_wall_ricochet():
    t = _t(0.42)
    # Sharp metallic impact ping + descending high-Q sweep whine
    f_sweep = 3600.0 * np.exp(-t * 6.5) + 420.0
    phase = 2.0 * np.pi * np.cumsum(f_sweep) / SR
    whine = np.sin(phase) * np.exp(-t * 7.5)
    ping = (
        np.sin(2 * np.pi * 2480 * t) * np.exp(-t * 28.0) * 0.7
        + np.sin(2 * np.pi * 4120 * t) * np.exp(-t * 36.0) * 0.45
    )
    click = _bandpass_fft(_noise(len(t), 1), 1500, 6500) * np.exp(-t * 95.0) * 0.9
    return _save_wav("sfx_wall_ricochet.wav", whine * 0.75 + ping + click)


def build_sfx_empty_whiff():
    t = _t(0.36)
    # Soft muffled dry air swoosh + distant hollow thump
    air = _bandpass_fft(_noise(len(t), 2), 280, 1400)
    env = np.sin(np.pi * np.clip(t / 0.24, 0.0, 1.0)) ** 1.6
    thump = np.sin(2 * np.pi * 92 * t) * np.exp(-t * 16.0) * 0.25
    return _save_wav("sfx_empty_whiff.wav", air * env * 0.85 + thump, peak_db=-4.5)


def build_sfx_enemy_thud():
    t = _t(0.28)
    # Heavy low-mid kevlar/body impact thud + muffled grit burst
    f_drop = 155.0 * np.exp(-t * 18.0) + 48.0
    body = np.sin(2 * np.pi * np.cumsum(f_drop) / SR) * np.exp(-t * 14.0)
    grit = _bandpass_fft(_noise(len(t), 3), 240, 1800) * np.exp(-t * 32.0) * 0.65
    punch = _lowpass_fft(_noise(len(t), 4), 450) * np.exp(-t * 40.0) * 0.8
    return _save_wav("sfx_enemy_thud.wav", body * 1.1 + grit + punch)


def build_sfx_shield_shatter():
    t = _t(0.46)
    # High-voltage capacitor crack + crystalline electric arc shatter
    crack = _highpass_fft(_noise(len(t), 5), 1800) * np.exp(-t * 38.0) * 1.1
    arc = _bandpass_fft(_noise(len(t), 6), 2400, 9500) * (
        0.5 + 0.5 * np.sin(2 * np.pi * 58 * t)
    ) * np.exp(-t * 7.5)
    shards = np.zeros_like(t)
    rng = np.random.default_rng(7)
    for _ in range(9):
        f0 = rng.uniform(2200, 6800)
        d0 = rng.uniform(0.0, 0.14)
        mask = t >= d0
        dt = t[mask] - d0
        shards[mask] += np.sin(2 * np.pi * f0 * dt) * np.exp(-dt * 26.0) * 0.22
    drop = np.sin(2 * np.pi * np.cumsum(900 * np.exp(-t * 14) + 110) / SR) * np.exp(-t * 11.0)
    return _save_wav("sfx_shield_shatter.wav", crack + arc * 0.7 + shards + drop * 0.5)


def build_sfx_kill_static():
    t = _t(0.62)
    # Dead-carrier squelch click + ~400ms VHF static dropout + flatline beep
    sq_click = _bandpass_fft(_noise(len(t), 8), 800, 4800) * np.exp(-t * 140.0) * 1.2
    static_env = np.where((t >= 0.02) & (t <= 0.42), 1.0, 0.0)
    static_env *= np.exp(-np.maximum(0.0, t - 0.18) * 3.8)
    vhf = _bandpass_fft(_noise(len(t), 9), 500, 4200) * static_env * 0.85
    # Dropout stutter near 0.26s
    stutter = np.where((t > 0.25) & (t < 0.285), 0.15, 1.0)
    vhf *= stutter
    flat_env = np.where((t >= 0.34) & (t <= 0.60), np.exp(-(t - 0.34) * 5.0), 0.0)
    flatline = np.sin(2 * np.pi * 1040.0 * t) * flat_env * 0.55
    return _save_wav("sfx_kill_static.wav", sq_click + vhf + flatline)


# ---------------------------------------------------------------------------
# Additional Tactical & Radio Cues
# ---------------------------------------------------------------------------
def build_sfx_aps_intercept():
    t = _t(0.32)
    zap = np.sin(2 * np.pi * np.cumsum(2600 * np.exp(-t * 20) + 280) / SR) * np.exp(-t * 18.0)
    pop = _bandpass_fft(_noise(len(t), 10), 1200, 8000) * np.exp(-t * 32.0) * 0.9
    thump = np.sin(2 * np.pi * 110 * t) * np.exp(-t * 22.0) * 0.55
    return _save_wav("sfx_aps_intercept.wav", zap * 0.8 + pop + thump)


def build_sfx_mine_detonate():
    t = _t(0.75)
    boom_f = 125.0 * np.exp(-t * 9.0) + 34.0
    boom = np.sin(2 * np.pi * np.cumsum(boom_f) / SR) * np.exp(-t * 5.5)
    blast = _lowpass_fft(_noise(len(t), 11), 2200) * np.exp(-t * 6.5)
    debris = _bandpass_fft(_noise(len(t), 12), 1800, 7200) * np.exp(-t * 11.0) * 0.55
    return _save_wav("sfx_mine_detonate.wav", boom * 1.1 + blast * 0.9 + debris)


def build_sfx_mortar_fire():
    t = _t(0.55)
    thoomp_f = 175.0 * np.exp(-t * 11.0) + 52.0
    thoomp = np.sin(2 * np.pi * np.cumsum(thoomp_f) / SR) * np.exp(-t * 9.5)
    puff = _bandpass_fft(_noise(len(t), 13), 180, 1200) * np.exp(-t * 12.0) * 0.75
    tube = np.sin(2 * np.pi * 310 * t) * np.exp(-t * 16.0) * 0.25
    return _save_wav("sfx_mortar_fire.wav", thoomp + puff + tube)


def build_sfx_sniper_shot():
    t = _t(0.62)
    crack = _highpass_fft(_noise(len(t), 14), 1000) * np.exp(-t * 48.0) * 1.25
    boom = np.sin(2 * np.pi * np.cumsum(240 * np.exp(-t * 20) + 55) / SR) * np.exp(-t * 12.0)
    tail = _bandpass_fft(_noise(len(t), 15), 250, 2600) * np.exp(-t * 5.8) * 0.55
    return _save_wav("sfx_sniper_shot.wav", crack + boom * 0.95 + tail)


def build_sfx_flashbang():
    t = _t(0.70)
    pop = _bandpass_fft(_noise(len(t), 16), 900, 9000) * np.exp(-t * 28.0) * 1.1
    ring = np.sin(2 * np.pi * 3180.0 * t) * np.exp(-t * 3.8) * 0.26
    thud = np.sin(2 * np.pi * 95 * t) * np.exp(-t * 14.0) * 0.65
    return _save_wav("sfx_flashbang.wav", pop + ring + thud)


def build_sfx_airstrike_alert():
    t = _t(0.88)
    # Low Cold War klaxon double-pulse
    env = np.where((t >= 0.02) & (t <= 0.34), 1.0, 0.0)
    env += np.where((t >= 0.44) & (t <= 0.78), 1.0, 0.0)
    env = _lowpass_fft(env, 45.0)
    base = np.sin(2 * np.pi * 415.0 * t) * 0.7 + np.sin(2 * np.pi * 622.0 * t) * 0.35
    return _save_wav("sfx_airstrike_alert.wav", base * env, peak_db=-3.0)


def build_sfx_df_ping():
    t = _t(0.38)
    # Analog direction-finding radar ping
    ping = (
        np.sin(2 * np.pi * 1320.0 * t) * 0.85
        + np.sin(2 * np.pi * 2640.0 * t) * 0.15
    ) * np.exp(-t * 9.5)
    return _save_wav("sfx_df_ping.wav", ping, peak_db=-3.5)


def build_sfx_relay_capture():
    t = _t(0.54)
    # Two-tone tactical confirmation chime (analog radio relay lock)
    tone1 = np.sin(2 * np.pi * 660.0 * t) * np.where(t < 0.18, np.exp(-t * 6.0), 0.0)
    tone2 = np.sin(2 * np.pi * 990.0 * t) * np.where(t >= 0.18, np.exp(-(t - 0.18) * 5.0), 0.0)
    return _save_wav("sfx_relay_capture.wav", tone1 + tone2, peak_db=-3.0)


def build_sfx_graze_heartbeat():
    t = _t(0.80)
    # Tense double lub-dub + subtle sub-bass drop
    lub = np.sin(2 * np.pi * 58.0 * t) * np.exp(-((t - 0.10) / 0.055) ** 2)
    dub = np.sin(2 * np.pi * 50.0 * t) * np.exp(-((t - 0.28) / 0.048) ** 2) * 0.8
    lub2 = np.sin(2 * np.pi * 56.0 * t) * np.exp(-((t - 0.54) / 0.058) ** 2) * 0.68
    sub = np.sin(2 * np.pi * np.cumsum(72 * np.exp(-t * 2.5) + 34) / SR) * np.exp(-t * 2.8) * 0.35
    return _save_wav("sfx_graze_heartbeat.wav", lub + dub + lub2 + sub)


def build_sfx_ui_click():
    t = _t(0.06)
    # Crisp mechanical toggle switch click
    click = _bandpass_fft(_noise(len(t), 17), 1600, 7500) * np.exp(-t * 190.0)
    snap = np.sin(2 * np.pi * 1240.0 * t) * np.exp(-t * 140.0) * 0.45
    return _save_wav("sfx_ui_click.wav", click + snap, peak_db=-5.0)


def build_amb_war_room():
    t = _t(6.0)
    # Loopable low-pass CRT/HVAC hum + very subtle radio bed
    hum = (
        np.sin(2 * np.pi * 60.0 * t) * 0.35
        + np.sin(2 * np.pi * 120.0 * t) * 0.14
        + np.sin(2 * np.pi * 180.0 * t) * 0.06
    )
    hvac = _lowpass_fft(_noise(len(t), 20), 260.0) * 0.9
    radio_bed = _bandpass_fft(_noise(len(t), 21), 500.0, 2200.0) * (
        0.04 + 0.03 * np.sin(2 * np.pi * 0.5 * t)
    )
    sig = hum * 0.45 + hvac * 0.55 + radio_bed
    return _save_wav("amb_war_room.wav", sig, peak_db=-12.0)


BUILDERS = [
    build_sfx_wall_ricochet,
    build_sfx_empty_whiff,
    build_sfx_enemy_thud,
    build_sfx_shield_shatter,
    build_sfx_kill_static,
    build_sfx_aps_intercept,
    build_sfx_mine_detonate,
    build_sfx_mortar_fire,
    build_sfx_sniper_shot,
    build_sfx_flashbang,
    build_sfx_airstrike_alert,
    build_sfx_df_ping,
    build_sfx_relay_capture,
    build_sfx_graze_heartbeat,
    build_sfx_ui_click,
    build_amb_war_room,
]


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    return [fn() for fn in BUILDERS]


if __name__ == "__main__":
    out = build_all()
    print(f"[build_audio] Generated {len(out)} WAV files in {OUT_DIR}")
    for p in out:
        print(f"  {os.path.basename(p)}: {os.path.getsize(p):,} bytes")
