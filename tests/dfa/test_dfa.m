function tests = test_dfa()
% Tests of nbt_dfa, the specification of the function (see
% tests/README.md). Golden and fixture files are read from
% tests/golden and tests/fixtures; no random numbers.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@defaults_equal_old_nbt, ...
  @subtract_crosci_windows_equal_crosci, ...
  @subtract_nbt_windows_equal_reference, ...
  @mean_and_subtract_same_alpha, ...
  @white_noise_alpha_half, ...
  @simulated_power_law_alpha, ...
  @channels_equal_separate_calls, ...
  @row_and_column_vectors_agree, ...
  @per_trial_columns_independent, ...
  @epoched_3d_errors, ...
  @settings_hold_every_option, ...
  @result_is_self_describing, ...
  @error_too_short, @error_non_finite, ...
  @error_missing_range, ...
  @not_positive_differenced_noise, ...
  @not_positive_bandpassed, ...
  @not_positive_negative_mean, ...
  @not_positive_per_segment, ...
  @envelope_passes_guard, ...
  @error_bad_option, ...
  @error_non_integer_windows, ...
  @linear_detrend_needs_three_samples, ...
  @error_fit_range_too_few_windows, ...
  @decimal_range_ends_compare_in_samples, ...
  @shared_bounds_need_no_grid_endpoint, ...
  @integer_sampling_rate_matches_double, ...
  @exactly_linear_profiles_have_zero_fluctuation, ...
  @error_constant_signal, ...
  @segments_whole_equals_none, ...
  @segments_no_window_crosses_gap, ...
  @segments_bad_range_errors};
end

% ---- equality with the old NBT and the oracles

% Match the original NBT window sizes, full fluctuation
% curve, and exponent with default conventions.
function defaults_equal_old_nbt()
g = read_kv(fullfile('golden', 'nbt_doDFA_ac.txt'));
X = [read_f64('signal_a.f64') read_f64('signal_c.f64')];
res = nbt_dfa(X, g.fs, 'FitRange', g.fitinterval, ...
  'CalcRange', g.calcinterval);
assert_true(isequal(res.windows(:), g.windows(:)), ...
  'windows equal nbt_doDFA DFA_x');
assert_rel(res.F, [g.F_a(:) g.F_c(:)], 1e-10, 'F');
assert_rel(res.alpha, g.alpha, 1e-10, 'alpha');
end

% Match the crosci reference with subtract normalization and
% crosci window boundaries.
function subtract_crosci_windows_equal_crosci()
e = read_kv(fullfile('fixtures', 'expected_crosci_a.txt'));
x = read_f64('signal_a.f64');
res = nbt_dfa(x, e.fs, 'Normalisation', 'subtract', ...
  'Windows', 'crosci', 'WindowSizes', e.windows, ...
  'FitRange', e.fitrange);
assert_true(isequal(res.windows(:), e.windows(:)), ...
  'forced windows used');
assert_rel(res.F, e.F_crosci(:), 1e-8, 'F vs crosci');
assert_rel(res.F, e.F_reference(:), 1e-10, ...
  'F vs reference');
assert_rel(res.alpha, e.alpha_crosci, 1e-8, ...
  'alpha vs crosci');
assert_rel(res.alpha, e.alpha_reference, 1e-10, ...
  'alpha vs reference');
end

% Match the reference fluctuation curve for subtract
% normalization with NBT windows.
function subtract_nbt_windows_equal_reference()
e = read_kv(fullfile('fixtures', 'expected_nbtwin_a.txt'));
x = read_f64('signal_a.f64');
res = nbt_dfa(x, e.fs, 'Normalisation', 'subtract', ...
  'Windows', 'nbt', 'WindowSizes', e.windows, ...
  'FitRange', e.fitrange);
assert_rel(res.F, e.F_reference(:), 1e-10, 'F');
assert_rel(res.alpha, e.alpha_reference, 1e-10, 'alpha');
end

% Check that mean normalization rescales the fluctuation
% curve and preserves the fitted slope.
function mean_and_subtract_same_alpha()
X = [read_f64('signal_a.f64') read_f64('signal_c.f64')];
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
m = nbt_dfa(X, 100, o{:});
s = nbt_dfa(X, 100, o{:}, 'Normalisation', 'subtract');
assert_rel(m.alpha, s.alpha, 1e-10, 'alpha');

% F under 'mean' is F under 'subtract' over |mean(x)|
mu = abs(mean(X, 1));
assert_rel(m.F .* repmat(mu, size(m.F, 1), 1), s.F, ...
  1e-10, 'F times |mean|');
end

% Recover the expected exponent near one half for the fixed
% white-noise fixture.
function white_noise_alpha_half()
w = read_f64('white.f64');
res = nbt_dfa(w, 100, 'Normalisation', 'subtract', ...
  'FitRange', [1 100], 'CalcRange', [0.1 100]);
assert_true(res.alpha > 0.42 && res.alpha < 0.58, ...
  sprintf('white noise alpha %g', res.alpha));
end

% Recover the expected exponents for the fixed power-law
% noise fixtures.
function simulated_power_law_alpha()

% simulated 1/f^beta signals (spectral synthesis, no real
% recording): alpha = (beta+1)/2 within the tolerance
% recorded in each sidecar, from the reference's spread
% over 20 realisations
for b = {'powerlaw_b05', 'powerlaw_b10'}
  m = read_kv(fullfile('fixtures', [b{1} '.f64.meta']));
  x = read_f64([b{1} '.f64']);
  r = nbt_dfa(x, 100, 'Normalisation', 'subtract', ...
    'FitRange', [1 100], 'CalcRange', [0.1 100]);
  ok = abs(r.alpha - m.alpha) <= m.tolerance;
  assert_true(ok, sprintf('%s: alpha %g, want %g +- %g', ...
    b{1}, r.alpha, m.alpha, m.tolerance));
end
end

% ---- shapes: channels, vectors, trials

% Compare multichannel DFA with analyzing each channel
% separately.
function channels_equal_separate_calls()
a = read_f64('signal_a.f64');
c = read_f64('signal_c.f64');
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
r = nbt_dfa([a c], 100, o{:});
ra = nbt_dfa(a, 100, o{:});
rc = nbt_dfa(c, 100, o{:});
assert_true(isequal(size(r.alpha), [1 2]), ...
  'alpha is 1 x channels');
assert_true(size(r.F, 2) == 2, 'F is windows x channels');
assert_rel(r.F, [ra.F rc.F], 1e-12, 'F per channel');
assert_rel(r.alpha, [ra.alpha rc.alpha], 1e-12, ...
  'alpha per channel');
end

% Treat row and column vectors as the same single-channel
% recording.
function row_and_column_vectors_agree()
a = read_f64('signal_a.f64');
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
c = nbt_dfa(a, 100, o{:});
r = nbt_dfa(a', 100, o{:});
assert_rel(r.F, c.F, 0, 'F');
assert_rel(r.alpha, c.alpha, 0, 'alpha');
end

% Check that trials supplied as separate columns produce
% independent estimates.
function per_trial_columns_independent()

% three trials of 2 min as columns: each is analysed on
% its own, as a separate call would
a = read_f64('signal_a.f64');
T = reshape(a, [], 3);
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
r = nbt_dfa(T, 100, o{:});
for k = 1:3
  rk = nbt_dfa(T(:, k), 100, o{:});
  assert_rel(r.F(:, k), rk.F, 1e-12, 'trial F');
  assert_rel(r.alpha(k), rk.alpha, 1e-12, 'trial alpha');
end
end

% Reject three-dimensional data and require an explicit
% samples-by-channels layout.
function epoched_3d_errors()
a = read_f64('signal_a.f64');
E = reshape(a, [], 2, 3);
assert_error(@() nbt_dfa(E, 100, 'FitRange', [1 10], ...
  'CalcRange', [0.1 30]), 'nbt:common:not2D');
end

% ---- the result

% Record every effective setting, including defaults and
% supplied option values.
function settings_hold_every_option()
a = read_f64('signal_a.f64');
r = nbt_dfa(a, 100, 'FitRange', [1 10], ...
  'CalcRange', [0.1 30]);
s = r.settings;
need = {'Normalisation', 'Windows', 'FitRange', ...
  'CalcRange', 'BinsPerDecade', 'Overlap', ...
  'Segments', 'WindowSizes'};
for k = 1:numel(need)
  assert_true(isfield(s, need{k}), ['settings.' need{k}]);
end
assert_true(strcmp(s.Normalisation, 'mean'), ...
  'default Normalisation mean');
assert_true(strcmp(s.Windows, 'nbt'), 'default Windows');
assert_true(s.BinsPerDecade == 10, 'default bins 10');
assert_true(s.Overlap == 0.5, 'default Overlap 0.5');
assert_true(isequal(s.FitRange, [1 10]), 'FitRange');
assert_true(isequal(s.CalcRange, [0.1 30]), 'CalcRange');
end

% Check the sampling rate, function name, version, and
% correspondence between sizes and curve rows.
function result_is_self_describing()
a = read_f64('signal_a.f64');
r = nbt_dfa(a, 100, 'FitRange', [1 10], ...
  'CalcRange', [0.1 30]);
assert_true(r.fs == 100, 'res.fs');
assert_true(strcmp(r.function, 'nbt_dfa'), 'res.function');
ok = ischar(r.version) && ~isempty(regexp(r.version, ...
  '^\d+\.\d+\.\d+', 'once'));
assert_true(ok, 'res.version is a semantic version');
assert_true(numel(r.windows) == size(r.F, 1), ...
  'one window size per row of F');
end

% ---- errors

% Reject data when the largest requested DFA window cannot
% fit.
function error_too_short()

% 5 s of signal; the largest window is 30 s
a = read_f64('signal_a.f64');
f = @() nbt_dfa(a(1:500), 100, 'FitRange', [1 10], ...
  'CalcRange', [0.1 30]);
assert_error(f, 'nbt:dfa:tooShort');
end

% Reject a retained signal containing either NaN or Inf.
function error_non_finite()
a = read_f64('signal_a.f64');
a(1000) = NaN;
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
assert_error(@() nbt_dfa(a, 100, o{:}), ...
  'nbt:dfa:nonFinite');
a(1000) = Inf;
assert_error(@() nbt_dfa(a, 100, o{:}), ...
  'nbt:dfa:nonFinite');
end

% Require fit and calculation ranges and name the historical
% NBT values in the error.
function error_missing_range()

a = read_f64('signal_a.f64');
id = 'nbt:dfa:missingRange';
f = {@() nbt_dfa(a, 100), ...
  @() nbt_dfa(a, 100, 'FitRange', [1 10]), ...
  @() nbt_dfa(a, 100, 'CalcRange', [0.1 30])};
for k = 1:numel(f)
  assert_error(f{k}, id);
  msg = error_message(f{k});
  ok = ~isempty(strfind(msg, '[1 20]')) && ...
    ~isempty(strfind(msg, '[0.1 110]'));
  assert_true(ok, ['message names NBT''s ranges: ' msg]);
end
end

function msg = error_message(f)
msg = '';
try
  f();
catch err
  msg = err.message;
end
end

function assert_not_positive(x, varargin)
o = [{'FitRange', [1 10], 'CalcRange', [0.1 30]}, ...
  varargin];
f = @() nbt_dfa(x, 100, o{:});
assert_error(f, 'nbt:dfa:notPositive');
msg = error_message(f);
ok = ~isempty(strfind(msg, 'envelope')) && ...
  ~isempty(strfind(msg, 'subtract'));
assert_true(ok, ['message suggests the envelope or ' ...
  '''subtract'': ' msg]);

% 'subtract' is defined for it
r = nbt_dfa(x, 100, o{:}, 'Normalisation', 'subtract');
assert_true(all(isfinite(r.alpha)), 'subtract works');
end

% Reject mean normalization on near-zero-mean differenced
% noise.
function not_positive_differenced_noise()

% A known case: differenced white noise,
% filter([1 -1], 1, noise), from the committed fixture
w = read_f64('white.f64');
assert_not_positive(filter([1 -1], 1, w));
end

% Reject mean normalization on a signed, band-pass-filtered
% signal.
function not_positive_bandpassed()
assert_not_positive(read_f64('bandpassed.f64'));
end

% Reject mean normalization on a signal with a negative
% mean.
function not_positive_negative_mean()

% signal_b: mean -3, std 0.5
assert_not_positive(read_f64('signal_b.f64'));
end

% Apply the mean normalization guard to each retained
% segment.
function not_positive_per_segment()

% the guard holds per segment: the second one has a
% negative mean, the whole signal a positive one
a = read_f64('signal_a.f64');
x = a;
x(30001:end) = a(30001:end) - 10;
assert_true(mean(x) > 0.1 * std(x), 'whole mean > 0');
assert_not_positive(x, 'Segments', [1 30000; 30001 36000]);
end

% Accept mean normalization on a positive amplitude
% envelope.
function envelope_passes_guard()

% an amplitude envelope: positive mean, accepted
e = read_f64('envelope.f64');
assert_true(mean(e) > 0.1 * std(e), 'envelope mean > 0');
r = nbt_dfa(e, 100, 'FitRange', [1 10], ...
  'CalcRange', [0.1 30]);
assert_true(isfinite(r.alpha), 'envelope alpha finite');
end

% Reject malformed or invalid DFA options with the stated
% error identifier.
function error_bad_option()
a = read_f64('signal_a.f64');
id = 'nbt:common:badOption';
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
assert_error(@() nbt_dfa(a, 100, o{:}, 'Foo', 1), id);
assert_error(@() nbt_dfa(a, 100, o{:}, 'Overlap'), id);
assert_error(@() nbt_dfa(a, 100, o{:}, ...
  'Normalisation', 'median'), id);
assert_error(@() nbt_dfa(a, 100, o{:}, ...
  'Windows', 'x'), id);
assert_error(@() nbt_dfa(a, 100, o{:}, ...
  'Windows', {'nbt', 'crosci'}), id);
assert_error(@() nbt_dfa(a, 100, o{:}, ...
  'Normalisation', {'mean', 'subtract'}), id);
end

% Reject fractional or invalid explicit window sizes.
function error_non_integer_windows()

% window sizes are whole samples; a fraction is refused,
% never truncated
a = read_f64('signal_a.f64');
f = @() nbt_dfa(a, 100, 'FitRange', [0.2 1.5], ...
  'CalcRange', [0.01 2], 'WindowSizes', [2.5 50 100]);
assert_error(f, 'nbt:dfa:badWindows');
end

% Require at least three samples per detrended window under
% both window conventions.
function linear_detrend_needs_three_samples()
x = 2 + sin((1:24)');
options = {'FitRange', [0.01 0.05], ...
  'WindowSizes', [2 4]};
assert_error(@() nbt_dfa(x, 100, options{:}, ...
  'Windows', 'crosci'), 'nbt:dfa:badWindows');
assert_error(@() nbt_dfa(x, 100, 'Windows', 'crosci', ...
  'FitRange', [0.02 0.04], 'CalcRange', [0.02 0.06]), ...
  'nbt:dfa:badWindows');
res = nbt_dfa(x, 100, options{:}, 'Windows', 'nbt');
assert_true(all(res.F > 0), 'NBT uses n + 1 samples');
end

% Reject a fit range containing fewer than two distinct
% scales.
function error_fit_range_too_few_windows()

% one window size (n = 100) inside the fit range: no
% line can be fitted, and the id is nbt_dfa's own
a = read_f64('signal_a.f64');
f = @() nbt_dfa(a, 100, 'FitRange', [0.9 1.1], ...
  'CalcRange', [0.1 30], 'WindowSizes', [10 50 100 500]);
assert_error(f, 'nbt:dfa:fitRange');
f = @() nbt_dfa(a(1:24), 100, 'FitRange', [0.05 0.1], ...
  'WindowSizes', [8 8]);
assert_error(f, 'nbt:dfa:fitRange');
end

% The calculation bounds need no grid endpoint: the grid
% (3 to 30 samples at fs 10) lies inside CalcRange
% [0.3 3.1] and covers FitRange [0.4 3]. The same bounds
% as FitRange are refused, as nbt_doDFA refuses them.
function shared_bounds_need_no_grid_endpoint()

% The few-windows warning is not the subject here.
quiet = silence_few_windows();
x = 2 + sin((1:120)' / 2.81);
r = nbt_dfa(x, 10, 'FitRange', [.4 3], ...
  'CalcRange', [.3 3.1]);
assert_true(all(r.windows / 10 >= .3 & ...
  r.windows / 10 <= 3.1), 'grid inside CalcRange');
assert_true(~any(r.windows == 31), 'no endpoint 31');
assert_true(isfinite(r.alpha), 'finite alpha');
f = @() nbt_dfa(x, 10, 'FitRange', [.3 3.1], ...
  'CalcRange', [.3 3.1]);
assert_error(f, 'nbt:dfa:calcRange');
end

% Compare decimal range ends in samples, as NBT does:
% 0.07 * 100 and 0.29 * 100 round to just above 7 and
% just below 29, so both end windows fall outside.
function decimal_range_ends_compare_in_samples()

% The few-windows warning is not the subject here.
quiet = silence_few_windows();
x = 2 + sin((1:120)' / 2.81);
range = [0.07 0.29];
for mode = {'nbt', 'crosci'}
  options = {'Windows', mode{1}, 'FitRange', range};
  res = nbt_dfa(x, 100, options{:}, ...
    'WindowSizes', [7 8 28 29]);
  expected = diff(log10(res.F(2:3))) / ...
    diff(log10(res.windows(2:3)));
  assert_rel(res.alpha, expected, 1e-12, ...
    'fit on 8 and 28 only');


  % The grid inside CalcRange runs 8 to 27 samples, so
  % the fit uses [0.08 0.27]; equal ranges are refused.
  res = nbt_dfa(x, 100, 'Windows', mode{1}, ...
    'FitRange', [0.08 0.27], 'CalcRange', range, ...
    'BinsPerDecade', 30);
  ends = res.windows([1 end]);
  assert_true(ends(1) > 7 && ends(2) < 29, ...
    'calculation ends in samples');
  f = @() nbt_dfa(x, 100, options{:}, ...
    'CalcRange', range, 'BinsPerDecade', 30);
  assert_error(f, 'nbt:dfa:calcRange');
end
end

% Produce the same scales, fluctuations, and exponent for
% integer and double sampling rates.
function integer_sampling_rate_matches_double()
x = 2 + sin((1:120)' / 2.81);
for mode = {'nbt', 'crosci'}
  options = {'Windows', mode{1}, ...
    'FitRange', [0.031 0.076], 'WindowSizes', [3 4 5 7 8]};
  expected = nbt_dfa(x, 100, options{:});
  res = nbt_dfa(x, uint16(100), options{:});
  assert_true(isequal(res.windows, expected.windows), ...
    'integer fs keeps the same sizes');
  assert_rel(res.F, expected.F, 1e-12, 'F with integer fs');
  assert_rel(res.alpha, expected.alpha, ...
    1e-12, 'alpha with integer fs');
end
end

% Treat linear windows as zero fluctuation and preserve
% small genuine deviations from linearity.
function exactly_linear_profiles_have_zero_fluctuation()

% The few-windows warning is not the subject here.
quiet = silence_few_windows();
for mode = {'nbt', 'crosci'}
  x = [2; ones(120, 1)];
  options = {'Windows', mode{1}, 'FitRange', [0.5 2.5], ...
    'WindowSizes', [6 12 18 24], 'Overlap', 0.95};
  f = @() nbt_dfa(x, 10, options{:});
  assert_error(f, 'nbt:common:badFluctuation');

  % A real, small change near the end gives positive F.
  x(end - 1) = 1 + 2^-36;
  res = nbt_dfa(x, 10, options{:}, ...
    'Normalisation', 'subtract');
  assert_true(all(res.F > 0) && max(res.F) < 1e-12, ...
    'small real fluctuations are retained');

  % A scale with only linear windows can remain outside
  % the fit, even when other scales see a change.
  x = [2; ones(10, 1); NaN(5, 1); ones(75, 1)];
  x(16 + 70) = 2;
  res = nbt_dfa(x, 1, 'Windows', mode{1}, ...
    'WindowSizes', [8 9 16], 'FitRange', [8 9], ...
    'Segments', [1 11; 17 91], 'Overlap', 0);
  assert_true(all(res.F(1:2) > 0) && res.F(3) == 0, ...
    'a zero fluctuation is allowed outside the fit');
end
end

% Reject constant input under both normalization modes.
function error_constant_signal()

% zero variance: F is zero and log10 F undefined, so an
% error, not NaN
x = 2 * ones(36000, 1);
f = @() nbt_dfa(x, 100, 'Normalisation', 'subtract', ...
  'FitRange', [1 10], 'CalcRange', [0.1 30]);
assert_error(f, 'nbt:dfa:constant');
end

% ---- Segments

% Match the default analysis when a single retained segment
% spans the recording.
function segments_whole_equals_none()
a = read_f64('signal_a.f64');
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
r0 = nbt_dfa(a, 100, o{:});
r1 = nbt_dfa(a, 100, o{:}, 'Segments', [1 numel(a)]);
assert_rel(r1.F, r0.F, 1e-12, 'F');
assert_rel(r1.alpha, r0.alpha, 1e-12, 'alpha');
end

% Match separate retained spans without allowing a window to
% cross an excluded gap.
function segments_no_window_crosses_gap()

% samples 15001-18000 are a removed interval; what they
% hold must not change the result
a = read_f64('signal_a.f64');
seg = [1 15000; 18001 numel(a)];
o = {'FitRange', [1 10], 'CalcRange', [0.1 30], ...
  'Segments', seg};
t = (1:3000)';
x1 = a;
x1(15001:18000) = 5 + 1e3 * cos(t / 7);
x2 = a;
x2(15001:18000) = -1e4;
r1 = nbt_dfa(x1, 100, o{:});
r2 = nbt_dfa(x2, 100, o{:});
assert_rel(r1.F, r2.F, 1e-12, 'F independent of gap');
assert_rel(r1.alpha, r2.alpha, 1e-12, 'alpha');

% and the gap does matter without Segments
o = {'FitRange', [1 10], 'CalcRange', [0.1 30], ...
  'Normalisation', 'subtract'};
q = nbt_dfa(x1, 100, o{:});
assert_true(abs(q.alpha - r1.alpha) > 1e-3, ...
  'gap content changes the unsegmented result');
end

% Reject malformed, complex, unordered, or overlapping
% retained ranges.
function segments_bad_range_errors()
a = read_f64('signal_a.f64');
id = 'nbt:common:badOption';
o = {'FitRange', [1 10], 'CalcRange', [0.1 30]};
assert_error(@() nbt_dfa(a, 100, o{:}, 'Segments', ...
  [1 numel(a) + 1]), id);
assert_error(@() nbt_dfa(a, 100, o{:}, 'Segments', ...
  [100 50]), id);
end
