"""Offline processing of the prologue sounds for Atlantis: Lost Souls.

The four third-party source files live in audio_src/prologue/ and are never committed.
The five processed Ogg Vorbis files are written to game/lost_souls/audio/.
The script holds no secret and makes no network call.

Loop seam rule: a loop is seamless when the jump from its last to its first sample is at most
3 times the 99th percentile of the absolute differences of adjacent samples of the same signal.
(A fixed 0.02 limit only suits tonal signals; noisy loops such as waves and rain jump more
than that between neighbouring samples.)

Usage (from the repo root, with the pinned packages of tools/audio/requirements.txt):
    python -I tools/audio/process_prologue_audio.py             # build the five files
    python -I tools/audio/process_prologue_audio.py --check     # verify the written files
    python -I tools/audio/process_prologue_audio.py --selftest  # test the helpers only
"""

from __future__ import annotations

import argparse
import os
import sys

import numpy as np
import soundfile as sf
from scipy import signal

DEFAULT_SRC = "audio_src/prologue"
DEFAULT_OUT = "game/lost_souls/audio"
EPS = 1e-12


# ---------------------------------------------------------------------------
# Pure helpers (numpy only, no file access)
# ---------------------------------------------------------------------------

def to_mono(x: np.ndarray) -> np.ndarray:
    """Mean of the channels. A 1-D array is returned as float64 unchanged."""
    a = np.asarray(x, dtype=np.float64)
    if a.ndim == 1:
        return a
    return a.mean(axis=1)


def resample_to(x: np.ndarray, sr_in: int, sr_out: int) -> np.ndarray:
    """Polyphase resample of a mono signal. Returns x unchanged if the rates match."""
    if sr_in == sr_out:
        return np.asarray(x, dtype=np.float64)
    g = int(np.gcd(sr_in, sr_out))
    return signal.resample_poly(np.asarray(x, dtype=np.float64), sr_out // g, sr_in // g)


def fade_in(x: np.ndarray, sr: int, fade_s: float) -> np.ndarray:
    """Linear fade from 0.0 over the first fade_s seconds."""
    y = np.array(x, dtype=np.float64)
    n = min(int(round(fade_s * sr)), len(y))
    if n > 0:
        y[:n] *= np.linspace(0.0, 1.0, n, endpoint=False)
    return y


def fade_out(x: np.ndarray, sr: int, fade_s: float) -> np.ndarray:
    """Linear fade to exactly 0.0 at the last sample over the last fade_s seconds."""
    y = np.array(x, dtype=np.float64)
    n = min(int(round(fade_s * sr)), len(y))
    if n > 0:
        y[len(y) - n:] *= np.linspace(1.0, 0.0, n)
    return y


def crossfade_loop(x: np.ndarray, sr: int, loop_s: float, xfade_s: float) -> np.ndarray:
    """Seamless loop of exactly loop_s seconds.

    Takes loop_s + xfade_s of the input. The last xfade_s (the tail) is faded out and the
    first xfade_s is faded in with equal-power curves and they are summed. The result is the
    first loop_s, so its end flows straight into its start.
    """
    n_loop = int(round(loop_s * sr))
    n_x = int(round(xfade_s * sr))
    if len(x) < n_loop + n_x:
        raise ValueError("source too short for loop_s + xfade_s")
    seg = np.asarray(x[: n_loop + n_x], dtype=np.float64)
    ramp = np.linspace(0.0, 1.0, n_x, endpoint=False)
    head = seg[:n_x] * np.sin(ramp * np.pi / 2.0)
    tail = seg[n_loop:] * np.cos(ramp * np.pi / 2.0)
    out = seg[:n_loop].copy()
    out[:n_x] = head + tail
    return out


def rms_db(x: np.ndarray) -> float:
    """RMS level in dBFS of a mono signal."""
    a = np.asarray(x, dtype=np.float64)
    return float(20.0 * np.log10(np.sqrt(np.mean(a * a)) + EPS))


def peak_db(x: np.ndarray) -> float:
    """Peak level in dBFS."""
    return float(20.0 * np.log10(np.max(np.abs(x)) + EPS))


def gain_to_rms(x: np.ndarray, target_db: float) -> np.ndarray:
    """Scale so the RMS equals target_db."""
    return np.asarray(x, dtype=np.float64) * 10.0 ** ((target_db - rms_db(x)) / 20.0)


def gain_to_peak(x: np.ndarray, target_db: float) -> np.ndarray:
    """Scale so the peak equals target_db."""
    return np.asarray(x, dtype=np.float64) * 10.0 ** ((target_db - peak_db(x)) / 20.0)


def limit_peak(x: np.ndarray, limit_db: float) -> tuple[np.ndarray, bool]:
    """Scale down only if the peak is above limit_db. Returns (signal, was_limited)."""
    if peak_db(x) <= limit_db:
        return np.asarray(x, dtype=np.float64), False
    return gain_to_peak(x, limit_db), True


def find_peak_time(x: np.ndarray, sr: int) -> float:
    """Time in seconds of the sample with the largest absolute value."""
    return float(np.argmax(np.abs(x))) / float(sr)


def short_term_rms_db(x: np.ndarray, sr: int, window_s: float) -> np.ndarray:
    """RMS (dBFS) of consecutive, non-overlapping windows."""
    n = max(int(round(window_s * sr)), 1)
    count = len(x) // n
    if count == 0:
        return np.array([rms_db(x)])
    return np.array([rms_db(x[i * n:(i + 1) * n]) for i in range(count)])


def steady_window(x: np.ndarray, sr: int, length_s: float, tolerance_db: float,
                  window_s: float = 0.25) -> float | None:
    """Start time (s) of the steadiest length_s window, or None.

    Steady means the short-term RMS spread (max - min) is at most tolerance_db. Of all steady
    candidate windows the one with the smallest spread wins (the earliest on a tie).
    """
    levels = short_term_rms_db(x, sr, window_s)
    k = int(round(length_s / window_s))
    best_start: float | None = None
    best_spread = float("inf")
    for i in range(0, len(levels) - k + 1):
        seg = levels[i:i + k]
        spread = float(seg.max() - seg.min())
        if spread <= tolerance_db and spread < best_spread:
            best_spread = spread
            best_start = i * window_s
    return best_start


def lowpass(x: np.ndarray, sr: int, hz: float) -> np.ndarray:
    """4th-order Butterworth low-pass, zero phase (sosfiltfilt)."""
    sos = signal.butter(4, hz, btype="low", fs=sr, output="sos")
    return signal.sosfiltfilt(sos, np.asarray(x, dtype=np.float64))


def seam_jump(x: np.ndarray) -> float:
    """Absolute difference between the last and the first sample."""
    return float(abs(x[-1] - x[0]))


SEAM_FACTOR = 3.0
SEAM_PERCENTILE = 99.0


def seam_limit(x: np.ndarray) -> float:
    """Largest acceptable seam jump for a loop, relative to the signal's own roughness.

    A fixed limit (0.02) only suits tonal signals. Noisy loops (waves, rain) jump by more
    than that between any two neighbouring samples, so the limit is SEAM_FACTOR (3) times the
    99th percentile of the absolute differences of adjacent samples of the same signal.
    """
    return SEAM_FACTOR * float(np.percentile(np.abs(np.diff(x)), SEAM_PERCENTILE))


def seam_ok(x: np.ndarray) -> bool:
    """True when the jump from the last to the first sample is within seam_limit."""
    return seam_jump(x) <= seam_limit(x)


# Thunder rework (change request 2, task 15)
THUNDER_SOFT_K = 2.0
THUNDER_CEILING_DB = -10.5
THUNDER_WINDOW_RMS_MIN_DBFS = -24.13
# The thunder tail (from TAIL_FROM_S of the file) is soft-limited a second time so the worst-case
# mix (tools/audio/mix_prologue.py) stays at or below -1 dBFS. The blend ramps over TAIL_RAMP_S.
THUNDER_TAIL_FROM_S = 2.25
THUNDER_TAIL_RAMP_S = 0.25
THUNDER_TAIL_K = 2.0
THUNDER_TAIL_PEAK_DB = -17.0
# The decoded Vorbis peak may overshoot the shaped peak by up to this.
SHAPE_TOLERANCE_DB = 1.2
# Loop peak shaping for the worst-case mix: name -> (soft_limit k, peak dBFS after the limit).
LOOP_SHAPE: dict[str, tuple[float, float]] = {
    "waves": (3.0, -9.0),
    "rain": (2.0, -9.0),
    "surf": (1.5, -9.0),
}
# (start, end) in seconds of the thunder file
THUNDER_WINDOWS: tuple[tuple[float, float], ...] = (
    (0.0, 0.95),
    (0.95, 2.25),
    (2.25, 6.0),
    (1.0, 3.5),
    (2.25, 4.0),
    (4.0, 6.0),
)


def soft_limit(x: np.ndarray, k: float) -> np.ndarray:
    """tanh soft limiter: tanh(k * x / max|x|) / tanh(k). The peak becomes 1.0."""
    a = np.asarray(x, dtype=np.float64)
    top = float(np.max(np.abs(a)))
    if top < EPS:
        return a.copy()
    return np.tanh(k * a / top) / np.tanh(k)


def shape_peak(x: np.ndarray, k: float, peak_target_db: float) -> np.ndarray:
    """Soft-limit with soft_limit(k), then scale so the peak is peak_target_db."""
    return gain_to_peak(soft_limit(x, k), peak_target_db)


def low_shelf(x: np.ndarray, sr: int, fc: float, gain_db: float) -> np.ndarray:
    """RBJ low-shelf biquad (slope 1), one pass through lfilter."""
    amp = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * np.pi * fc / sr
    cw, sw = np.cos(w0), np.sin(w0)
    alpha = sw / 2.0 * np.sqrt(2.0)
    beta = 2.0 * np.sqrt(amp) * alpha
    b = np.array([
        amp * ((amp + 1.0) - (amp - 1.0) * cw + beta),
        2.0 * amp * ((amp - 1.0) - (amp + 1.0) * cw),
        amp * ((amp + 1.0) - (amp - 1.0) * cw - beta),
    ])
    a = np.array([
        (amp + 1.0) + (amp - 1.0) * cw + beta,
        -2.0 * ((amp - 1.0) + (amp + 1.0) * cw),
        (amp + 1.0) + (amp - 1.0) * cw - beta,
    ])
    return signal.lfilter(b / a[0], a / a[0], np.asarray(x, dtype=np.float64))


def window_report(x: np.ndarray, sr: int,
                  windows: tuple[tuple[float, float], ...]) -> list[tuple[float, float]]:
    """(peak dBFS, RMS dBFS) of each (start_s, end_s) window."""
    out: list[tuple[float, float]] = []
    for start, end in windows:
        w = np.asarray(x[int(round(start * sr)):int(round(end * sr))], dtype=np.float64)
        out.append((peak_db(w), rms_db(w)))
    return out


# ---------------------------------------------------------------------------
# Self-test
# ---------------------------------------------------------------------------

def _tone(sr: int, seconds: float, hz: float, amp: float = 0.5) -> np.ndarray:
    t = np.arange(int(round(seconds * sr))) / sr
    return amp * np.sin(2.0 * np.pi * hz * t)


def _selftest_loop(fails: list[str]) -> None:
    sr = 44100
    src = _tone(sr, 6.0, 220.37)
    out = crossfade_loop(src, sr, 4.0, 1.0)
    if len(out) != 4 * sr:
        fails.append(f"crossfade_loop length {len(out)} != {4 * sr}")
    if seam_jump(out) >= 0.02:
        fails.append(f"crossfade_loop seam_jump {seam_jump(out):.4f} >= 0.02")
    sine = _tone(sr, 3.0, 100.0)
    if seam_jump(crossfade_loop(sine, sr, 2.0, 1.0)) >= 0.02:
        fails.append("crossfade_loop of a sine has a seam jump >= 0.02")
    noise = np.random.default_rng(1).normal(0.0, 0.1, 6 * sr)
    nout = crossfade_loop(noise, sr, 4.0, 1.0)
    if not seam_ok(nout):
        fails.append("crossfade_loop of noise has a seam above seam_limit")
    bad = _tone(sr, 1.0, 100.0)[: sr // 2 + 37]
    if seam_ok(bad):
        fails.append("seam_ok accepted a sine cut at a non-zero phase")


def _selftest_fades(fails: list[str]) -> None:
    sr = 8000
    ones = np.ones(sr)
    fo = fade_out(ones, sr, 0.5)
    if fo[-1] != 0.0:
        fails.append(f"fade_out last sample {fo[-1]} != 0.0")
    if np.any(np.diff(fo[-sr // 2:]) > 0.0):
        fails.append("fade_out is not monotone non-increasing")
    fi = fade_in(ones, sr, 0.5)
    if fi[0] != 0.0 or np.any(np.diff(fi[:sr // 2]) < 0.0):
        fails.append("fade_in does not start at 0.0 and rise monotonically")
    if fi[-1] != 1.0:
        fails.append("fade_in changed samples after the fade")


def _selftest_levels(fails: list[str]) -> None:
    sr = 44100
    x = _tone(sr, 1.0, 330.0, 0.3)
    for target in (-20.0, -12.5):
        got = rms_db(gain_to_rms(x, target))
        if abs(got - target) > 0.01:
            fails.append(f"gain_to_rms {target} gave {got:.4f}")
    for target in (-3.3, -1.0):
        got = peak_db(gain_to_peak(x, target))
        if abs(got - target) > 0.01:
            fails.append(f"gain_to_peak {target} gave {got:.4f}")
    limited, did = limit_peak(x, -1.0)
    if did or not np.array_equal(limited, x):
        fails.append("limit_peak changed a signal already below the limit")
    loud, did = limit_peak(x * 3.0, -1.0)
    if not did or abs(peak_db(loud) - (-1.0)) > 0.01:
        fails.append("limit_peak did not bring a loud signal to the limit")


def _selftest_misc(fails: list[str]) -> None:
    sr = 44100
    spike = np.zeros(sr * 2)
    spike[int(1.2345 * sr)] = 1.0
    if abs(find_peak_time(spike, sr) - 1.2345) > 0.001:
        fails.append("find_peak_time off by more than 1 ms")
    hi = _tone(sr, 1.0, 4000.0)
    lo = _tone(sr, 1.0, 100.0)
    drop = rms_db(hi) - rms_db(lowpass(hi, sr, 400.0))
    if drop <= 20.0:
        fails.append(f"lowpass lowered 4 kHz by only {drop:.1f} dB")
    keep = abs(rms_db(lo) - rms_db(lowpass(lo, sr, 400.0)))
    if keep > 1.0:
        fails.append(f"lowpass moved 100 Hz by {keep:.2f} dB")
    stereo = np.stack([_tone(sr, 0.1, 100.0), _tone(sr, 0.1, 100.0, 0.1)], axis=1)
    mono = to_mono(stereo)
    if mono.ndim != 1 or len(mono) != len(stereo):
        fails.append("to_mono did not return one channel")
    r = resample_to(_tone(48000, 1.0, 440.0), 48000, 44100)
    if abs(len(r) - 44100) > 1:
        fails.append(f"resample_to length {len(r)} != 44100")


def _selftest_steady(fails: list[str]) -> None:
    sr = 8000
    quiet = _tone(sr, 3.0, 200.0, 0.1)
    loud = _tone(sr, 3.0, 200.0, 0.5)
    x = np.concatenate([quiet, loud])
    start = steady_window(x, sr, 2.0, 1.0)
    if start is None or not (start <= 1.0 or start >= 3.0):
        fails.append(f"steady_window straddled the level step: {start}")
    if steady_window(x, sr, 6.0, 1.0) is not None:
        fails.append("steady_window accepted a window with a 14 dB step")
    if len(short_term_rms_db(x, sr, 0.5)) != 12:
        fails.append("short_term_rms_db window count wrong")


def _selftest_thunder_helpers(fails: list[str]) -> None:
    sr = 44100
    ramp = np.linspace(-1.0, 1.0, 1001) * 0.7
    soft = soft_limit(ramp, THUNDER_SOFT_K)
    if np.max(np.abs(soft)) > 1.0 + 1e-12:
        fails.append("soft_limit peak above 1.0")
    if np.any(np.diff(soft) < 0.0):
        fails.append("soft_limit is not monotone")
    spiky = np.random.default_rng(2).normal(0.0, 0.2, sr)
    got = peak_db(gain_to_peak(soft_limit(spiky, THUNDER_SOFT_K), THUNDER_CEILING_DB))
    if abs(got - THUNDER_CEILING_DB) > 0.01:
        fails.append(f"soft_limit then gain_to_peak gave {got:.3f}")
    lo = _tone(sr, 1.0, 50.0)[sr // 4:]
    hi = _tone(sr, 1.0, 4000.0)[sr // 4:]
    lo_gain = rms_db(low_shelf(_tone(sr, 1.0, 50.0), sr, 250.0, 6.0)[sr // 4:]) - rms_db(lo)
    hi_gain = rms_db(low_shelf(_tone(sr, 1.0, 4000.0), sr, 250.0, 6.0)[sr // 4:]) - rms_db(hi)
    if abs(lo_gain - 6.0) > 1.0:
        fails.append(f"low_shelf moved 50 Hz by {lo_gain:.2f} dB, not 6")
    if abs(hi_gain) > 0.5:
        fails.append(f"low_shelf moved 4 kHz by {hi_gain:.2f} dB")
    rep = window_report(np.concatenate([_tone(sr, 1.0, 100.0, 0.5),
                                        _tone(sr, 1.0, 100.0, 0.1)]), sr,
                        ((0.0, 1.0), (1.0, 2.0)))
    if abs(rep[0][0] - rep[1][0] - 13.98) > 0.1 or len(rep) != 2:
        fails.append("window_report windows do not match")


def run_selftest() -> int:
    fails: list[str] = []
    for part in (_selftest_loop, _selftest_fades, _selftest_levels,
                 _selftest_misc, _selftest_steady, _selftest_thunder_helpers):
        part(fails)
    for line in fails:
        print("FAIL:", line)
    if fails:
        return 1
    print("selftest ok")
    return 0


# ---------------------------------------------------------------------------
# File access, loudness reference and the five recipes
# ---------------------------------------------------------------------------

class Fatal(Exception):
    """A missing source or an unusable source section (exit code 2)."""


SR = 44100
LOOP_TOLERANCE_DB = 1.5
ONE_SHOT_TOLERANCE_DB = 1.0
# name -> (is_loop, expected seconds, tolerance seconds)
SPECS: dict[str, tuple[bool, float, float]] = {
    "prologue_waves.ogg": (True, 10.0, 0.25),
    "prologue_rain.ogg": (True, 3.0, 0.25),
    "prologue_thunder.ogg": (False, 6.0, 0.1),
    "prologue_horn.ogg": (False, 4.5, 0.1),
    "prologue_underwater.ogg": (True, 10.0, 0.25),
    "prologue_surf.ogg": (True, 10.0, 0.25),
}


def read_audio(path: str) -> tuple[np.ndarray, int, int]:
    """Read a file. Returns (mono float64, sample rate, channel count)."""
    if not os.path.isfile(path):
        raise Fatal(f"missing file: {path}")
    data, sr = sf.read(path, always_2d=True, dtype="float64")
    return to_mono(data), int(sr), int(data.shape[1])


def read_source(src: str, name: str) -> tuple[np.ndarray, int]:
    mono, sr, _ = read_audio(os.path.join(src, name))
    return mono, sr


def measure_reference(out_dir: str) -> tuple[float, float]:
    """(RMS dBFS of the Day 1 bed, peak dBFS of the Day 1 hull groan), mono downmix."""
    bed, _, _ = read_audio(os.path.join(out_dir, "ambience_deep_water.ogg"))
    groan, _, _ = read_audio(os.path.join(out_dir, "hull_groan_01.ogg"))
    ref_rms, ref_peak = rms_db(bed), peak_db(groan)
    print(f"reference: Day 1 bed RMS {ref_rms:.2f} dBFS, hull groan peak {ref_peak:.2f} dBFS")
    return ref_rms, ref_peak


def _slice(x: np.ndarray, sr: int, start_s: float, length_s: float) -> np.ndarray:
    a = int(round(start_s * sr))
    return x[a:a + int(round(length_s * sr))]


def make_waves(src: str, ref_rms: float) -> np.ndarray:
    x, sr = read_source(src, "VistulaShort.mp3")
    x = resample_to(x, sr, SR)
    mid = _slice(x, SR, 75.0, 150.0)
    start = steady_window(mid, SR, 12.0, 6.0, window_s=1.0)
    if start is None:
        raise Fatal("waves: no 12 s window within +-3 dB in the middle of the file")
    print(f"waves: window starts at {75.0 + start:.2f} s of the source")
    seg = _slice(mid, SR, start, 12.0)
    return _shaped(crossfade_loop(seg, SR, 10.0, 1.0), "waves")


def make_rain(src: str, ref_rms: float) -> np.ndarray:
    x, sr = read_source(src, "thunder_very_close_rain_01.wav")
    x = resample_to(x, sr, SR)
    tail = _slice(x, SR, 8.6, 3.7)
    levels = short_term_rms_db(tail, SR, 0.5)
    spread = float(levels.max() - levels.min())
    if spread > 6.0:
        raise Fatal(f"rain: tail 8.6-12.3 s varies by {spread:.1f} dB, limit +-3 "
                    "(thunder still present)")
    return _shaped(crossfade_loop(tail, SR, 3.0, 0.5), "rain")


def _shaped(loop: np.ndarray, name: str) -> np.ndarray:
    """The loop shaping of LOOP_SHAPE (soft limit, then a fixed peak) for the worst-case mix."""
    k, peak = LOOP_SHAPE[name]
    y = shape_peak(loop, k, peak)
    print(f"{name}: soft limit k={k} to {peak} dBFS, rms {rms_db(y):.2f} dBFS")
    return y


SURF_WINDOW_S = 12.0
SURF_SPREAD_MAX_DB = 6.0
SURF_SHELF_HZ = 250.0
SURF_SHELF_DB = 6.0


def crack_onset_time(x: np.ndarray, sr: int) -> float:
    """Time of the first sample at 90 percent of the peak.

    The source crack is limited to a flat top for about 0.6 s, so the plain argmax is
    arbitrary; the onset is the first sample that reaches the flat top.
    """
    a = np.abs(x)
    return float(np.argmax(a >= 0.9 * a.max())) / float(sr)


def loudest_window(x: np.ndarray, sr: int, length_s: float, spread_db: float) -> float | None:
    """Start (s, 1 s steps) of the loudest length_s window whose 1 s RMS spread is small."""
    levels = short_term_rms_db(x, sr, 1.0)
    k = int(round(length_s))
    best: float | None = None
    best_rms = -float("inf")
    for i in range(0, len(levels) - k + 1):
        seg = levels[i:i + k]
        if float(seg.max() - seg.min()) > spread_db:
            continue
        rms = rms_db(x[i * sr:(i + k) * sr])
        if rms > best_rms:
            best_rms = rms
            best = float(i)
    return best


def make_surf(src: str, ref_rms: float) -> np.ndarray:
    x, sr = read_source(src, "VistulaShort.mp3")
    x = resample_to(x, sr, SR)
    start = loudest_window(x, SR, SURF_WINDOW_S, SURF_SPREAD_MAX_DB)
    if start is None:
        raise Fatal("surf: no 12 s window with a 1 s RMS spread of 6 dB or less")
    print(f"surf: window starts at {start:.2f} s of the source")
    seg = low_shelf(_slice(x, SR, start, SURF_WINDOW_S), SR, SURF_SHELF_HZ, SURF_SHELF_DB)
    return _shaped(crossfade_loop(seg, SR, 10.0, 1.0), "surf")


def limit_thunder_tail(y: np.ndarray) -> np.ndarray:
    """Second soft limit of the tail, blended in over THUNDER_TAIL_RAMP_S. The crack is untouched."""
    a = int(round(THUNDER_TAIL_FROM_S * SR))
    n = int(round(THUNDER_TAIL_RAMP_S * SR))
    limited = shape_peak(y[a:], THUNDER_TAIL_K, THUNDER_TAIL_PEAK_DB)
    w = np.ones(len(limited))
    w[:n] = np.linspace(0.0, 1.0, n, endpoint=False)
    out = y.copy()
    out[a:] = (1.0 - w) * y[a:] + w * limited
    return out


def make_thunder(src: str, ref_peak: float) -> np.ndarray:
    x, sr = read_source(src, "thunder_very_close_rain_01.wav")
    x = resample_to(x, sr, SR)
    p = crack_onset_time(x, SR)
    print(f"thunder: crack onset found at {p:.3f} s of the source")
    start = int(round((p - 1.0) * SR))
    if start < 0:
        x = np.concatenate([np.zeros(-start), x])
        start = 0
    y = np.zeros(6 * SR)
    seg = x[start:start + 6 * SR]
    y[:len(seg)] = seg
    y = fade_in(y, SR, 0.005)
    y = fade_out(soft_limit(y, THUNDER_SOFT_K), SR, 1.0)
    return limit_thunder_tail(gain_to_peak(y, THUNDER_CEILING_DB))


def make_horn(src: str, ref_peak: float) -> np.ndarray:
    x, sr = read_source(src, "352374_kinoton_cruise_ship_horn_3x_hq.mp3")
    x = resample_to(x, sr, SR)
    above = np.nonzero(np.abs(x) > 10.0 ** (-40.0 / 20.0))[0]
    if len(above) == 0:
        raise Fatal("horn: no sample above -40 dBFS")
    seg = x[above[0]:above[0] + int(round(4.5 * SR))]
    seg = fade_out(fade_in(seg, SR, 0.005), SR, 0.5)
    return gain_to_peak(seg, ref_peak)


def make_underwater(src: str, ref_rms: float) -> np.ndarray:
    x, sr = read_source(src, "drone53.wav")
    x = resample_to(x, sr, SR)
    start = steady_window(x, SR, 12.0, 6.0, window_s=1.0)
    if start is None:
        raise Fatal("underwater: no steady 12 s window in drone53.wav")
    seg = lowpass(_slice(x, SR, start, 12.0), SR, 400.0)
    y = gain_to_rms(crossfade_loop(seg, SR, 10.0, 1.0), ref_rms)
    y, limited = limit_peak(y, -1.0)
    print("underwater: peak limit at -1 dBFS applied" if limited
          else "underwater: peak limit not needed")
    return y


def write_ogg(path: str, data: np.ndarray) -> None:
    """Write mono 44.1 kHz Ogg Vorbis through a temporary name, then replace the target."""
    tmp = path + ".tmp"
    sf.write(tmp, data, SR, format="OGG", subtype="VORBIS")
    os.replace(tmp, path)


def write_one_shot(path: str, data: np.ndarray, ref_peak: float) -> None:
    """Write a one-shot, then trim the gain once so the decoded peak hits ref_peak.

    Vorbis is lossy and can overshoot the peak of the input by about 1 dB.
    """
    write_ogg(path, data)
    scaled = data
    for _ in range(3):
        decoded, _, _ = read_audio(path)
        trim = ref_peak - peak_db(decoded)
        if abs(trim) <= 0.05:
            break
        scaled = scaled * 10.0 ** (trim / 20.0)
        write_ogg(path, scaled)


def report_line(out_dir: str, name: str) -> str:
    x, sr, ch = read_audio(os.path.join(out_dir, name))
    is_loop = SPECS[name][0]
    seam = f"{seam_jump(x):.4f}/{seam_limit(x):.4f}" if is_loop else "-"
    loop = ("yes" if seam_ok(x) else "NO") if is_loop else "no"
    size = os.path.getsize(os.path.join(out_dir, name))
    return (f"{name:26s} {len(x) / sr:6.2f}s ch={ch} rms={rms_db(x):7.2f} "
            f"peak={peak_db(x):7.2f} bytes={size:7d} seam={seam:15s} loop={loop}")


def run_build(src: str, out: str) -> int:
    ref_rms, ref_peak = measure_reference(out)
    made = {
        "prologue_waves.ogg": make_waves(src, ref_rms),
        "prologue_rain.ogg": make_rain(src, ref_rms),
        "prologue_thunder.ogg": make_thunder(src, ref_peak),
        "prologue_horn.ogg": make_horn(src, ref_peak),
        "prologue_underwater.ogg": make_underwater(src, ref_rms),
        "prologue_surf.ogg": make_surf(src, ref_rms),
    }
    targets = {"prologue_thunder.ogg": THUNDER_CEILING_DB}
    for name, data in made.items():
        path = os.path.join(out, name)
        if SPECS[name][0]:
            write_ogg(path, data)
        else:
            write_one_shot(path, data, targets.get(name, ref_peak))
    print("name                       duration ch  rms dB   peak dB  bytes   "
          "seam jump/limit  loop")
    for name in SPECS:
        print(report_line(out, name))
    print_thunder_windows(out)
    return 0


def print_thunder_windows(out: str) -> None:
    """Print peak and RMS of the four thunder windows of the decoded file."""
    x, sr, _ = read_audio(os.path.join(out, "prologue_thunder.ogg"))
    for (a, b), (pk, rms) in zip(THUNDER_WINDOWS, window_report(x, sr, THUNDER_WINDOWS)):
        print(f"thunder window {a:.2f}-{b:.2f} s: peak {pk:.2f} dBFS rms {rms:.2f} dBFS")


def _check_thunder(x: np.ndarray, sr: int) -> list[str]:
    errs: list[str] = []
    if abs(peak_db(x) - THUNDER_CEILING_DB) > 0.1:
        errs.append(f"thunder: peak {peak_db(x):.2f} vs ceiling {THUNDER_CEILING_DB} (+-0.1 dB)")
    tail = window_report(x, sr, ((THUNDER_TAIL_FROM_S, 6.0),))[0][0]
    if tail > THUNDER_TAIL_PEAK_DB + SHAPE_TOLERANCE_DB:
        errs.append(f"thunder: tail peak {tail:.2f} above {THUNDER_TAIL_PEAK_DB} "
                    f"+ {SHAPE_TOLERANCE_DB} dB")
    rms = window_report(x, sr, ((1.0, 3.5),))[0][1]
    if rms < THUNDER_WINDOW_RMS_MIN_DBFS:
        errs.append(f"thunder: RMS 1.0-3.5 s {rms:.2f} below {THUNDER_WINDOW_RMS_MIN_DBFS}")
    return errs


def _check_one(out: str, name: str, ref_rms: float, ref_peak: float) -> list[str]:
    is_loop, seconds, tol = SPECS[name]
    x, sr, ch = read_audio(os.path.join(out, name))
    errs: list[str] = []
    if ch != 1:
        errs.append(f"{name}: {ch} channels, expected mono")
    if abs(len(x) / sr - seconds) > tol:
        errs.append(f"{name}: duration {len(x) / sr:.3f} s outside {seconds} +- {tol}")
    if peak_db(x) >= 0.0:
        errs.append(f"{name}: clipping (peak {peak_db(x):.2f} dBFS)")
    if is_loop and abs(rms_db(x) - ref_rms) > LOOP_TOLERANCE_DB:
        errs.append(f"{name}: RMS {rms_db(x):.2f} vs reference {ref_rms:.2f} (+-1.5 dB)")
    short = name.removeprefix("prologue_").removesuffix(".ogg")
    if short in LOOP_SHAPE and peak_db(x) > LOOP_SHAPE[short][1] + SHAPE_TOLERANCE_DB:
        errs.append(f"{name}: peak {peak_db(x):.2f} above shaped {LOOP_SHAPE[short][1]} "
                    f"+ {SHAPE_TOLERANCE_DB} dB")
    if name == "prologue_thunder.ogg":
        errs += _check_thunder(x, sr)
    elif not is_loop and abs(peak_db(x) - ref_peak) > ONE_SHOT_TOLERANCE_DB:
        errs.append(f"{name}: peak {peak_db(x):.2f} vs reference {ref_peak:.2f} (+-1 dB)")
    if is_loop and not seam_ok(x):
        errs.append(f"{name}: seam jump {seam_jump(x):.4f} above limit {seam_limit(x):.4f}")
    return errs


def run_check(out: str) -> int:
    ref_rms, ref_peak = measure_reference(out)
    errs: list[str] = []
    for name in SPECS:
        errs += _check_one(out, name, ref_rms, ref_peak)
    for line in errs:
        print("FAIL:", line)
    if errs:
        return 1
    print("check ok")
    return 0


# ---------------------------------------------------------------------------
# Command line
# ---------------------------------------------------------------------------

def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="Process the prologue sounds.")
    p.add_argument("--src", default=DEFAULT_SRC, help="folder with the four source files")
    p.add_argument("--out", default=DEFAULT_OUT, help="folder for the five .ogg outputs")
    p.add_argument("--check", action="store_true", help="verify the written files")
    p.add_argument("--selftest", action="store_true", help="test the helpers on synthetic data")
    args = p.parse_args(argv)
    if args.selftest:
        return run_selftest()
    try:
        if args.check:
            return run_check(args.out)
        return run_build(args.src, args.out)
    except Fatal as err:
        print(f"error: {err}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
