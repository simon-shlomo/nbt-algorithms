#!/usr/bin/env python3
# Copyright (C) 2026 Simon-Shlomo Poil
#
# This program is free software: you can redistribute it and/or
# modify it under the terms of the GNU General Public License as
# published by the Free Software Foundation, either version 3 of
# the License, or (at your option) any later version. See LICENSE.
"""Generate the stored reference of the FIR filter and envelope.

    python3 tests/reference/make_envelope_reference.py

A transliteration of the vendored NBT originals
(reference/nbt_filter_fir.m, reference/nbt_GetAmplitudeEnvelope.m,
NBTpublic 3d5f8eb) with scipy standing in for MATLAB's Signal
Processing Toolbox:

  fir1(n, Wn)        scipy.signal.firwin(n + 1, Wn, window='hamming',
                     pass_zero=<low-pass?>, scale=True)
                     (fir1's default window is Hamming and it scales
                     the pass band to unit gain: at DC for a low-pass,
                     at the band centre for a band-pass, as firwin's
                     scale=True does)
  filter(b, 1, x)    scipy.signal.lfilter(b, 1, x, axis=0)
  hilbert(x)         scipy.signal.hilbert(x, axis=0)

NBT's expressions are kept literally:
  band-pass  b = fir1(floor(fir_order*fs), [hp lp]/(fs/2))
  low-pass   fir_order = 2/lp; b = fir1(floor(fir_order*fs), lp/(fs/2))

Writes tests/reference/envelope/:
  cases.txt        one line per case, 'caseK: fs hp lp duration
                   channels N ntaps' (read_kv format)
  caseK.f64        [b; x(:); y(:); a(:)] little-endian float64,
                   x, y, a samples x channels, column-major
  analytic.txt     'oddN: N', 'evenN: N'
  analytic_odd.f64, analytic_even.f64
                   [x; real(h); imag(h)], h = hilbert(x)
  roundoff.txt     a low-pass case where floor((2/lp)*fs) differs
                   from floor(2*fs/lp) in IEEE double
  roundoff.f64     its taps
  dcstep.txt, dcstep.f64
                   a 10 Hz unit sine with a DC step of 200 halfway,
                   [8 13] Hz, 0.25 s, 250 Hz; [x; a]
  lrtc.txt, lrtc.f64
                   a 10 Hz sine modulated by 1 + 0.2 z, z unit
                   1/f^beta noise below 2 Hz (beta 0.5, so alpha 0.75); x
Each .f64 and .txt has a .meta sidecar (generator, versions, date,
sha256).
"""

import datetime
import hashlib
import math
import os
import platform

import numpy as np
import scipy
from scipy import signal as sps

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                    "envelope")


# ---- NBT, transliterated


def fir1(n, wn, lowpass):
    return sps.firwin(n + 1, wn, window="hamming",
                      pass_zero=lowpass, scale=True)


def nbt_taps(fs, hp, lp, fir_order):
    if hp == 0:
        fir_order = 2 / lp
        return fir1(math.floor(fir_order * fs), lp / (fs / 2), True)
    return fir1(math.floor(fir_order * fs),
                [hp / (fs / 2), lp / (fs / 2)], False)


def nbt_envelope(x, fs, hp, lp, fir_order):
    b = nbt_taps(fs, hp, lp, fir_order)
    y = sps.lfilter(b, 1.0, x, axis=0)
    a = np.abs(sps.hilbert(y, axis=0))
    return b, y, a


# ---- writing


def fmt(v):
    return " ".join("%.17g" % float(a) for a in np.atleast_1d(v))


def versions():
    return [
        ("python", platform.python_version()),
        ("numpy", np.__version__),
        ("scipy", scipy.__version__),
        ("platform", platform.platform()),
    ]


def sidecar(path, what, extra=()):
    with open(path, "rb") as f:
        digest = hashlib.sha256(f.read()).hexdigest()
    lines = [
        "file: " + os.path.basename(path),
        "what: " + what,
        "generator: tests/reference/make_envelope_reference.py",
        "date: " + datetime.date.today().isoformat(),
        "sha256: " + digest,
    ]
    lines += ["%s: %s" % kv for kv in list(versions()) + list(extra)]
    with open(path + ".meta", "w") as f:
        f.write("\n".join(lines) + "\n")


def write_kv(name, items, what, extra=()):
    path = os.path.join(HERE, name)
    with open(path, "w") as f:
        for k, v in items:
            f.write("%s: %s\n" % (k, fmt(v)))
    sidecar(path, what, extra)


def write_f64(name, parts, what, extra=()):
    path = os.path.join(HERE, name)
    v = np.concatenate([np.asarray(p, float).ravel(order="F")
                        for p in parts])
    v.astype("<f8").tofile(path)
    sidecar(path, what, extra)


# ---- cases

# fs, hp, lp, duration, channels, seconds of signal
CASES = [
    (128, 8, 13, 0.25, 1, 8),
    (250, 8, 13, 0.25, 3, 8),
    (256, 1, 4, 0.5, 1, 16),
    (500, 30, 45, 2 / 30, 2, 4),
    (1000, 8, 13, 2 / 8, 1, 4),
    (1024, 30, 45, 0.5, 1, 4),
    (250.7, 8, 13, 0.25, 2, 8),
    (250.7, 1, 4, 2 / 1, 1, 20),
    (128, 30, 45, 0.25, 1, 8),
    (250, 0, 4, 0.25, 2, 8),
    (1000, 0, 4, 0.25, 1, 4),
    (250.7, 0, 4, 0.25, 1, 8),
]


def golden(rng):
    items = []
    for k, (fs, hp, lp, dur, nch, sec) in enumerate(CASES, 1):
        assert lp < fs / 2
        n = int(round(sec * fs))
        x = rng.standard_normal((n, nch))
        b, y, a = nbt_envelope(x, fs, hp, lp, dur)
        name = "case%d" % k
        write_f64(name + ".f64", [b, x, y, a],
                  "taps, input, filtered, envelope of " + name)
        items.append((name, [fs, hp, lp, dur, nch, n, len(b)]))
    write_kv("cases.txt", items,
             "fs hp lp duration channels N ntaps per case")


def analytic(rng):
    items = []
    for name, n in (("odd", 1001), ("even", 1000)):
        x = rng.standard_normal(n)
        h = sps.hilbert(x)
        write_f64("analytic_%s.f64" % name, [x, h.real, h.imag],
                  "x, real and imaginary analytic signal, N %d" % n)
        items.append((name + "N", n))
    write_kv("analytic.txt", items, "lengths of the analytic cases")


def roundoff():
    """The first (fs, lp) on a grid, lp < fs/2, where NBT's
    floor((2/lp)*fs) differs from floor(2*fs/lp)."""
    for fs in range(100, 2049):
        for tenth in range(5, 10 * fs // 2):
            lp = tenth / 10
            if not lp < fs / 2:
                continue
            nbt = math.floor((2 / lp) * fs)
            alt = math.floor(2 * fs / lp)
            if nbt != alt:
                b = nbt_taps(fs, 0, lp, 0.25)
                write_f64("roundoff.f64", [b],
                          "low-pass taps, fs %g, lp %g" % (fs, lp))
                write_kv("roundoff.txt",
                         [("fs", fs), ("lp", lp), ("order", nbt),
                          ("alternative", alt), ("ntaps", len(b))],
                         "a low-pass roundoff case")
                return fs, lp, nbt, alt
    raise SystemExit("no roundoff case found")


def dcstep():
    fs = 250
    n = 20 * fs
    t = np.arange(n) / fs
    x = np.sin(2 * np.pi * 10 * t)
    x[n // 2:] += 200
    b, y, a = nbt_envelope(x, fs, 8, 13, 0.25)
    nb = len(b)

    # Before the step, past the filter's start-up transient.
    pre = a[nb:n // 2 - nb]
    dev = np.max(np.abs(pre - 1))
    write_f64("dcstep.f64", [x, a], "10 Hz sine, DC step 200, [x; a]")
    write_kv("dcstep.txt",
             [("fs", fs), ("N", n), ("ntaps", nb),
              ("maxdevpre", dev),
              ("meddevpre", np.median(np.abs(pre - 1)))],
             "deviation of the envelope from 1 before the step "
             "(samples ntaps+1 .. N/2-ntaps)")
    return dev, np.median(np.abs(pre - 1))


def spectral_noise(rng, n, beta, fmax=None):
    """Power 1/f^beta, random phases, zero above fmax (cycles
    per sample), unit variance."""
    f = np.fft.rfftfreq(n)
    amp = np.zeros_like(f)
    amp[1:] = f[1:] ** (-beta / 2)
    if fmax is not None:
        amp[f > fmax] = 0
    ph = rng.uniform(0, 2 * np.pi, len(f))
    x = np.fft.irfft(amp * np.exp(1j * ph), n)
    return (x - x.mean()) / x.std()


def nbt_grid(fs, lo, hi, bins=10):
    d0 = math.log10(lo * fs)
    d1 = math.log10(hi * fs)
    raw = np.logspace(d0, d1, int(round((d1 - d0) * bins)))
    return np.unique(np.floor(raw + 0.5).astype(int))


def dfa_alpha(x, fs, fit, calc):
    """DFA as NBT (mean normalisation, n+1-sample windows,
    50 % overlap)."""
    y = np.cumsum(x / x.mean() - 1)
    sizes = nbt_grid(fs, *calc)
    F = []
    for n in sizes:
        m = n + 1
        t = np.arange(m) - (m - 1) / 2
        ks = np.arange(0, len(y) - n, int(round(n / 2)))
        W = y[ks[:, None] + np.arange(m)]
        W = W - W.mean(1, keepdims=True)
        c = (W @ t) / (t @ t)
        R = W - c[:, None] * t
        F.append(np.sqrt((R ** 2).mean(1)).mean())
    F = np.array(F)
    keep = (sizes >= fit[0] * fs) & (sizes <= fit[1] * fs)
    return np.polyfit(np.log10(sizes[keep]), np.log10(F[keep]), 1)[0]


LRTC_FS = 250
LRTC_SEC = 1200
LRTC_BETA = 0.5
LRTC_FMAX = 2.0
LRTC_FIT = (5, 90)
LRTC_CALC = (0.1, 120)


def lrtc_signal(seed):
    rng = np.random.default_rng(seed)
    n = LRTC_FS * LRTC_SEC
    z = spectral_noise(rng, n, LRTC_BETA, LRTC_FMAX / LRTC_FS)
    e = 1 + 0.2 * z
    t = np.arange(n) / LRTC_FS
    return e, e * np.sin(2 * np.pi * 10 * t)


def lrtc():
    """alpha of the modulation is (beta+1)/2 = 0.75 by
    construction; the spread over seeds of the modulation's own
    alpha and of the pipeline's alpha is recorded. The fit starts
    at 5 s: the 2 Hz band limit of the modulation steepens the
    curve at short scales (a fit over 1-20 s gives about 0.79
    for the modulation itself)."""
    own, piped = [], []
    for seed in range(20):
        e, x = lrtc_signal(1000 + seed)
        assert e.min() > 0
        own.append(dfa_alpha(e, LRTC_FS, LRTC_FIT, LRTC_CALC))
        _, _, a = nbt_envelope(x, LRTC_FS, 8, 13, 0.25)
        piped.append(dfa_alpha(a, LRTC_FS, LRTC_FIT, LRTC_CALC))
    e, x = lrtc_signal(1000)
    extra = [
        ("target alpha", "0.75 = (beta + 1)/2, beta 0.5"),
        ("modulation alpha, 20 seeds, mean sd min max",
         fmt([np.mean(own), np.std(own), min(own), max(own)])),
        ("pipeline alpha, 20 seeds, mean sd min max",
         fmt([np.mean(piped), np.std(piped), min(piped),
              max(piped)])),
        ("stored seed", "1000"),
    ]
    write_f64("lrtc.f64", [x], "10 Hz sine x (1 + 0.2 z), z 1/f^0.5 below 2 Hz, "
              "20 min at 250 Hz", extra)
    write_kv("lrtc.txt",
             [("fs", LRTC_FS), ("N", len(x)), ("alpha", 0.75),
              ("FitRange", LRTC_FIT), ("CalcRange", LRTC_CALC),
              ("pipelinealpha", piped[0]),
              ("modulationalpha", own[0])],
             "the LRTC case", extra)
    return own, piped


def main():
    os.makedirs(HERE, exist_ok=True)
    rng = np.random.default_rng(20261202)
    golden(rng)
    analytic(rng)
    print("roundoff", roundoff())
    print("dcstep max, median deviation before the step", dcstep())
    own, piped = lrtc()
    print("lrtc own", np.mean(own), np.std(own), min(own), max(own))
    print("lrtc piped", np.mean(piped), np.std(piped), min(piped),
          max(piped), "seed0", piped[0])


if __name__ == "__main__":
    main()
