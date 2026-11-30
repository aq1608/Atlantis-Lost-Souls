"""Offline processing of the prologue sounds for Atlantis: Lost Souls.

The four third-party source files live in audio_src/prologue/ and are never committed.
The five processed Ogg Vorbis files are written to game/lost_souls/audio/.
The script holds no secret and makes no network call.

Usage (from the repo root, with the pinned packages of tools/audio/requirements.txt):
    python -I tools/audio/process_prologue_audio.py             # build the five files
    python -I tools/audio/process_prologue_audio.py --check     # verify the written files
    python -I tools/audio/process_prologue_audio.py --selftest  # test the helpers only
"""

from __future__ import annotations

import argparse
import sys

import numpy as np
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


def run_selftest() -> int:
    fails: list[str] = []
    for part in (_selftest_loop, _selftest_fades, _selftest_levels,
                 _selftest_misc, _selftest_steady):
        part(fails)
    for line in fails:
        print("FAIL:", line)
    if fails:
        return 1
    print("selftest ok")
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
    print("recipes and --check are added in task 2.2", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
