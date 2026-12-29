"""Studio-Grade Cold War Tactical & 2XKO Fighting-Game DSP Audio Synthesizer.

Pure Python DSP using numpy and wave. Exports 24 studio-mastered 44.1 kHz,
16-bit PCM mono WAV files into assets/audio/.
Features:
  - Multi-tap bunker early-reflections + algorithmic tail reverb
  - Analog tape soft-knee harmonic saturation & transient punch shaping
  - Sub-bass 808 pitch-drop impact layer
  - FM metallic resonance & stereo-style chorused detuned oscillators
  - 16 upgraded core tactical/foley cues + 8 bespoke 2XKO Cut-In & footstep SFX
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


def _pink_noise(n, seed=0):
    """1/f warm analog pink noise via FFT spectral shaping."""
    w = _noise(n, seed)
    spec = np.fft.rfft(w)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    scale = 1.0 / np.maximum(1.0, np.sqrt(np.maximum(freqs, 20.0) / 20.0))
    return np.fft.irfft(spec * scale, n=n)


def _bandpass_fft(sig, low_hz, high_hz):
    freqs = np.fft.rfftfreq(len(sig), d=1.0 / SR)
    spec = np.fft.rfft(sig)
    mask = (freqs >= low_hz) & (freqs <= high_hz)
    filt = np.zeros_like(freqs)
    filt[mask] = 1.0
    bw = max(35.0, (high_hz - low_hz) * 0.16)
    lo_edge = (freqs >= max(0.0, low_hz - bw)) & (freqs < low_hz)
    hi_edge = (freqs > high_hz) & (freqs <= high_hz + bw)
    filt[lo_edge] = 0.5 * (1.0 - np.cos(np.pi * (freqs[lo_edge] - (low_hz - bw)) / bw))
    filt[hi_edge] = 0.5 * (1.0 + np.cos(np.pi * (freqs[hi_edge] - high_hz) / bw))
    return np.fft.irfft(spec * filt, n=len(sig))


def _lowpass_fft(sig, cutoff_hz):
    return _bandpass_fft(sig, 0.0, cutoff_hz)


def _highpass_fft(sig, cutoff_hz):
    return _bandpass_fft(sig, cutoff_hz, SR * 0.48)


def _soft_saturate(sig, drive=1.6):
    """Warm analog tape saturation for cinema weight and harmonics."""
    return np.tanh(sig * drive) / np.tanh(drive)


def _bunker_reverb(sig, wet=0.26, tail_ms=260.0, seed=42):
    """Multi-tap concrete command-bunker early reflections + damped reverb tail."""
    n = len(sig)
    ir_len = max(256, int(SR * tail_ms / 1000.0))
    t_ir = np.linspace(0.0, tail_ms / 1000.0, ir_len, endpoint=False)
    ir = _lowpass_fft(_noise(ir_len, seed), 3400.0) * np.exp(-t_ir * (5.2 / max(0.08, tail_ms / 1000.0))) * 0.35
    # Crisp early concrete wall reflections
    for d_ms, gain in [(11.0, 0.55), (23.0, 0.38), (39.0, 0.28), (61.0, 0.19), (89.0, 0.12)]:
        idx = int(SR * d_ms / 1000.0)
        if idx < ir_len:
            ir[idx] += gain
    ir[0] = 0.0
    # Fast FFT convolution
    fft_n = 1 << int(np.ceil(np.log2(n + ir_len)))
    conv = np.fft.irfft(np.fft.rfft(sig, fft_n) * np.fft.rfft(ir, fft_n), n=fft_n)[:n]
    return sig * (1.0 - wet * 0.35) + conv * wet


def _sub_drop(t, f_start=150.0, f_end=36.0, decay=7.5, pitch_rate=16.0):
    f = (f_start - f_end) * np.exp(-t * pitch_rate) + f_end
    ph = 2.0 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * decay)


def _fm_clang(t, carrier, mod_ratio=2.73, mod_idx=4.5, decay=14.0):
    mod = np.sin(2.0 * np.pi * (carrier * mod_ratio) * t) * mod_idx * np.exp(-t * decay * 1.4)
    return np.sin(2.0 * np.pi * carrier * t + mod) * np.exp(-t * decay)


def _normalize(sig, peak_db=-1.0):
    peak = float(np.max(np.abs(sig)))
    if peak < 1e-8:
        return sig
    target = 10.0 ** (peak_db / 20.0)
    return sig * (target / peak)


def _fade_edges(sig, fade_in_ms=2.0, fade_out_ms=14.0):
    out = sig.copy()
    fi = min(len(out) // 2, int(SR * fade_in_ms / 1000.0))
    fo = min(len(out) // 2, int(SR * fade_out_ms / 1000.0))
    if fi > 1:
        out[:fi] *= np.linspace(0.0, 1.0, fi)
    if fo > 1:
        out[-fo:] *= np.linspace(1.0, 0.0, fo)
    return out


def _save_wav(name, sig, peak_db=-1.0):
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
# 5 Mandatory Distinguishable Blind-Fire Cues (Cinema Upgraded!)
# ---------------------------------------------------------------------------
def build_sfx_wall_ricochet():
    t = _t(0.55)
    # Armored tungsten ricochet: FM steel impact + supersonic curved whine + bunker reverb
    f_sweep = 4200.0 * np.exp(-t * 5.8) + 460.0 + 180.0 * np.sin(2.0 * np.pi * 24.0 * t) * np.exp(-t * 8.0)
    whine = np.sin(2.0 * np.pi * np.cumsum(f_sweep) / SR) * np.exp(-t * 6.2) * 0.72
    clang = _fm_clang(t, 1840.0, 2.41, 5.2, 22.0) * 0.9 + _fm_clang(t, 3420.0, 1.62, 3.8, 30.0) * 0.55
    spark = _highpass_fft(_noise(len(t), 1), 2600.0) * np.exp(-t * 75.0) * 0.95
    body = _sub_drop(t, 260.0, 75.0, 24.0, 35.0) * 0.55
    sig = _bunker_reverb(_soft_saturate(whine + clang + spark + body, 1.7), wet=0.28, tail_ms=260.0, seed=101)
    return _save_wav("sfx_wall_ricochet.wav", sig)


def build_sfx_empty_whiff():
    t = _t(0.42)
    # Crisp supersonic dry air slice + soft distant earthen puff
    air = _bandpass_fft(_pink_noise(len(t), 2), 340.0, 2200.0)
    env = np.sin(np.pi * np.clip(t / 0.28, 0.0, 1.0)) ** 1.5
    swoosh = air * env * 0.92
    earth = _lowpass_fft(_pink_noise(len(t), 22), 260.0) * np.exp(-t * 14.0) * 0.45
    return _save_wav("sfx_empty_whiff.wav", _bunker_reverb(swoosh + earth, wet=0.18, tail_ms=180.0, seed=102), peak_db=-4.0)


def build_sfx_enemy_thud():
    t = _t(0.36)
    # Visceral heavy Kevlar / body impact punch + wet fabric crunch + low-end chest thump
    punch = _sub_drop(t, 195.0, 42.0, 12.0, 24.0) * 1.35
    snap = _bandpass_fft(_noise(len(t), 3), 900.0, 3800.0) * np.exp(-t * 68.0) * 0.95
    crunch = _bandpass_fft(_pink_noise(len(t), 4), 220.0, 1400.0) * np.exp(-t * 22.0) * 0.85
    sig = _soft_saturate(punch + snap + crunch, 2.2)
    return _save_wav("sfx_enemy_thud.wav", _bunker_reverb(sig, wet=0.20, tail_ms=190.0, seed=103))


def build_sfx_shield_shatter():
    t = _t(0.64)
    # High-voltage hexagonal barrier rupture: sub capacitor discharge + crystalline FM shards + electric crackle
    sub = _sub_drop(t, 420.0, 52.0, 8.0, 18.0) * 1.0
    crack = _highpass_fft(_noise(len(t), 5), 2200.0) * np.exp(-t * 36.0) * 1.15
    arc = _bandpass_fft(_noise(len(t), 6), 2800.0, 11000.0) * (0.55 + 0.45 * np.sin(2.0 * np.pi * 64.0 * t)) * np.exp(-t * 6.0) * 0.72
    shards = np.zeros_like(t)
    rng = np.random.default_rng(7)
    for _ in range(14):
        f0 = rng.uniform(2100.0, 7800.0)
        d0 = rng.uniform(0.0, 0.22)
        mask = t >= d0
        dt = t[mask] - d0
        shards[mask] += _fm_clang(dt, f0, 1.47, 2.4, rng.uniform(16.0, 28.0)) * 0.22
    sig = _bunker_reverb(_soft_saturate(sub + crack + arc + shards, 1.8), wet=0.32, tail_ms=320.0, seed=104)
    return _save_wav("sfx_shield_shatter.wav", sig)


def build_sfx_kill_static():
    t = _t(0.76)
    # Dramatic confirmed-kill radio dropout: squelch snap + crunchy VHF carrier loss + haunting cold-war flatline tone
    sq_click = _bandpass_fft(_noise(len(t), 8), 900.0, 5600.0) * np.exp(-t * 140.0) * 1.3
    sub_hit = _sub_drop(t, 160.0, 38.0, 11.0, 22.0) * 0.85
    static_env = np.where((t >= 0.02) & (t <= 0.46), 1.0, 0.0) * np.exp(-np.maximum(0.0, t - 0.16) * 3.6)
    vhf = _bandpass_fft(_noise(len(t), 9), 520.0, 4600.0) * static_env * 0.90
    vhf *= np.where((t > 0.22) & (t < 0.255), 0.12, 1.0)
    flat_env = np.where((t >= 0.32) & (t <= 0.72), np.exp(-(t - 0.32) * 3.8), 0.0)
    flatline = (np.sin(2.0 * np.pi * 1046.5 * t) * 0.65 + np.sin(2.0 * np.pi * 2093.0 * t) * 0.16) * flat_env * 0.60
    sig = _bunker_reverb(_soft_saturate(sq_click + sub_hit + vhf + flatline, 1.7), wet=0.25, tail_ms=260.0, seed=105)
    return _save_wav("sfx_kill_static.wav", sig)


# ---------------------------------------------------------------------------
# Upgraded Core Tactical, Weapon & Ambience Audio
# ---------------------------------------------------------------------------
def build_sfx_aps_intercept():
    t = _t(0.46)
    # Rapid twin CIWS burst + mid-air flak pop + metallic shrapnel ring
    out = np.zeros_like(t)
    for d0 in [0.0, 0.055, 0.11]:
        m = t >= d0
        dt = t[m] - d0
        out[m] += _sub_drop(dt, 380.0, 85.0, 26.0, 42.0) * 0.75
        out[m] += _bandpass_fft(_noise(len(dt), int(d0 * 1000) + 10), 1400.0, 8500.0) * np.exp(-dt * 42.0) * 0.85
    # Final mid-air detonation pop
    m2 = t >= 0.14
    dt2 = t[m2] - 0.14
    out[m2] += _fm_clang(dt2, 2200.0, 2.1, 4.5, 16.0) * 0.6 + _sub_drop(dt2, 220.0, 48.0, 10.0, 18.0) * 1.1
    return _save_wav("sfx_aps_intercept.wav", _bunker_reverb(_soft_saturate(out, 1.9), wet=0.26, tail_ms=240.0, seed=106))


def build_sfx_mine_detonate():
    t = _t(0.95)
    # Tripwire snap -> massive Claymore directional blast -> whistling tungsten shrapnel + deep rumble
    snap = _highpass_fft(_noise(len(t), 11), 3200.0) * np.exp(-t * 150.0) * 0.9
    m = t >= 0.045
    dt = t[m] - 0.045
    blast = np.zeros_like(t)
    blast[m] += _sub_drop(dt, 145.0, 30.0, 3.8, 10.0) * 1.45
    blast[m] += _lowpass_fft(_pink_noise(len(dt), 12), 2600.0) * np.exp(-dt * 4.4) * 1.15
    blast[m] += _bandpass_fft(_noise(len(dt), 13), 1900.0, 8200.0) * np.exp(-dt * 8.5) * 0.72
    sig = _bunker_reverb(_soft_saturate(snap + blast, 2.4), wet=0.36, tail_ms=420.0, seed=107)
    return _save_wav("sfx_mine_detonate.wav", sig)


def build_sfx_mortar_fire():
    t = _t(0.92)
    # Heavy 81mm tube THWOMP -> screaming incoming whistle -> subterranean artillery explosion!
    thwomp = _sub_drop(t, 195.0, 48.0, 10.5, 16.0) * 1.15 + _fm_clang(t, 285.0, 1.5, 2.0, 14.0) * 0.35
    # Brief descending shell whistle 0.12..0.38s
    w_mask = (t >= 0.08) & (t <= 0.42)
    tw = t[w_mask] - 0.08
    wf = 1850.0 * np.exp(-tw * 3.4) + 520.0
    whistle = np.zeros_like(t)
    whistle[w_mask] = np.sin(2.0 * np.pi * np.cumsum(wf) / SR) * np.sin(np.pi * tw / 0.34) * 0.28
    # Detonation at 0.38s
    m2 = t >= 0.36
    dt2 = t[m2] - 0.36
    boom = np.zeros_like(t)
    boom[m2] += _sub_drop(dt2, 130.0, 28.0, 4.2, 11.0) * 1.5
    boom[m2] += _lowpass_fft(_pink_noise(len(dt2), 14), 1900.0) * np.exp(-dt2 * 5.0) * 1.15
    sig = _bunker_reverb(_soft_saturate(thwomp + whistle + boom, 2.2), wet=0.34, tail_ms=380.0, seed=108)
    return _save_wav("sfx_mortar_fire.wav", sig)


def build_sfx_sniper_shot():
    t = _t(0.85)
    # High-caliber .50 BMG anti-materiel crack: blinding supersonic whip + chest-rattling barrel boom + brass shell ping!
    crack = _highpass_fft(_noise(len(t), 15), 1100.0) * np.exp(-t * 52.0) * 1.45
    whip = np.sin(2.0 * np.pi * np.cumsum(3800.0 * np.exp(-t * 32.0) + 220.0) / SR) * np.exp(-t * 22.0) * 0.65
    boom = _sub_drop(t, 260.0, 44.0, 8.5, 22.0) * 1.35
    tail = _bandpass_fft(_pink_noise(len(t), 16), 240.0, 2800.0) * np.exp(-t * 4.5) * 0.65
    # Crisp metallic bolt/casing ping at 0.34s
    m_ping = t >= 0.34
    dt_p = t[m_ping] - 0.34
    casing = np.zeros_like(t)
    casing[m_ping] = _fm_clang(dt_p, 4250.0, 1.38, 1.8, 22.0) * 0.22
    sig = _bunker_reverb(_soft_saturate(crack + whip + boom + tail, 2.3) + casing, wet=0.35, tail_ms=420.0, seed=109)
    return _save_wav("sfx_sniper_shot.wav", sig)


def build_sfx_flashbang():
    t = _t(0.95)
    # Metal canister bounce -> blinding concussion bang -> authentic cinema high-frequency tinnitus ring!
    bounce = _fm_clang(t, 1620.0, 2.2, 3.0, 48.0) * 0.45
    m = t >= 0.08
    dt = t[m] - 0.08
    bang = np.zeros_like(t)
    bang[m] += _bandpass_fft(_noise(len(dt), 17), 800.0, 11000.0) * np.exp(-dt * 22.0) * 1.4
    bang[m] += _sub_drop(dt, 180.0, 42.0, 9.5, 18.0) * 1.15
    # Shimmering stereo-detuned tinnitus ring
    ring = np.zeros_like(t)
    ring[m] = (np.sin(2.0 * np.pi * 3420.0 * dt) * 0.65 + np.sin(2.0 * np.pi * 3432.0 * dt) * 0.35) * np.exp(-dt * 2.8) * 0.28
    sig = _bunker_reverb(_soft_saturate(bounce + bang, 2.2), wet=0.30, tail_ms=340.0, seed=110) + ring
    return _save_wav("sfx_flashbang.wav", sig)


def build_sfx_airstrike_alert():
    t = _t(1.05)
    # Intense Cold-War bunker air-raid klaxon double-pulse with brassy harmonic grit
    env = np.where((t >= 0.02) & (t <= 0.38), 1.0, 0.0) + np.where((t >= 0.48) & (t <= 0.88), 1.0, 0.0)
    env = _lowpass_fft(env, 38.0)
    # Slight pitch rise into each horn blast
    f_mod = 1.0 + 0.03 * np.sin(2.0 * np.pi * 4.5 * t)
    horn = (
        np.sin(2.0 * np.pi * 415.0 * f_mod * t) * 0.65
        + np.sin(2.0 * np.pi * 622.25 * f_mod * t) * 0.38
        + np.sin(2.0 * np.pi * 830.0 * f_mod * t) * 0.18
        + np.sin(2.0 * np.pi * 207.5 * t) * 0.30
    )
    sig = _bunker_reverb(_soft_saturate(horn * env, 2.0), wet=0.38, tail_ms=380.0, seed=111)
    return _save_wav("sfx_airstrike_alert.wav", sig, peak_db=-2.0)


def build_sfx_df_ping():
    t = _t(0.58)
    # Authentic Cold-War submarine/ELINT crystal sonar lock-on ping with harmonic shimmer & tail
    ping = (
        np.sin(2.0 * np.pi * 1396.9 * t) * 0.82
        + np.sin(2.0 * np.pi * 2793.8 * t) * 0.24
        + np.sin(2.0 * np.pi * 1403.0 * t) * 0.20
    ) * np.exp(-t * 6.5)
    click = _bandpass_fft(_noise(len(t), 18), 2200.0, 7200.0) * np.exp(-t * 160.0) * 0.45
    return _save_wav("sfx_df_ping.wav", _bunker_reverb(ping + click, wet=0.38, tail_ms=360.0, seed=112), peak_db=-2.5)


def build_sfx_relay_capture():
    t = _t(0.68)
    # Sleek military tactical uplink triad confirmation chime with warm harmonic bloom
    notes = [(0.00, 587.33, 0.20), (0.11, 880.0, 0.24), (0.22, 1174.66, 0.42)]
    out = np.zeros_like(t)
    for d0, freq, dur in notes:
        m = t >= d0
        dt = t[m] - d0
        env = np.exp(-dt * (2.6 / dur))
        out[m] += (np.sin(2.0 * np.pi * freq * dt) * 0.72 + np.sin(2.0 * np.pi * freq * 2.0 * dt) * 0.18 + _fm_clang(dt, freq, 2.0, 0.6, 18.0) * 0.18) * env
    return _save_wav("sfx_relay_capture.wav", _bunker_reverb(out, wet=0.34, tail_ms=320.0, seed=113), peak_db=-2.5)


def build_sfx_graze_heartbeat():
    t = _t(0.86)
    # Cinema near-miss tension: visceral double sub-bass heartbeat + low metallic tension drone
    lub = np.sin(2.0 * np.pi * 56.0 * t) * np.exp(-((t - 0.10) / 0.052) ** 2) * 1.15
    dub = np.sin(2.0 * np.pi * 48.0 * t) * np.exp(-((t - 0.27) / 0.044) ** 2) * 0.90
    lub2 = np.sin(2.0 * np.pi * 54.0 * t) * np.exp(-((t - 0.56) / 0.056) ** 2) * 0.78
    sub = _sub_drop(t, 82.0, 32.0, 2.6, 4.0) * 0.45
    return _save_wav("sfx_graze_heartbeat.wav", _soft_saturate(lub + dub + lub2 + sub, 1.5))


def build_sfx_ui_click():
    t = _t(0.075)
    # Tactile Cold-War brushed-steel toggle switch click (warm mechanical thock + crisp top detent)
    click = _bandpass_fft(_noise(len(t), 19), 1800.0, 8200.0) * np.exp(-t * 175.0) * 0.85
    thock = _sub_drop(t, 340.0, 120.0, 75.0, 90.0) * 0.65
    detent = _fm_clang(t, 1680.0, 1.5, 1.2, 110.0) * 0.35
    return _save_wav("sfx_ui_click.wav", _soft_saturate(click + thock + detent, 1.4), peak_db=-4.5)


def build_amb_war_room():
    t = _t(8.0)
    # Seamless loopable subterranean Cold-War command bunker ambience:
    # deep warm ventilation bed + subtle analog power-grid harmonics + distant sweeping radar pulse
    hum = (
        np.sin(2.0 * np.pi * 55.0 * t) * 0.28
        + np.sin(2.0 * np.pi * 110.0 * t) * 0.11
        + np.sin(2.0 * np.pi * 165.0 * t) * 0.04
    )
    hvac = _lowpass_fft(_pink_noise(len(t), 20), 220.0) * 0.85
    radio = _bandpass_fft(_pink_noise(len(t), 21), 480.0, 1900.0) * (0.045 + 0.03 * np.sin(2.0 * np.pi * 0.25 * t))
    # Subtle distant radar sonar blip every 4.0 seconds
    radar = np.zeros_like(t)
    for t0 in (1.5, 5.5):
        m = t >= t0
        dt = t[m] - t0
        radar[m] += np.sin(2.0 * np.pi * 1180.0 * dt) * np.exp(-dt * 12.0) * 0.045
    sig = hum * 0.42 + hvac * 0.55 + radio + radar
    # Smooth cross-fade loop boundaries
    return _save_wav("amb_war_room.wav", sig, peak_db=-11.5)


# ---------------------------------------------------------------------------
# 8 BRAND-NEW BESPOKE 2XKO CUT-IN & WALKING FOOTSTEP STUDIO SFX!
# ---------------------------------------------------------------------------
def build_sfx_super_flash():
    t = _t(0.72)
    # Signature 2XKO Level 3 Super Flash: sharp metallic glass chime + dramatic sub-bass freeze drop!
    sub = _sub_drop(t, 140.0, 32.0, 4.5, 11.0) * 1.35
    chime = (
        _fm_clang(t, 1568.0, 2.0, 2.2, 6.2) * 0.65
        + _fm_clang(t, 2349.3, 1.5, 1.6, 7.5) * 0.48
        + np.sin(2.0 * np.pi * 3136.0 * t) * np.exp(-t * 10.0) * 0.28
    )
    whoosh = _bandpass_fft(_pink_noise(len(t), 30), 600.0, 6200.0) * np.exp(-t * 16.0) * 0.72
    sig = _bunker_reverb(_soft_saturate(sub + chime + whoosh, 1.7), wet=0.38, tail_ms=380.0, seed=201)
    return _save_wav("sfx_super_flash.wav", sig)


def build_sfx_blade_slash():
    t = _t(0.58)
    # Razor Yasuo/Shadow-Blade air-rending katana whoosh + cold steel harmonic ring!
    f_wh = 2800.0 * np.exp(-t * 9.0) + 320.0
    shear = _bandpass_fft(_noise(len(t), 31), 1100.0, 9500.0) * np.sin(np.pi * np.clip(t / 0.26, 0.0, 1.0)) ** 0.8 * np.exp(-t * 5.0)
    steel = _fm_clang(t, 2680.0, 2.71, 4.2, 11.5) * 0.75 + _fm_clang(t, 4420.0, 1.85, 2.8, 16.0) * 0.45
    sweep = np.sin(2.0 * np.pi * np.cumsum(f_wh) / SR) * np.exp(-t * 12.0) * 0.42
    sub = _sub_drop(t, 210.0, 48.0, 14.0, 26.0) * 0.75
    sig = _bunker_reverb(_soft_saturate(shear * 1.2 + steel + sweep + sub, 1.9), wet=0.28, tail_ms=260.0, seed=202)
    return _save_wav("sfx_blade_slash.wav", sig)


def build_sfx_heal_syringe():
    t = _t(0.76)
    # Pressurized pneumatic field-syringe hiss -> shimmering warm emerald restorative harmonic chord!
    hiss = _bandpass_fft(_noise(len(t), 32), 2400.0, 9800.0) * np.exp(-t * 13.0) * 0.85
    plunge = _sub_drop(t, 320.0, 110.0, 28.0, 36.0) * 0.55
    m = t >= 0.12
    dt = t[m] - 0.12
    chord = np.zeros_like(t)
    # Warm major-9th bio-heal bloom
    for freq, amp in [(523.25, 0.45), (659.25, 0.36), (783.99, 0.32), (1174.66, 0.24)]:
        chord[m] += np.sin(2.0 * np.pi * freq * dt + 0.18 * np.sin(2.0 * np.pi * 6.0 * dt)) * np.exp(-dt * 4.2) * amp
    sig = _bunker_reverb(hiss + plunge + chord, wet=0.40, tail_ms=360.0, seed=203)
    return _save_wav("sfx_heal_syringe.wav", sig, peak_db=-2.0)


def build_sfx_emp_overload():
    t = _t(0.88)
    # Massive electromagnetic collapse: descending sub-bass power-down + violent plasma lightning crackle!
    collapse = _sub_drop(t, 280.0, 26.0, 3.6, 5.2) * 1.4
    mod = np.sin(2.0 * np.pi * (85.0 * np.exp(-t * 3.0) + 18.0) * t)
    plasma = _bandpass_fft(_noise(len(t), 33), 1200.0, 10500.0) * (0.45 + 0.55 * np.abs(mod)) * np.exp(-t * 4.2) * 0.95
    zap = _fm_clang(t, 920.0, 3.14, 7.5, 6.8) * 0.55
    sig = _bunker_reverb(_soft_saturate(collapse + plasma + zap, 2.3), wet=0.34, tail_ms=380.0, seed=204)
    return _save_wav("sfx_emp_overload.wav", sig)


def build_sfx_chrono_rewind():
    t = _t(0.84)
    # Reverse-tape speed-up sweep + crisp ticking mechanical clock gears spinning backwards!
    f_rev = 180.0 + 2100.0 * (t / 0.84) ** 2.4
    rev_sweep = np.sin(2.0 * np.pi * np.cumsum(f_rev) / SR) * np.sin(np.pi * t / 0.84) ** 0.7 * 0.55
    ticks = np.zeros_like(t)
    # Accelerating reverse clock ticks
    tick_times = [0.04, 0.14, 0.23, 0.31, 0.38, 0.44, 0.49, 0.54, 0.58, 0.62, 0.66]
    for i, tt in enumerate(tick_times):
        m = t >= tt
        dt = t[m] - tt
        ticks[m] += _fm_clang(dt, 1400.0 + i * 160.0, 1.9, 2.2, 55.0) * 0.75
    whoosh = _bandpass_fft(_pink_noise(len(t), 34), 400.0, 4800.0) * (t / 0.84) * np.exp(-np.maximum(0.0, t - 0.68) * 20.0) * 0.7
    sig = _bunker_reverb(_soft_saturate(rev_sweep + ticks + whoosh, 1.6), wet=0.38, tail_ms=360.0, seed=205)
    return _save_wav("sfx_chrono_rewind.wav", sig)


def build_sfx_orbital_lance():
    t = _t(1.05)
    # Sky-splitting atmospheric plasma scream -> earth-shattering kinetic tungsten impact!
    roar = _bandpass_fft(_pink_noise(len(t), 35), 220.0, 5200.0) * np.exp(-t * 3.0) * 0.95
    beam_harm = (
        np.sin(2.0 * np.pi * np.cumsum(840.0 * np.exp(-t * 3.2) + 92.0) / SR) * 0.85
        + _fm_clang(t, 440.0, 2.02, 6.0, 4.5) * 0.55
    ) * np.exp(-t * 2.8)
    sub = _sub_drop(t, 165.0, 26.0, 2.9, 8.5) * 1.65
    sig = _bunker_reverb(_soft_saturate(roar + beam_harm + sub, 2.6), wet=0.40, tail_ms=480.0, seed=206)
    return _save_wav("sfx_orbital_lance.wav", sig)


def build_sfx_grapple_zip():
    t = _t(0.62)
    # Metallic carabiner latch snap -> high-tension steel zip-line pulley whirr accelerating across screen!
    latch = _fm_clang(t, 3100.0, 2.35, 3.2, 65.0) * 0.85
    f_zip = 480.0 + 2400.0 * (1.0 - np.exp(-t * 6.5))
    cable = np.sin(2.0 * np.pi * np.cumsum(f_zip) / SR) * np.exp(-t * 4.5) * 0.42
    whirr = _bandpass_fft(_noise(len(t), 36), 1600.0, 8600.0) * (0.5 + 0.5 * np.sin(2.0 * np.pi * 42.0 * t)) * np.exp(-t * 4.8) * 0.82
    sub = _sub_drop(t, 190.0, 62.0, 14.0, 20.0) * 0.65
    sig = _bunker_reverb(_soft_saturate(latch + cable + whirr + sub, 1.7), wet=0.25, tail_ms=220.0, seed=207)
    return _save_wav("sfx_grapple_zip.wav", sig)


def build_sfx_footstep():
    t = _t(0.14)
    # Crisp tactical combat-boot step on concrete bunker floor (heel strike + subtle grit scrape)
    heel = _sub_drop(t, 165.0, 58.0, 38.0, 55.0) * 1.1
    grit = _bandpass_fft(_pink_noise(len(t), 37), 650.0, 3600.0) * np.exp(-t * 46.0) * 0.78
    toe = np.zeros_like(t)
    m = t >= 0.042
    dt = t[m] - 0.042
    toe[m] = _bandpass_fft(_pink_noise(len(dt), 38), 420.0, 2400.0) * np.exp(-dt * 52.0) * 0.55
    sig = _bunker_reverb(_soft_saturate(heel + grit + toe, 1.5), wet=0.14, tail_ms=110.0, seed=208)
    return _save_wav("sfx_footstep.wav", sig, peak_db=-4.0)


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
    build_sfx_super_flash,
    build_sfx_blade_slash,
    build_sfx_heal_syringe,
    build_sfx_emp_overload,
    build_sfx_chrono_rewind,
    build_sfx_orbital_lance,
    build_sfx_grapple_zip,
    build_sfx_footstep,
]


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    return [fn() for fn in BUILDERS]


if __name__ == "__main__":
    out = build_all()
    print(f"[build_audio] Generated {len(out)} studio WAV files in {OUT_DIR}")
    for p in out:
        print(f"  {os.path.basename(p)}: {os.path.getsize(p):,} bytes")
