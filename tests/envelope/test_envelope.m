function tests = test_envelope()
% nbt_fir_bandpass and nbt_amplitude_envelope against the
% stored reference (a scipy transliteration of NBTpublic
% 3d5f8eb nbt_filter_fir.m and nbt_GetAmplitudeEnvelope.m,
% tests/reference/make_envelope_reference.py) and against
% properties of the filter. Simulated signals only.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@golden_taps, @golden_filtered, ...
  @golden_envelope, @analytic_odd_and_even, ...
  @lowpass_order_roundoff, @gain_at_band_centre, ...
  @stopband_20hz, @group_delay_half_order, ...
  @channels_independent, @square_is_columns, ...
  @row_is_one_channel, ...
  @integer_and_single_input, @dc_step_spreads, ...
  @lrtc_alpha_recovered};
end

function golden_taps()
s = silence_fir();
for k = 1:env_ncases()
  c = env_case(k);
  [~, b] = nbt_fir_bandpass(c.x, c.fs, c.band, ...
    c.duration);
  assert_close(b(:)', c.b, 1e-10, ...
    sprintf('taps of case %d', k));
end
end

function golden_filtered()
s = silence_fir();
for k = 1:env_ncases()
  c = env_case(k);
  y = nbt_fir_bandpass(c.x, c.fs, c.band, c.duration);
  assert_true(isa(y, 'double'), 'output double');
  assert_close(y, c.y, 1e-10, ...
    sprintf('filtered case %d', k));
end
end

function golden_envelope()
s = silence_fir();
for k = 1:env_ncases()
  c = env_case(k);
  [a, y, b] = nbt_amplitude_envelope(c.x, c.fs, ...
    c.band, c.duration);
  what = sprintf('case %d', k);
  assert_close(a, c.a, 1e-10, ['envelope ' what]);
  assert_close(y, c.y, 1e-10, ['filtered ' what]);
  assert_close(b(:)', c.b, 1e-10, ['taps ' what]);
end
end

% FFT analytic signal against scipy.signal.hilbert, which
% treats the Nyquist bin of an even length as MATLAB's
% hilbert does.
function analytic_odd_and_even()
for name = {'odd', 'even'}
  d = env_f64(['analytic_' name{1} '.f64']);
  n = numel(d) / 3;
  x = d(1:n);
  h = d(n + 1:2 * n) + 1i * d(2 * n + 1:end);
  z = nbtcore.analytic_signal(x);
  assert_close(z, h, 1e-10, ['analytic ' name{1}]);
end
end

% NBT computes the low-pass order as floor((2/lp)*fs); at
% this (fs, lp) that is one less than floor(2*fs/lp).
function lowpass_order_roundoff()
s = silence_fir();
r = read_kv(fullfile('reference', 'envelope', ...
  'roundoff.txt'));
want = floor((2 / r.lp) * r.fs);
assert_true(want == r.order && ...
  want ~= floor(2 * r.fs / r.lp), 'stored case');
x = randn_fixed(4 * round(r.fs), 1);
[~, b] = nbt_fir_bandpass(x, r.fs, [0 r.lp], 0.25);
assert_true(numel(b) == want + 1, sprintf( ...
  'want %d taps, got %d', want + 1, numel(b)));
assert_close(b(:)', env_f64('roundoff.f64')', 1e-10, ...
  'roundoff taps');
end

% fir1 scales the pass band to unit gain at its centre.
function gain_at_band_centre()
s = silence_fir();
cases = {250, [8 13], 0.25; 1000, [1 4], 0.5; ...
  250.7, [30 45], 0.25};
for k = 1:size(cases, 1)
  [fs, band, dur] = cases{k, :};
  [~, b] = nbt_fir_bandpass(randn_fixed(4000, 1), fs, ...
    band, dur);
  m = numel(b) - 1;
  t = (0:m) - m / 2;
  g = sum(b(:)' .* cos(2 * pi * mean(band) * t / fs));
  assert_true(abs(g - 1) < 1e-3, sprintf( ...
    'gain %g at the centre of case %d', g, k));
end
end

% A 20 Hz unit sine through [8 13] Hz, 0.25 s, at 250 Hz:
% the steady-state output stays below 1e-3 (the filter's
% gain there is 1.5e-4).
function stopband_20hz()
s = silence_fir();
fs = 250;
t = (0:10 * fs - 1)' / fs;
x = sin(2 * pi * 20 * t);
[y, b] = nbt_fir_bandpass(x, fs, [8 13], 0.25);
yy = y(numel(b) + 1:end);
assert_true(max(abs(yy)) < 1e-3, sprintf( ...
  'stop-band output %g', max(abs(yy))));
end

% A linear-phase FIR of even order m delays by m/2: the
% impulse response peaks at sample m/2 + 1.
function group_delay_half_order()
s = silence_fir();
fs = 250;
x = zeros(400, 1);
x(1) = 1;
[y, b] = nbt_fir_bandpass(x, fs, [8 13], 0.25);
m = numel(b) - 1;
assert_true(mod(m, 2) == 0, 'even order');
[~, i] = max(abs(y));
assert_true(i == m / 2 + 1, sprintf( ...
  'peak at %d, want %d', i, m / 2 + 1));
assert_close(y(1:numel(b)), b(:), 1e-12, ...
  'impulse response equals the taps');
end

function channels_independent()
s = silence_fir();
x = randn_fixed(2000, 3);
[a, y] = nbt_amplitude_envelope(x, 250, [8 13], 0.25);
for j = 1:3
  [aj, yj] = nbt_amplitude_envelope(x(:, j), 250, ...
    [8 13], 0.25);
  assert_close(y(:, j), yj, 1e-14, 'filtered channel');
  assert_close(a(:, j), aj, 1e-14, 'envelope channel');
end
end

% A square 70-by-70 input is samples by channels: each
% column is filtered alone, so a filter along the second
% dimension for square input fails.
function square_is_columns()
s = silence_fir();
x = randn_fixed(70, 70);
[a, y, b] = nbt_amplitude_envelope(x, 250, [8 13], 0.25);
for k = 1:70
  assert_close(y(:, k), filter(b, 1, x(:, k)), 1e-14, ...
    sprintf('filtered column %d', k));
  ak = nbt_amplitude_envelope(x(:, k), 250, [8 13], 0.25);
  assert_close(a(:, k), ak, 1e-14, ...
    sprintf('envelope column %d', k));
end
end

% A row vector is one channel, as a column is.
function row_is_one_channel()
s = silence_fir();
x = randn_fixed(1500, 1);
[a1, y1] = nbt_amplitude_envelope(x, 250, [8 13], 0.25);
[a2, y2] = nbt_amplitude_envelope(x', 250, [8 13], ...
  0.25);
assert_true(numel(y2) == 1500, 'one channel');
assert_close(y2(:), y1, 1e-14, 'filtered');
assert_close(a2(:), a1, 1e-14, 'envelope');
end

function integer_and_single_input()
s = silence_fir();
x = round(1000 * randn_fixed(1500, 2));
for cls = {'int16', 'single'}
  xi = feval(cls{1}, x);
  [a, y] = nbt_amplitude_envelope(xi, 250, [8 13], ...
    0.25);
  [ad, yd] = nbt_amplitude_envelope(double(xi), 250, ...
    [8 13], 0.25);
  assert_true(isa(a, 'double') && isa(y, 'double'), ...
    ['double output from ' cls{1}]);
  assert_close(y, yd, 1e-14, ['filtered ' cls{1}]);
  assert_close(a, ad, 1e-14, ['envelope ' cls{1}]);
end
end

% Inherited behaviour, documented: a 10 Hz unit sine with
% a DC step of 200 halfway, [8 13] Hz, 0.25 s, 250 Hz. The
% causal filter leaks the step into the band, and the FFT
% Hilbert transform (a non-causal, circular operation)
% spreads that leak over the whole record, so the envelope
% is wrong also BEFORE the step: in the reference the
% largest deviation from 1 there is 0.93 and the median
% 0.13 (samples numel(b)+1 to N/2-numel(b)).
function dc_step_spreads()
s = silence_fir();
r = read_kv(fullfile('reference', 'envelope', ...
  'dcstep.txt'));
d = env_f64('dcstep.f64');
x = d(1:r.N);
want = d(r.N + 1:end);
[a, ~, b] = nbt_amplitude_envelope(x, r.fs, [8 13], ...
  0.25);
assert_close(a, want, 1e-10, 'envelope with the step');
nb = numel(b);
pre = abs(a(nb + 1:r.N / 2 - nb) - 1);
assert_true(max(pre) > 0.5 && median(pre) > 0.05, ...
  sprintf('deviation before the step: max %g, med %g', ...
  max(pre), median(pre)));
end

% A 10 Hz sine modulated by 1 + 0.2 z, z unit-variance
% 1/f^0.5 noise below 2 Hz, so the modulation has DFA
% exponent (0.5 + 1)/2 = 0.75 by construction (20 seeds:
% 0.752 +- 0.010 for the modulation itself, see the
% .meta). Its [8 13] Hz envelope recovers 0.75 +- 0.05.
% The fit starts at 5 s, above the band limit's effect.
function lrtc_alpha_recovered()
s = silence_fir();
w = silence_few_windows();
r = read_kv(fullfile('reference', 'envelope', ...
  'lrtc.txt'));
x = env_f64('lrtc.f64');
a = nbt_amplitude_envelope(x, r.fs, [8 13], 0.25);
res = nbt_dfa(a, r.fs, 'FitRange', r.FitRange, ...
  'CalcRange', r.CalcRange);
assert_true(abs(res.alpha - r.alpha) <= 0.05, ...
  sprintf('alpha %g, want %g +- 0.05', res.alpha, ...
  r.alpha));
end

% Deterministic noise without the random generator's
% state: a fixed stretch of the stored white fixture.
function x = randn_fixed(n, nch)
w = read_f64('white.f64');
x = reshape(w(1:n * nch), n, nch);
end
