"""Offline worst-case mix check of the prologue sound for Atlantis: Lost Souls.

Decodes the committed .ogg files and lays every cue on the prologue clock as the game does:
the loops start at 0 at prologue start, the one-shots at their start times. The player gain of
every cue comes from the fixture game/tests/fixtures/prologue_mix_levels.json, which is written
from PrologueSound.levels(t) and PrologueSound.base_db(cue) (see game/tests/prologue_mix_samples.gd;
a gdUnit test keeps it in sync). The buses are at 0 dB.

The loop phase is swept: the real game starts every loop at phase 0, but a late or early start
of a player would move it, so the worst case over loop start offsets is reported as well.
The sweep is a coordinate descent over 12 phases per loop with several starting points.

Usage (repo root, pinned packages of tools/audio/requirements.txt):
    python -I tools/audio/mix_prologue.py             # measure and report
    python -I tools/audio/mix_prologue.py --write     # also write MIX_PEAK_DBFS in prologue_sound.gd
Exit code 1 when the worst case is above -1.0 dBFS.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import sys

import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from process_prologue_audio import read_audio, resample_to  # noqa: E402

AUDIO = "game/lost_souls/audio"
FIXTURE = "game/tests/fixtures/prologue_mix_levels.json"
SOUND_GD = "game/lost_souls/audio/prologue_sound.gd"
LIMIT_DBFS = -1.0
SR = 44100
PHASES = 12
PASSES = 3
SEED = 42
RANDOM_STARTS = 12
# Times at which the loops are aligned so their loudest samples coincide: the horn (2.6), the
# crack, the thunder tail and the end of the thunder.
ALIGN_TIMES_S = (2.6, 7.5, 8.5, 10.0, 12.5)
FILES = {
    "waves": "prologue_waves.ogg",
    "rain": "prologue_rain.ogg",
    "surf": "prologue_surf.ogg",
    "drone": "prologue_underwater.ogg",
    "horn": "prologue_horn.ogg",
    "thunder": "prologue_thunder.ogg",
    "groan": "hull_groan_01.ogg",
}
LOOPS = ("waves", "rain", "surf", "drone")
ONE_SHOTS = ("horn", "thunder", "groan")


def to_db(x: float) -> float:
    return 20.0 * math.log10(max(x, 1e-12))


def load_fixture(root: str) -> dict:
    with open(os.path.join(root, FIXTURE), encoding="utf-8") as fh:
        return json.load(fh)


def load_file(audio: str, cue: str) -> np.ndarray:
    x, sr, _ = read_audio(os.path.join(audio, FILES[cue]))
    return resample_to(x, sr, SR)


def gain_curve(values: list[float], step_s: float, n: int) -> np.ndarray:
    """The fixture gains interpolated linearly onto the sample clock."""
    t = np.arange(n) / SR
    return np.interp(t, np.arange(len(values)) * step_s, np.asarray(values, dtype=np.float64))


def one_shot_signal(x: np.ndarray, start_s: float, n: int) -> np.ndarray:
    out = np.zeros(n)
    a = int(round(start_s * SR))
    seg = x[: max(n - a, 0)]
    out[a:a + len(seg)] = seg
    return out


def loop_signal(x: np.ndarray, offset: int, n: int) -> np.ndarray:
    """The loop played from file position `offset` samples at prologue start."""
    return x[(np.arange(n) + offset) % len(x)]


class Mix:
    """The cue signals before the cue gain, and the gain curves."""

    def __init__(self, root: str, audio: str) -> None:
        fx = load_fixture(root)
        self.starts = {k: float(v) for k, v in fx["starts"].items()}
        self.n = int(math.ceil(fx["total_s"] * SR))
        step = float(fx["step_s"])
        self.gain = {c: gain_curve(fx["cues"][c], step, self.n) for c in FILES}
        self.files = {c: load_file(audio, c) for c in FILES}
        self.fixed = np.zeros(self.n)
        for cue in ONE_SHOTS:
            raw = one_shot_signal(self.files[cue], self.starts[cue], self.n)
            self.fixed += raw * self.gain[cue]

    def cue_part(self, cue: str, offset: int) -> np.ndarray:
        return loop_signal(self.files[cue], offset, self.n) * self.gain[cue]

    def render(self, offsets: dict[str, int]) -> np.ndarray:
        out = self.fixed.copy()
        for cue in LOOPS:
            out += self.cue_part(cue, offsets[cue])
        return out

    def parts_at(self, offsets: dict[str, int], index: int) -> dict[str, float]:
        """Signed contribution of every cue at one sample."""
        out: dict[str, float] = {}
        for cue in LOOPS:
            f = self.files[cue]
            out[cue] = float(f[(index + offsets[cue]) % len(f)] * self.gain[cue][index])
        return out


def peak_of(x: np.ndarray) -> tuple[float, int]:
    i = int(np.argmax(np.abs(x)))
    return float(abs(x[i])), i


def descend(mix: Mix, start: dict[str, int]) -> tuple[dict[str, int], float]:
    """Coordinate descent over the loop offsets: each loop takes the phase with the worst peak."""
    cur = dict(start)
    best = peak_of(mix.render(cur))[0]
    for _ in range(PASSES):
        for cue in LOOPS:
            length = len(mix.files[cue])
            rest = mix.render({**cur, cue: 0}) - mix.cue_part(cue, 0)
            for k in range(PHASES):
                off = (k * length) // PHASES
                p = peak_of(rest + mix.cue_part(cue, off))[0]
                if p > best:
                    best, cur[cue] = p, off
    return cur, best


def aligned_start(mix: Mix, time_s: float) -> dict[str, int]:
    """Offsets that put each loop's loudest sample at time_s."""
    out: dict[str, int] = {}
    for cue in LOOPS:
        f = mix.files[cue]
        peak_at = int(np.argmax(np.abs(f)))
        out[cue] = (peak_at - int(round(time_s * SR))) % len(f)
    return out


def inter_sample_peak(x: np.ndarray) -> tuple[float, int]:
    """Peak of the 4x oversampled signal and its sample index on the 1x clock."""
    up = signal.resample_poly(x, 4, 1)
    i = int(np.argmax(np.abs(up)))
    return float(abs(up[i])), i // 4


def worst_case(mix: Mix) -> tuple[dict[str, int], float]:
    zero = {c: 0 for c in LOOPS}
    starts = [zero] + [aligned_start(mix, t) for t in ALIGN_TIMES_S]
    rng = np.random.default_rng(SEED)
    for _ in range(RANDOM_STARTS):
        starts.append({c: int(rng.integers(len(mix.files[c]))) for c in LOOPS})
    best_offsets, best = zero, peak_of(mix.render(zero))[0]
    for s in starts:
        offsets, p = descend(mix, s)
        if p > best:
            best_offsets, best = offsets, p
    return best_offsets, best


def report(mix: Mix, label: str, offsets: dict[str, int]) -> float:
    x = mix.render(offsets)
    peak, i = peak_of(x)
    isp, j = inter_sample_peak(x)
    print(f"{label}: sample peak {to_db(peak):.2f} dBFS at {i / SR:.3f} s, "
          f"4x oversampled {to_db(isp):.2f} dBFS at {j / SR:.3f} s")
    print("  loop start offsets (s): "
          + ", ".join(f"{c} {offsets[c] / SR:.2f}" for c in LOOPS))
    parts = mix.parts_at(offsets, i)
    for cue in ONE_SHOTS:
        raw = one_shot_signal(mix.files[cue], mix.starts[cue], mix.n)
        parts[cue] = float(raw[i] * mix.gain[cue][i])
    shown = ", ".join(f"{c} {v:+.3f}" for c, v in sorted(parts.items(), key=lambda kv: -abs(kv[1])))
    print(f"  contributions at the peak sample: {shown}")
    return max(peak, isp)


def write_constant(root: str, db: float) -> None:
    path = os.path.join(root, SOUND_GD)
    with open(path, encoding="utf-8", newline="") as fh:
        text = fh.read()
    new, count = re.subn(r"(const MIX_PEAK_DBFS: float = )[-0-9.]+", rf"\g<1>{db:.2f}", text)
    if count != 1:
        raise SystemExit("MIX_PEAK_DBFS not found in prologue_sound.gd")
    with open(path, "w", encoding="utf-8", newline="") as fh:
        fh.write(new)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="Worst-case mix check of the prologue.")
    p.add_argument("--root", default=".", help="repository root")
    p.add_argument("--audio", default=None, help="folder with the .ogg files (default: the game folder)")
    p.add_argument("--write", action="store_true", help="write MIX_PEAK_DBFS into prologue_sound.gd")
    args = p.parse_args(argv)
    mix = Mix(args.root, args.audio or os.path.join(args.root, AUDIO))
    zero = {c: 0 for c in LOOPS}
    report(mix, "game (all loops at phase 0)", zero)
    offsets, _ = worst_case(mix)
    worst = report(mix, "worst case over loop phases", offsets)
    worst_db = math.ceil(to_db(worst) * 100.0) / 100.0
    print(f"MIX_PEAK_DBFS = {worst_db:.2f} (limit {LIMIT_DBFS})")
    if args.write:
        write_constant(args.root, worst_db)
    return 0 if worst_db <= LIMIT_DBFS else 1


if __name__ == "__main__":
    sys.exit(main())
