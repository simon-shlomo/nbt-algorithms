# NBT FIR and amplitude envelope

Add the repository root to the MATLAB or Octave path and run
`nbt_setup()`. Call
`[A,Y,b] = nbt_amplitude_envelope(X,fs,[8 13],0.25)`.
`nbt_fir_bandpass` gives the same causal filtered signal `Y` and
Hamming-windowed taps `b`. Samples run down rows. `A` is the
magnitude of the FFT analytic signal of `Y`. Filter and envelope
are tested against a SciPy transliteration of NBT's code (not
against MATLAB's `hilbert` itself).

The filter is NBTpublic's, unchanged:
fir1's Hamming design, applied once forwards with `filter`. The
band-pass order is `floor(duration*fs)`; the low-pass order
(`band(1) == 0`) is NBT's `floor((2/high)*fs)`.

- **Delay and transient.** The group delay is `order/2` samples and
  the first `order` samples are the start-up transient. Neither is
  removed, as in NBT's `nbt_GetAmplitudeEnvelope`.
- **Weak DC rejection.** About 46 dB for 8–13 Hz at 0.25 s (250 Hz).
  A large DC offset or offset step leaks into `Y`, and the FFT-based
  Hilbert transform spreads it over the whole envelope. Remove the
  mean or high-pass filter first.
- **Warnings** (none changes the output): `nbt:fir:orientation`
  when `X` has more columns than rows, so time may run along the
  wrong dimension (NBT's `Filter_fir:Dimension`; a row vector is one
  channel and does not warn); `nbt:fir:shortFilter` when
  `2/low > duration` with `low > 0` (NBT's check);
  `nbt:fir:shortSignal` when a channel has no more samples than taps
  (the output is all transient); `nbt:fir:zeroRun` when a channel has
  a run of exact zeros of at least the longer of the filter and 1 s
  (`max(numel(b), fs)` samples), or is all zeros (reported as flat);
  the message names the channels and the run lengths in seconds.

## Differences from NBT

| | NBT (NBTpublic 3d5f8eb) | This library |
|---|---|---|
| Delay and transient | kept; `nbt_filter_fir` trims the start when called with `removeOffset` | kept, never trimmed; drop the first `numel(b) - 1` samples yourself |
| Taps | `fir1` (Signal Processing Toolbox) | a Hamming-window sinc computed directly, normalised to unit gain at the band centre (DC for a low-pass), as `fir1` scales; agreement with a SciPy transliteration of NBT's code shown by the tests (`tests/envelope/`) |
| Analytic signal | `hilbert` (Signal Processing Toolbox) | FFT analytic signal, equal to roundoff |

## Departures from NBT

- A row vector is one channel (NBT filtered each sample alone).
- NaN or Inf raises `nbt:fir:nonFinite` (NBT propagated it).
- Single or integer input gives double output.
- No `shortFilter` warning on a low-pass: NBT's `2/hp` is `Inf`
  there, so it fired on every low-pass call although the low-pass
  sets its own order.

## Verification

To run the tests, open the `tests` folder and call `run_tests()` in
MATLAB or GNU Octave.

## References

- The original NBT routines implement the FIR filter and Hilbert envelope. [nbt_filter_fir.m](https://github.com/NBT-Analytics/NBTpublic/blob/3d5f8eb/PreProcessing/nbt_filter_fir.m) · [nbt_GetAmplitudeEnvelope.m](https://github.com/NBT-Analytics/NBTpublic/blob/3d5f8eb/PreProcessing/nbt_GetAmplitudeEnvelope.m)
- Hardstone et al. (2012) describe why band-limited envelopes are used as input to DFA. [Detrended fluctuation analysis](https://doi.org/10.3389/fphys.2012.00450)
