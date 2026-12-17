# nbt-algorithms

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24889906.svg)](https://doi.org/10.5281/zenodo.24889906)
[![tests](https://github.com/simon-shlomo/nbt-algorithms/actions/workflows/tests.yml/badge.svg)](https://github.com/simon-shlomo/nbt-algorithms/actions/workflows/tests.yml)

The classic NBT algorithms in plain MATLAB, with no toolboxes.
DFA tested against the original code, run in GNU Octave; filter
and envelope against a SciPy transliteration of it.
GPL-3.0-or-later (see `LICENSE`).

Derived from the Neurophysiological Biomarker Toolbox (NBT),
[NBTpublic](https://github.com/NBT-Analytics/NBTpublic), commit
3d5f8eb. The original DFA code is by Klaus Linkenkaer-Hansen
(2001) and Simon-Shlomo Poil (2008, 2009); the FIR filter by
Klaus Linkenkaer-Hansen (2007).

Tested on MATLAB R2021a and R2026a (base MATLAB, no toolboxes; in
CI) and on GNU Octave 8.4 (in CI) and 11.3 (locally). Releases in
between are expected to work but are not tested; older ones are not
supported.

What this is not: the full NBT. There is no GUI, statistics or
database; only DFA, the FIR band-pass filter and the amplitude
envelope.

For Python: [crosci](https://github.com/Critical-Brain-Dynamics/crosci)
implements DFA as in Hardstone et al. (2012), and its numbers
are one of the references these tests compare against.

## Install

Add the root folder to the MATLAB or Octave path and run
`nbt_setup`, which adds the root, `common/` and the algorithm
folders (nothing else; calling it again changes nothing):

```matlab
addpath('/path/to/nbt-algorithms');
nbt_setup();
```

It needs at least MATLAB R2021a or GNU Octave 8.4, the oldest
releases tested.

## Layout

```
nbt_setup.m        puts the library on the path
common/+nbtcore/   shared helpers: check_signal, segments,
                   result, loglog_fit, version (called nbtcore.*)
dfa/nbt_dfa.m      detrended fluctuation analysis
envelope/          nbt_fir_bandpass, nbt_amplitude_envelope
examples/          dfa_example.m, a runnable example
tests/             run_tests.m, common/, dfa/, envelope/, examples/,
                   fixtures/, golden/, reference/
```

**Do not put the old NBT on the path at the same time.** Its class
`nbt_DFA` and this library's `nbt_dfa` differ only in case, and
macOS file systems ignore case, so one shadows the other.

## Example

```matlab
fs = 250;
randn('state', 42);
x = randn(600 * fs, 1);
[A, ~, b] = nbt_amplitude_envelope(x, fs, [8 13], 0.25);
% Drop the filter's start-up transient (envelope/README.md).
A = A(numel(b):end);
res = nbt_dfa(A, fs, 'FitRange', [1 20], 'CalcRange', [0.1 110]);
res.alpha
```

`fs` and the band `[8 13]` are in Hz; the filter order 0.25 and
`FitRange` and `CalcRange` are in seconds. DFA is
usually run on the amplitude envelope of a band-limited signal, not
on the raw signal. The first `numel(b) - 1` samples of the envelope
are the filter's start-up transient, so the example drops them.

`x` is white noise, so the alpha of its 8–13 Hz envelope is about
0.5. [`examples/dfa_example.m`](examples/dfa_example.m) runs this
and DFA on white noise (alpha 0.5) and a random walk (1.5), and
prints each exponent with the expected value; the test suite runs
it. Run from the library root:

```matlab
addpath(pwd); run('examples/dfa_example.m')
```

## Functions

| Function | What | Status |
|---|---|---|
| `nbt_dfa` | Detrended fluctuation analysis | 0.1.1 |
| `nbt_fir_bandpass` | NBT's causal Hamming FIR filter (`envelope/README.md`) | 0.1.1 |
| `nbt_amplitude_envelope` | Band-limited amplitude envelope | 0.1.1 |

## nbt_dfa

```matlab
res = nbt_dfa(X, fs, 'FitRange', [1 20], 'CalcRange', [0.1 110]);
res.alpha   % 1 x channels
res.F       % windows x channels; res.windows in samples
res.nWindows % windows averaged per size, windows x channels
res.fit     % windows.samples, windows.seconds, intercept, range
```

`res.fit.windows.samples` and `res.fit.windows.seconds` are the
window sizes used in the fit; `res.fit.intercept` is the intercept
of log10 F on log10 n (one per channel); `res.fit.range` is the
fitted sizes' ends in seconds.

`X` is samples x channels; each channel is analysed on its own.
The defaults use the window and fluctuation conventions from NBT's
`nbt_doDFA`.

| Option | Default | Alternative |
|---|---|---|
| `Normalisation` | `'mean'`: the signal divided by its mean (NBT) | `'subtract'`: profile `cumsum(x - mean(x))`, as crosci; needed where the mean is not clearly positive |
| `Windows` | `'nbt'`: `y(k:k+n)`, n+1 samples per window (NBT) | `'crosci'`: n samples |
| `FitRange`, `CalcRange` | seconds; NBT used `[1 20]`, `[0.1 110]` | `WindowSizes` replaces `CalcRange` |
| `BinsPerDecade`, `Overlap` | 10, 0.5 | |
| `Segments` | none | n x 2 sample ranges; no window crosses a gap |
| `WindowSizes` | NBT's log grid | forced sizes in samples |

Linear detrending needs at least three samples per window. The
nominal window size is at least 2 with `'nbt'` and 3 with
`'crosci'`, for both calculated and explicit sizes.

Both range ends are inclusive and, as in NBT, compared in samples
(`n >= a*fs`), so a decimal end such as 0.07 s at 100 Hz
(7.0000000000000009 samples) excludes the 7-sample window.

Differences from NBT's `nbt_doDFA` (the defaults otherwise give
its numbers):

- Windows with an exactly linear integrated profile contribute
  zero RMS (NBT keeps the roundoff RMS).
- Non-finite samples outside `Segments` are ignored; NaN or Inf in
  the analysed samples is an error (`nbt:dfa:nonFinite`), where NBT
  returned NaN.
- `'mean'` normalisation is refused (`nbt:dfa:notPositive`) when
  the mean is negative, zero or near zero (not above 0.1 x std);
  NBT divided by it regardless.
- The window step is at least one sample: at high `Overlap`,
  where NBT's `round(n*(1-Overlap))` is 0, the step is clamped to 1.
  Under `'crosci'` the step `floor(n*(1-Overlap))` is exact for
  whole-percent overlaps (computed in integers, so 0.8 with n = 10
  gives 2); other overlaps floor in floating point, as crosci does.
- Window sizes below 2 (`'nbt'`) or 3 (`'crosci'`) are refused
  (`nbt:dfa:badWindows`).
- Row vectors are one channel, and single or integer input is
  accepted and analysed as double.
- A constant channel (all retained samples exactly equal) among
  others gives the warning `nbt:dfa:constant`, NaN alpha, F,
  nWindows and intercept, and leaves the other channels unchanged;
  a single constant channel is an error. NBT (the vendored copy, in
  Octave) returns NaN alpha with F 0 for a constant channel and
  continues; the differences are the warning, the NaN F, nWindows
  and intercept, and the single-channel error.
- Kept as in NBT: the log grid can repeat a size at small
  `CalcRange` (2 or 3 samples), and a repeated size counts twice
  in the fit.
- Kept as in NBT: with `CalcRange`, the default grid is spaced
  between whole decades of the window length in samples, so the
  sizes in seconds depend on the sampling rate. With `CalcRange`
  `[0.08 130]`, the sizes in 30–96 s are 37.7–76.6 s (4 sizes)
  at 250 Hz and 30.2–77.8 s (5 sizes) at 500 Hz. For a grid
  independent of the rate, pass `WindowSizes` explicitly.

A scale with zero fluctuation inside the fit range raises an
error. Each channel is first scaled by an exact power of two,
so amplitudes from about 1e-300 to 1e300 give the same alpha: bit for bit under `'mean'`,
to within about 1 ulp under `'subtract'`. Where the profile, the
squared residuals or F cannot be represented in double precision
(for example a single sample of 1e300 among normal data),
`nbt:dfa:range` is raised. A channel or segment counts as constant
only when its retained samples are exactly equal. Errors about one
channel name it, and the segment when there are several.
The warning `nbt:dfa:zeroRun` is raised when an analysed segment
holds a run of exact zeros at least as long as the smallest fitted
window.

`res.settings.FitRange` keeps the requested range.
The warning `nbt:dfa:fewWindows` is raised when a scale in the
fit averages fewer than 10 windows: Hardstone et al. (2012) note
that F is noisier for windows above 10% of the signal "due to a
low number of windows available for averaging (i.e., less than 10
windows)". It does not change the result.
`res.settings` records every option as used; the error
identifiers are listed under Reference below.
Do not have the old NBT on the path (see Layout).

### Preparing data

- Never zero-fill data marked as bad; zero runs bias alpha. Use
  `'Segments'`, or cut the bad stretches and join the rest.
- Clipping biases alpha downwards.
- Alpha above 1 on a broadband signal indicates non-stationarity
  (steps, drifts), not long-range correlations.
- Outliers bias alpha.

### Reading the code alongside NBT

The default calculation on a continuous signal follows the same
steps (equal to NBT up to roundoff, apart from exactly linear
windows) in [`nbt_dfa.m`](dfa/nbt_dfa.m) and the
[original `nbt_doDFA.m`](tests/reference/nbt_doDFA.m).

| Step | Original NBT | This implementation |
|---|---|---|
| Define logarithmic window sizes | `DFA_x` | `DFA_x` (`res.windows`) |
| Divide by the mean, center, and integrate | `y` | `y` and `profiles` |
| Detrend each window and average its RMS residual | `D` and `DFA_y` | `windowRms` and `DFA_y` (`res.F`) |
| Fit the slope of log fluctuation versus log window size | `DFAobject.MarkerValues` | `res.alpha` |

In NBT mode, a nominal size `n` gives `n+1` samples because
`y(k:k+n)` includes both endpoints. The fit still uses `n` as
its scale. The test suite checks the window sizes, full fluctuation
curves, and exponents against the original.
[Reference test](tests/dfa/test_dfa.m)

With `Segments`, the retained samples share the mean and each
segment gets its own cumulative sum. To reproduce NBT's handling
of removed intervals, pass the concatenated retained samples
with the default `Segments` setting.

## Reference

### Error identifiers of nbt_dfa

Errors carry the identifiers `nbt:dfa:tooShort`, `nbt:dfa:nonFinite`,
`nbt:dfa:missingRange`, `nbt:dfa:calcRange` (the window grid
does not cover `FitRange`, as NBT refuses), `nbt:dfa:badWindows` (invalid window
sizes), `nbt:dfa:fitRange` (fewer than two distinct sizes in
`FitRange`), `nbt:common:badFluctuation` (a nonpositive or
nonfinite fluctuation in the fit), `nbt:dfa:constant` (a
zero-variance channel or segment; a warning for a constant
channel among others), `nbt:dfa:range`, `nbt:dfa:notPositive`
(`'mean'` requires mean > 0.1 x std in every channel and
segment; use the amplitude envelope or `'subtract'`),
`nbt:common:not2D` and `nbt:common:badOption`.

## Tests

```
cd tests
octave-cli --no-gui --eval "run_tests"
```

The full run takes about 7 minutes. See `tests/README.md`.

## How to cite

Cite both the software and the method's paper:

> Poil SS (2026) nbt-algorithms, version 0.1.1 [software].
> GPL-3.0-or-later. doi:10.5281/zenodo.24889906
> https://github.com/simon-shlomo/nbt-algorithms
> (`CITATION.cff`)

The DOI
[10.5281/zenodo.24889906](https://doi.org/10.5281/zenodo.24889906)
names all versions.

> Hardstone R, Poil SS, Schiavone G, Jansen R, Nikulin VV,
> Mansvelder HD, Linkenkaer-Hansen K (2012) Detrended fluctuation
> analysis: a scale-free view on neuronal oscillations. *Front
> Physiol* 3:450. doi:10.3389/fphys.2012.00450

The version is `nbtcore.version()`, which `res.version` reports.

## References

- The archived routine provides the implementation reference. The worked tutorial walks through the profile, detrending windows and scaling fit. [nbt_doDFA.m](https://github.com/NBT-Analytics/NBTpublic/blob/3d5f8eb/Biomarkers/nbt_DFA/nbt_doDFA.m) · [DFA tutorial](https://www.poil.dk/tutorials/dfa/)
