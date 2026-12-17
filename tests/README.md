# Tests

Run from this folder, in GNU Octave or MATLAB:

```
octave-cli --no-gui --eval "run_tests"
matlab -batch "run_tests"
```

`run_tests` finds `test_*.m` here and in the subfolders
(`common/`: the runner, the layout, style, licence, `nbt_setup` and
the shared functions; `dfa/`: `nbt_dfa`; `envelope/`:
`nbt_fir_bandpass` and `nbt_amplitude_envelope`; `golden/`,
`fixtures/` and `reference/` hold data and generators); it calls `nbt_setup` and
adds `common/` (the test helpers); each returns a cell of handles to
its local test functions. One line per test; the call errors
(non-zero exit) with `nbt:tests:failed` on any failure, with
`nbt:tests:noTests` when no test is found, and with
`nbt:tests:emptySuite` when one of the suites `common`, `dfa` and
`envelope` finds no test (`run_tests` with no arguments;
`run_tests(folder, suites)` names other suites).

## Continuous integration

`.github/workflows/tests.yml` runs on pull requests, pushes to
`main` and by hand:

- the suite in MATLAB R2021a (the oldest release MathWorks'
  `setup-matlab` installs) and R2026a, base MATLAB only;
- the suite in GNU Octave 8.4 (the Ubuntu 24.04 package), the
  oldest Octave the README names;
- `make_golden_matlab` in MATLAB R2026a with the Signal Processing
  Toolbox: the vendored NBT code (`fir1`, `hilbert`, `nbt_doDFA`)
  regenerates the DFA golden, the filter and envelope cases, the
  analytic, roundoff and DC-step references and
  `fixtures/envelope.f64`, and compares them with the committed
  files at the suite's tolerances (DFA 1e-12, filter and envelope
  1e-10, relative to the largest reference value). It also fails
  when a `.meta` sidecar lacks `file`, `generator`, `date` or a
  tool version. The regenerated values, `report.txt` and
  `provenance.txt` (MATLAB and toolbox versions, arch, date,
  commit) are uploaded as the artifact `golden-matlab`; the
  committed references are never overwritten. Random signals,
  crosci and Python DFA expectations and the LRTC alphas are made
  by NumPy and crosci only and are not regenerated.


## The specification of `nbt_dfa` (from the tests)

```
res = nbt_dfa(X, fs, Name, Value, ...)
```

- `X` samples x channels (a vector is one channel; row and column
  agree); 3-D input errors with `nbt:common:not2D`.
- Output fields: `alpha` (1 x channels), `F` (windows x channels),
  `windows` (window sizes in samples), `settings` (every option,
  defaults filled in), `fs`, `function` (`'nbt_dfa'`), `version`.
- Options and defaults: `Normalisation` `'mean'` (NBT: the signal
  divided by its mean, then the profile) or `'subtract'` (profile
  `cumsum(x - mean(x))`, as crosci); `Windows` `'nbt'` (`y(k:k+n)`,
  n+1 samples, `k = 1:round(n*(1-Overlap)):N-n`) or `'crosci'`
  (`y(k:k+n-1)`, n samples, `k = 1:floor(n/2):N-n`); `FitRange`,
  `CalcRange` (seconds, required; NBT's log grid, `BinsPerDecade` 10);
  `Overlap` 0.5; `Segments` (n x 2 sample
  ranges; windows never cross a segment edge, the samples outside
  do not affect the result); `WindowSizes` (samples; forces the
  window sizes in place of the grid). Linear detrending per window;
  F the mean RMS over windows; alpha the least-squares slope of
  log10 F on log10 n inside `FitRange`. Range ends are
  inclusive, compared in samples (`n >= a*fs`) as NBT does. Exactly linear profiles give zero window
  RMS, and scales with zero F can be returned outside the fit.
- Errors: `nbt:dfa:tooShort`, `nbt:dfa:nonFinite`,
  `nbt:dfa:badWindows` (invalid window size, including fewer
  than three actual samples),
  `nbt:dfa:fitRange` (fewer than two distinct sizes in `FitRange`),
  `nbt:common:badFluctuation` (nonpositive or nonfinite fitted F),
  `nbt:dfa:constant` (an error for a constant signal or segment
  alone; a warning, with NaN results, for a constant channel among
  others),
  `nbt:dfa:missingRange` (`FitRange` or `CalcRange` not given;
  they are required, and the message names NBT's old values,
  FitRange [1 20] s, CalcRange [0.1 110] s),
  `nbt:dfa:notPositive` (`'mean'` unless mean > 0.1 x std, per
  channel and per segment; the message suggests the amplitude
  envelope or `'subtract'`),
  `nbt:common:not2D`, `nbt:common:badOption`.

## Oracles

- `golden/nbt_doDFA_ac.txt`: the old NBT's `nbt_doDFA`, vendored
  verbatim in `reference/nbt_doDFA.m` (NBTpublic commit
  3d5f8eb4b0336926cf2e2bd3b1bc8b3e1a378f98,
  `Biomarkers/nbt_DFA/nbt_doDFA.m`, sha256 82d5337a...ea5ae99,
  GPL-3.0-or-later, headers kept), run in GNU Octave by
  `reference/make_golden.m` through `reference/nbt_golden_dfa.m`.
  NBT's framework is replaced by shims in `reference/shims/`
  (`nbt_DFA` as a struct, `nbt_RemoveIntervals` and
  `nbt_UpdateBiomarkerInfo` as identity). Its one toolbox call,
  `lsline` (Statistics Toolbox), only draws the plot's fit line;
  the exponent is already the plain least-squares fit `X\Y`. The
  harness runs without the plot and replaces `lsline` by a shim
  that errors if called. No MATLAB licence was used; not yet
  regenerated in MATLAB.
- `fixtures/expected_*.txt`: written by `fixtures/make_fixtures.py`
  from crosci (0.1.13, `run_DFA`; Academic Public License,
  non-commercial; only its output numbers are committed, none of
  its code) and an independent pure-Python DFA reference
  (included in the generator). Window sizes and fit range are stored and forced.
- Fixture signals are stored as little-endian float64 (`*.f64`).
  Each golden and fixture file has a `.meta` sidecar with its
  generator, tool versions, date, and sha256.
- Deterministic generated signals check both window conventions at
  six overlaps. A separate calculation checks the full fluctuation
  curve across gaps and unequal segments, and the fit with repeated
  scales and inclusive endpoints. Another test checks how per-channel
  gain and offset affect the result.
  [Generated tests](dfa/test_properties.m)
- `reference/envelope/`: the reference of `nbt_fir_bandpass` and
  `nbt_amplitude_envelope`, written by
  `reference/make_envelope_reference.py`. It is a scipy
  transliteration of the vendored originals, not a run of them:
  `reference/nbt_filter_fir.m` and
  `reference/nbt_GetAmplitudeEnvelope.m` (NBTpublic commit
  3d5f8eb4b0336926cf2e2bd3b1bc8b3e1a378f98,
  `PreProcessing/nbt_filter_fir.m`, sha256 a7dc7cd9...a4d4f6d3,
  and `PreProcessing/nbt_GetAmplitudeEnvelope.m`, sha256
  c123a031...fecdd5f1f;
  GPL-3.0-or-later, byte-identical, git blob SHAs equal to GitHub's).
  They call MATLAB's Signal Processing Toolbox (`fir1`, `hilbert`),
  which GNU Octave lacks without the signal package, so the
  generator keeps NBT's expressions literally (band-pass order
  `floor(fir_order*fs)`; low-pass `fir_order = 2/lp`, order
  `floor(fir_order*fs)`) and stands in scipy:
  `fir1(n, Wn)` is `firwin(n+1, Wn, window='hamming',
  pass_zero=<low-pass>, scale=True)` (fir1's default window is
  Hamming and it scales the pass band to unit gain, at DC for a
  low-pass and at the band centre for a band-pass, which is what
  `scale=True` does), `filter(b,1,x)` is `lfilter(b, 1, x,
  axis=0)`, `hilbert` is `scipy.signal.hilbert(axis=0)`. Cases:
  fs 128, 250, 256, 500, 1000, 1024 and 250.7 Hz, bands [8 13],
  [1 4], [30 45] and low-pass [0 4], several durations, multi-
  channel input; the analytic signal for odd and even N; a low-
  pass case (fs 109, lp 10.9) where `floor((2/lp)*fs)` = 19 but
  `floor(2*fs/lp)` = 20; a DC step; and an LRTC signal whose
  modulation has DFA exponent 0.75 by construction (seeds and
  spread in its `.meta`). Not yet regenerated in MATLAB from
  the vendored files.
- Everything in `reference/` named after an NBT routine
  (`nbt_doDFA.m`, `nbt_filter_fir.m`,
  `nbt_GetAmplitudeEnvelope.m`) is copied unchanged from
  NBTpublic 3d5f8eb under GPL-3 (its `Readme.txt` is in that
  repository).
- `reference/nbtpublic_names.txt`: the function and class names of
  NBTpublic 3d5f8eb (outside `External/`), for the case-insensitive
  name check.

## The layout and the shared functions (from the tests)

```
nbt_setup.m   README.md  LICENSE
common/+nbtcore/   check_signal.m  segments.m  result.m  loglog_fit.m
dfa/      nbt_dfa.m
envelope/ nbt_fir_bandpass.m  nbt_amplitude_envelope.m
tests/    run_tests.m   common/  dfa/   fixtures/  reference/
```

- `nbt_setup` adds the library's folders (only the root, `common/`,
  `dfa/` and `envelope/`; `common/` makes the package visible) to the path; calling it again changes nothing. A
  fresh Octave (`--no-init-file`) or MATLAB (`-batch`) session is
  started to check it (skipped, with the reason printed, when MATLAB
  cannot start a second session, as on CI without a licence).
- The shared helpers are the package `nbtcore` in `common/+nbtcore/`
  (called `nbtcore.check_signal` and so on; the library needs MATLAB
  R2021a or GNU Octave 8.4 or newer, the oldest releases CI tests). No `nbt_check_signal` or
  other flat helper name exists.
- `X = nbtcore.check_signal(X, fs, name)`: a row vector becomes a
  column, single becomes double; errors `nbt:<name>:nonFinite`,
  `nbt:common:nonNumeric` (char, cell, struct, logical),
  `nbt:common:notReal`, `nbt:common:not2D`, `nbt:common:empty`,
  `nbt:common:badFs` (fs not a positive finite real scalar).
- `seg = nbtcore.segments(N, seg)`: `[]` gives `[1 N]`; segments are an
  n x 2 list of integer sample ranges inside 1..N, start <= end,
  sorted and non-overlapping, else `nbt:common:badOption`.
  Trials are analysed as columns of X, not as segments.
- `res = nbtcore.result(fname, fs, settings, values)`: the fields of
  `values`, plus `settings`, `fs`, `function` and `version`.
- `[slope, intercept] = nbtcore.loglog_fit(x, F, range)`: per column of
  F, the least-squares line of log10 F on log10 x over
  range(1) <= x <= range(2), as `polyfit`. The range can be
  omitted to fit all rows. A fit requires at least two distinct
  sizes and finite positive F at all selected sizes.
