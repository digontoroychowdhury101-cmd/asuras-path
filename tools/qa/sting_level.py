"""How far a warning sting stands clear of everything else in a film's sound (rows B379, C028, D090: at least 8 dB, half a second before the blow).
    python tools/qa/sting_level.py FILM.mp4 [...] [--sting FILE.ogg]
Finds the sting by its own waveform, fits its level, and gives it two ways: over all else in that moment, the whole range together; and in the octave
where it stands out most, over the quarter second before it. The ear picks a sound out by its best band, so the second is the row's number. Needs ffmpeg and numpy."""
import argparse, subprocess
from pathlib import Path
import numpy as np

RATE = 16000
STING = Path(__file__).resolve().parents[2] / "outputs/research/sfx-auditions-2026-12/auditions/perilous20/TelegraphPerilous_g.ogg"


def sound(path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-vn", "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def octaves(x: np.ndarray) -> np.ndarray:
    power, f = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2 / len(x) ** 2, np.fft.rfftfreq(len(x), 1 / RATE)
    return np.array([power[(f >= lo) & (f < 2 * lo)].sum() + 1e-14 for lo in (250, 500, 1000, 2000, 4000)])


def found(film: np.ndarray, sting: np.ndarray, least: float):
    """Yields (second, likeness 0 to 1, dB over what is left, dB in its best octave over the moment before) for every place the sting is heard."""
    n = 1 << int(np.ceil(np.log2(len(film) + len(sting))))
    match = np.fft.irfft(np.fft.rfft(film, n) * np.conj(np.fft.rfft(sting, n)), n)[: len(film) - len(sting)]
    total = np.concatenate([[0], np.cumsum(film ** 2)])
    here = total[len(sting):len(sting) + len(match)] - total[: len(match)]
    alike = match / np.sqrt(np.maximum(here, 1e-9) * (sting ** 2).sum())
    while alike.max(initial=0) >= least:
        at = int(alike.argmax())
        part, gain = film[at:at + len(sting)], match[at] / (sting ** 2).sum()
        left = part - gain * sting
        before = film[max(0, at - RATE // 4):at]
        band = 10 * np.log10(octaves(gain * sting) / octaves(before)).max() if len(before) > RATE // 8 else np.nan
        yield at / RATE, alike[at], 10 * np.log10(gain ** 2 * (sting ** 2).sum() / max((left ** 2).sum(), 1e-12)), band
        alike[max(0, at - RATE // 5): at + RATE // 5] = 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("films", nargs="+")
    ap.add_argument("--sting", default=STING)
    ap.add_argument("--least", type=float, default=0.35, help="likeness that counts as heard")
    o = ap.parse_args()
    sting = sound(o.sting)
    sting = sting[: np.flatnonzero(np.cumsum(sting ** 2) >= 0.98 * (sting ** 2).sum())[0] + 1]  # to where its sound has gone
    assert next(found(np.concatenate([np.zeros(RATE), sting + 0.1 * sting.std() * np.random.default_rng(1).standard_normal(len(sting)), np.zeros(RATE)]), sting, 0.9))[2] > 19  # itself, in noise 20 dB down
    for film in o.films:
        rows = sorted(found(sound(film), sting, o.least))
        clear = [r[3] for r in rows if r[3] == r[3]]
        print(f"{film}: {len(rows)} stings" + (f", {np.median(clear):.1f} dB clear in the middle, worst {min(clear):.1f}, {sum(c >= 8 for c in clear)} at 8 or more" if clear else ""))
        for at, alike, db, band in rows:
            print(f"  {at:6.2f} s  likeness {alike:.2f}  {db:+.1f} dB over all  {band:+.1f} dB in its best octave")
