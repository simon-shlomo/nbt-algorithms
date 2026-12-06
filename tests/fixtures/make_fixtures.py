#!/usr/bin/env python3
# Copyright (C) 2026 Simon-Shlomo Poil
#
# This program is free software: you can redistribute it and/or
# modify it under the terms of the GNU General Public License as
# published by the Free Software Foundation, either version 3 of
# the License, or (at your option) any later version. See LICENSE.
"""Generate the committed DFA fixtures of nbt-algorithms.

    python3 tests/fixtures/make_fixtures.py

Needs numpy, scipy and crosci (Academic Public License; only its
output numbers are committed here, none of its code). The MATLAB and
Octave tests read the files this writes and need no Python.

Signals (little-endian float64, one column, *.f64):
  signal_a.f64     6 min at 100 Hz, white noise + 5 (mean > 0)
  signal_b.f64     6 min at 100 Hz, 0.5 x white noise - 3 (mean < 0)
  signal_c.f64     6 min at 100 Hz, 0.5 x white noise + 3 (mean > 0)
  white.f64        20 min at 100 Hz, white noise, zero mean
  bandpassed.f64   6 min at 100 Hz, white noise band-passed
                   8-13 Hz (Butterworth, order 4, filtfilt), then its
                   mean subtracted, so |mean| < 1e-6 std
  powerlaw_b05.f64, powerlaw_b10.f64
                   20 min at 100 Hz, spectral synthesis of power
                   1/f^beta (beta 0.5, 1.0), random phases; alpha
                   (beta+1)/2, tolerance in the .meta
  envelope.f64     the amplitude envelope of bandpassed.f64
                   (abs of scipy.signal.hilbert), positive mean

Expected results (text, 'name: v1 v2 ...', %.17g):
  expected_crosci_a.txt  'subtract' profile, crosci windows (n
                         samples, starts 1:floor(n/2):N-n), F from
                         crosci and from the reference below
  expected_nbtwin_a.txt  'subtract' profile, NBT windows (n+1
                         samples, starts 1:round(n/2):N-n), F from
                         the reference below

The reference is an independent pure-Python DFA
reference (included below): profile, a
least-squares line per window, the RMS of the residual, the mean
over the windows, alpha the least-squares slope of log10 F
against log10 n.
"""

import datetime
import hashlib
import math
import os
import platform
import sys

import numpy as np
import scipy
from scipy import signal as sps

HERE = os.path.dirname(os.path.abspath(__file__))
FS = 100
CALC = (0.1, 30.0)
FIT = (1.0, 10.0)


# ---- the reference (an independent pure-Python DFA)


def profile(x):
    mean = sum(x) / len(x)
    out, s = [], 0.0
    for v in x:
        s += v - mean
        out.append(s)
    return out


def window_rms(y):
    """RMS of y around its least-squares straight line."""
    n = len(y)
    t_mean = (n - 1) / 2
    y_mean = sum(y) / n
    stt = sum((t - t_mean) ** 2 for t in range(n))
    sty = sum((t - t_mean) * (v - y_mean) for t, v in enumerate(y))
    b = sty / stt
    res = sum(
        (v - (y_mean + b * (t - t_mean))) ** 2 for t, v in enumerate(y)
    )
    return math.sqrt(res / n)


def ref_alpha(sizes, F, lo, hi):
    pts = [
        (math.log10(n), math.log10(f))
        for n, f in zip(sizes, F)
        if lo <= n <= hi
    ]
    mx = sum(p[0] for p in pts) / len(pts)
    my = sum(p[1] for p in pts) / len(pts)
    num = sum((a - mx) * (b - my) for a, b in pts)
    return num / sum((a - mx) ** 2 for a, _ in pts)


# ---- window rules


def nbt_grid(fs, lo, hi, bins=10):
    """NBT's window sizes (nbt_doDFA.m), MATLAB's round."""
    d1 = math.floor(math.log10(lo * fs))
    d2 = math.ceil(math.log10(hi * fs))
    raw = np.logspace(d1, d2, (d2 - d1) * bins)
    x = np.floor(raw + 0.5).astype(int)
    return x[(lo * fs <= x) & (x <= hi * fs)]


def nbt_windows(N, n):
    """0-based (start, length): y(k:k+n), k = 1:round(n/2):N-n."""
    return [(k, n + 1) for k in range(0, N - n, (n + 1) // 2)]


def crosci_windows(N, n):
    """0-based (start, length): y(k:k+n-1), k = 1:floor(n/2):N-n."""
    return [(k, n) for k in range(0, N - n, n // 2)]


def ref_F(x, sizes, rule):
    y = profile(list(x))
    F = []
    for n in sizes:
        w = rule(len(y), int(n))
        rms = [window_rms(y[k:k + m]) for k, m in w]
        F.append(sum(rms) / len(rms))
    return F


def crosci_F(x, sizes):
    from crosci.run_DFA import run_DFA

    xs = np.asarray(x, float) - np.mean(x)
    _, F = run_DFA(xs, FS, True, np.asarray(sizes, dtype=np.int64))
    return [float(v) for v in F]


# ---- writing


def fmt(v):
    return " ".join("%.17g" % float(a) for a in np.atleast_1d(v))


def write_kv(name, items):
    path = os.path.join(HERE, name)
    with open(path, "w") as f:
        for k, v in items:
            f.write("%s: %s\n" % (k, fmt(v)))
    return path


def write_f64(name, x):
    path = os.path.join(HERE, name)
    np.asarray(x, "<f8").tofile(path)
    return path


def versions():
    import importlib.metadata as md

    return [
        ("python", platform.python_version()),
        ("numpy", np.__version__),
        ("scipy", scipy.__version__),
        ("crosci", md.version("crosci")),
        ("crosci source", "https://pypi.org/project/crosci/"),
        ("crosci licence", "Academic Public License (numbers only)"),
        ("platform", platform.platform()),
    ]


def sidecar(path, what):
    with open(path, "rb") as f:
        digest = hashlib.sha256(f.read()).hexdigest()
    lines = [
        "file: " + os.path.basename(path),
        "what: " + what,
        "generator: tests/fixtures/make_fixtures.py",
        "date: " + datetime.date.today().isoformat(),
        "sha256: " + digest,
    ]
    lines += ["%s: %s" % kv for kv in versions()]
    with open(path + ".meta", "w") as f:
        f.write("\n".join(lines) + "\n")


def fit_window(sizes):
    """FitRange in seconds that selects exactly FIT's sizes."""
    keep = [n for n in sizes if FIT[0] * FS <= n <= FIT[1] * FS]
    return (keep[0] - 0.5) / FS, (keep[-1] + 0.5) / FS


# ---- simulated 1/f^beta signals with a known alpha


def spectral_noise(rng, n, beta):
    """Spectral synthesis: power 1/f^beta (amplitude
    f^(-beta/2)), random phases, DC zero, unit variance."""
    f = np.fft.rfftfreq(n)
    amp = np.zeros_like(f)
    amp[1:] = f[1:] ** (-beta / 2)
    ph = rng.uniform(0, 2 * np.pi, len(f))
    x = np.fft.irfft(amp * np.exp(1j * ph), n)
    return (x - x.mean()) / x.std()


def fast_alpha(x, sizes, lo, hi):
    """The reference's algorithm (NBT windows), vectorised
    with numpy, for the spread over realisations."""
    y = np.cumsum(x - x.mean())
    F = []
    for n in sizes:
        m = n + 1
        t = np.arange(m) - (m - 1) / 2
        st = (n + 1) // 2
        ks = np.arange(0, len(y) - n, st)
        W = y[ks[:, None] + np.arange(m)]
        W = W - W.mean(1, keepdims=True)
        b = (W @ t) / (t @ t)
        R = W - b[:, None] * t
        F.append(np.sqrt((R ** 2).mean(1)).mean())
    return ref_alpha(list(sizes), F, lo, hi)


PL_FIT = (1.0, 100.0)
PL_CALC = (0.1, 100.0)
PL_SEEDS = range(20)


def power_law_fixtures(n20):
    sizes = nbt_grid(FS, *PL_CALC)
    lo, hi = PL_FIT[0] * FS, PL_FIT[1] * FS
    for beta, seed0 in ((0.5, 40000), (1.0, 50000)):
        want = (beta + 1) / 2
        al = [
            fast_alpha(
                spectral_noise(
                    np.random.default_rng(seed0 + s), n20, beta
                ),
                sizes, lo, hi,
            )
            for s in PL_SEEDS
        ]
        dev = np.abs(np.array(al) - want)
        sd = float(np.std(al, ddof=1))
        bias = float(np.mean(al) - want)

        # within the largest deviation seen and 3 sd of the
        # bias, rounded up to 0.01
        tol = math.ceil(100 * max(dev.max(), abs(bias)
                                  + 3 * sd)) / 100
        x = spectral_noise(np.random.default_rng(seed0), n20,
                           beta)
        name = "powerlaw_b%02d.f64" % round(10 * beta)
        path = write_f64(name, x)
        a_ref = fast_alpha(x, sizes, lo, hi)
        assert abs(a_ref - want) <= tol
        what = (
            "spectral synthesis, power 1/f^%g, random phases "
            "(numpy default_rng(%d), uniform), zero mean, unit "
            "variance, 20 min at 100 Hz; expected alpha = "
            "(beta+1)/2 = %g; tolerance %g; fit %g-%g s, calc "
            "%g-%g s, NBT windows, 'subtract'; reference over "
            "seeds %d-%d: mean %.4f, sd %.4f, max |dev| %.4f; "
            "this realisation (seed %d): %.4f"
            % (beta, seed0, want, tol, PL_FIT[0], PL_FIT[1],
               PL_CALC[0], PL_CALC[1], seed0, seed0 + 19,
               np.mean(al), sd, dev.max(), seed0, a_ref)
        )
        sidecar(path, what)
        with open(path + ".meta", "a") as f:
            f.write("beta: %g\nalpha: %g\ntolerance: %g\n"
                    % (beta, want, tol))
        print(name, "alpha", want, "tol", tol, "ref", a_ref)


def main():
    n6, n20 = 6 * 60 * FS, 20 * 60 * FS

    # --powerlaw-only: only the simulated 1/f fixtures
    if "--powerlaw-only" in sys.argv:
        power_law_fixtures(n20)
        return 0
    a = np.random.default_rng(20261128).standard_normal(n6) + 5
    b = 0.5 * np.random.default_rng(20261129).standard_normal(n6)
    b = b - 3
    c = 0.5 * np.random.default_rng(20261132).standard_normal(n6)
    c = c + 3
    w = np.random.default_rng(20261130).standard_normal(n20)
    w = w - w.mean()
    bw = sps.butter(4, [8, 13], btype="bandpass", fs=FS)
    raw = np.random.default_rng(20261131).standard_normal(n6)
    bp = sps.filtfilt(bw[0], bw[1], raw)
    bp = bp - bp.mean()
    assert abs(bp.mean()) < 1e-6 * bp.std()
    env = np.abs(sps.hilbert(bp))

    sigs = {
        "signal_a.f64": (a, "white noise + 5, 6 min at 100 Hz"),
        "signal_b.f64": (b, "0.5 white noise - 3, 6 min, 100 Hz"),
        "signal_c.f64": (c, "0.5 white noise + 3, 6 min, 100 Hz"),
        "envelope.f64": (env, "|hilbert| of bandpassed, mean > 0"),
        "white.f64": (w, "white noise, zero mean, 20 min, 100 Hz"),
        "bandpassed.f64": (bp, "white noise, 8-13 Hz, zero mean"),
    }
    for name, (x, what) in sigs.items():
        sidecar(write_f64(name, x), what)

    # read back what was written, so the numbers match the files
    a = np.fromfile(os.path.join(HERE, "signal_a.f64"), "<f8")
    sizes = nbt_grid(FS, *CALC)
    lo, hi = fit_window(sizes)

    Fc = crosci_F(a, sizes)
    Fr = ref_F(a, sizes, crosci_windows)
    ac = ref_alpha(sizes, Fc, lo * FS, hi * FS)
    ar = ref_alpha(sizes, Fr, lo * FS, hi * FS)
    worst = max(abs(p - q) / q for p, q in zip(Fc, Fr))
    assert worst < 1e-8, worst
    p = write_kv(
        "expected_crosci_a.txt",
        [
            ("fs", FS),
            ("windows", sizes),
            ("fitrange", [lo, hi]),
            ("F_crosci", Fc),
            ("F_reference", Fr),
            ("alpha_crosci", ac),
            ("alpha_reference", ar),
            ("max_rel_crosci_reference", worst),
        ],
    )
    sidecar(p, "signal_a: subtract, crosci windows")

    Fn = ref_F(a, sizes, nbt_windows)
    an = ref_alpha(sizes, Fn, lo * FS, hi * FS)
    p = write_kv(
        "expected_nbtwin_a.txt",
        [
            ("fs", FS),
            ("windows", sizes),
            ("fitrange", [lo, hi]),
            ("F_reference", Fn),
            ("alpha_reference", an),
        ],
    )
    sidecar(p, "signal_a: subtract, NBT windows (n+1)")

    # the white-noise case, as a sanity check of the bound
    wg = nbt_grid(FS, 0.1, 100.0)
    Fw = ref_F(w, wg, nbt_windows)
    aw = ref_alpha(wg, Fw, 100, 10000)
    print("white noise alpha (reference):", aw)
    assert 0.42 < aw < 0.58
    print("crosci vs reference, max rel F:", worst)
    power_law_fixtures(n20)
    return 0


if __name__ == "__main__":
    sys.exit(main())
