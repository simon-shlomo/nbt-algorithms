function tests = test_stress()
% Stress tests for nbt_dfa: runs of exact zeros
% (nbt:dfa:zeroRun), errors that name the channel and
% segment, near-constant and out-of-range signals, and
% fixtures with known exponents (fractional Gaussian
% noise, a random walk, alternating samples) plus input
% types. Simulated data only, fixed seeds.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@zero_run_warns, @clean_is_silent, ...
  @short_zero_run_silent, @zero_run_outside_segments, ...
  @constant_names_channel, ...
  @single_constant_channel_errors, ...
  @nonfinite_names_channel, ...
  @constant_names_segment, @near_constant_analysed, ...
  @small_variation_passes, @huge_sample_range, ...
  @fgn_recovers_h, @random_walk_alpha, ...
  @input_types_refused, @row_equals_column, ...
  @alternating_alpha_near_zero, @minimum_length_warns};
end

function x = noise(n, seed)
randn('state', seed);
x = randn(n, 1);
end

% Settings for the zero-run cases: the smallest fitted
% window is 20 samples (0.2 s at 100 Hz).
function o = opts()
o = {'Normalisation', 'subtract', 'CalcRange', ...
  [0.1 10], 'FitRange', [0.2 8]};
end

% The id of the zeroRun warning, turned into an error;
% '' when there is none. fewWindows is silenced.
function id = zero_id(x, varargin)
w = 'nbt:dfa:zeroRun';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('error', w);
c = silence_few_windows();
id = '';
try
  nbt_dfa(x, 100, varargin{:});
catch err
  id = err.identifier;
end
end

function zero_run_warns()
o = opts();
x = noise(6000, 3);
x(2001:2030) = 0;
id = zero_id(x, o{:});
assert_true(strcmp(id, 'nbt:dfa:zeroRun'), ...
  ['want nbt:dfa:zeroRun, got "' id '"']);
end

function clean_is_silent()
o = opts();
id = zero_id(noise(6000, 3), o{:});
assert_true(isempty(id), ['no warning, got "' id '"']);
end

function short_zero_run_silent()
o = opts();
x = noise(6000, 3);
x(2001:2019) = 0;
id = zero_id(x, o{:});
assert_true(isempty(id), ['no warning, got "' id '"']);
end

function zero_run_outside_segments()
o = opts();
x = noise(7000, 3);
x(6201:6400) = 0;
id = zero_id(x, o{:}, 'Segments', [1 6000]);
assert_true(isempty(id), ['no warning, got "' id '"']);
end

% The error with id want, or a test failure naming what
% happened; returns the message.
function msg = error_msg(f, want)
msg = '';
try
  f();
catch err
  assert_true(strcmp(err.identifier, want), ...
    ['want ' want ', got ' err.identifier ': ' ...
    err.message]);
  msg = err.message;
  return
end
error('nbt:tests:noError', 'want %s, got none', want);
end

function r = run_dfa(x, varargin)
c = silence_few_windows();
r = nbt_dfa(x, 100, varargin{:});
end

function x = three(n)
x = [noise(n, 4), noise(n, 5), noise(n, 6)];
end

% A constant channel among others (here 2, valid under
% 'mean' normalisation) gives NaN alpha and F with the
% warning nbt:dfa:constant; the others equal
% single-channel calls.
function constant_names_channel()
o = {'Normalisation', 'mean', 'CalcRange', [0.1 10], ...
  'FitRange', [0.2 8]};
x = three(6000) + 5;
x(:, 2) = 2;
w = 'nbt:dfa:constant';
old = warning('query', w);
restore = onCleanup(@() warning(old.state, w));
warning('off', w);
lastwarn('');
r = run_dfa(x, o{:});
[~, id] = lastwarn();
assert_true(strcmp(id, w), ['want warning ' w ', got "' ...
  id '"']);
assert_true(isnan(r.alpha(2)), ...
  'constant channel alpha NaN');
assert_true(all(isnan(r.F(:, 2))), ...
  'constant channel F NaN');
r1 = run_dfa(x(:, 1), o{:});
r3 = run_dfa(x(:, 3), o{:});
assert_rel(r.alpha([1 3]), [r1.alpha r3.alpha], 1e-12, ...
  'other channels alpha');
assert_rel(r.F(:, [1 3]), [r1.F r3.F], 1e-12, ...
  'other channels F');
end

% A single constant channel still errors.
function single_constant_channel_errors()
o = {'Normalisation', 'mean', 'CalcRange', [0.1 10], ...
  'FitRange', [0.2 8]};
assert_error(@() run_dfa(2 * ones(6000, 1), o{:}), ...
  'nbt:dfa:constant');
end

function nonfinite_names_channel()
o = opts();
x = three(6000);
x(100, 3) = NaN;
m = error_msg(@() run_dfa(x, o{:}), ...
  'nbt:dfa:nonFinite');
assert_true(~isempty(strfind(m, 'channel 3')), m);
end

function constant_names_segment()
o = opts();
x = three(6000);
x(3001:6000, 2) = 2;
m = error_msg(@() run_dfa(x, o{:}, ...
  'Segments', [1 3000; 3001 6000]), ...
  'nbt:dfa:constant');
assert_true(~isempty(strfind(m, 'channel 2')) && ...
  ~isempty(strfind(m, 'segment 2')), m);
end

% Variation below about 1e-10 of max(abs(x)) counts as
% constant; 1e-6 does not.
% Exact rule: constant only when every retained
% sample is equal, so a tiny variation is analysed.
function near_constant_analysed()
o = opts();
x = 5 + 1e-12 * noise(6000, 8);
w = 'nbt:dfa:constant';
old = warning('query', w);
restore = onCleanup(@() warning(old.state, w));
warning('error', w);
r = run_dfa(x, o{:});
assert_true(isfinite(r.alpha), 'alpha finite');
end

function small_variation_passes()
o = opts();
r = run_dfa(5 + 1e-6 * noise(6000, 8), o{:});
assert_true(isfinite(r.alpha), 'alpha finite');
end

function huge_sample_range()
o = opts();
x = noise(6000, 9);
x(3000) = 1e300;
assert_error(@() run_dfa(x, o{:}), ...
  'nbt:dfa:range');
end

% Fractional Gaussian noise by the Davies-Harte
% (circulant embedding) method: the autocovariance
% g(k) = (|k+1|^2H - 2|k|^2H + |k-1|^2H)/2 is embedded in
% a circulant of size 2N, whose eigenvalues (the FFT of
% its first row) are non-negative for fGn; complex
% Gaussian weights scaled by sqrt(eigenvalue/2N) and
% transformed back give, in the real part, an exact fGn
% sample of length N with unit variance.
function x = fgn(N, H)
k = (0:N)';
g = 0.5 * (abs(k + 1) .^ (2 * H) - ...
  2 * abs(k) .^ (2 * H) + abs(k - 1) .^ (2 * H));
c = [g; g(end - 1:-1:2)];
M = numel(c);
L = max(real(fft(c)), 0);
z = complex(randn(M, 1), randn(M, 1));
w = fft(sqrt(L / M) .* z);
x = real(w(1:N));
end

% N = 2^14 at 100 Hz, fit 0.2-15 s. Over seeds 1-200 the
% deviation alpha - H had mean +0.006, -0.003, -0.007 and
% SD 0.005, 0.016, 0.021 for H 0.1, 0.5, 0.9; the random
% walk (1.5) mean -0.016, SD 0.028. The tests average
% seeds 1-8, so the SD of the mean is SD/sqrt(8) (0.0075
% at H 0.9, 0.010 for the walk). Each tolerance is the
% bias plus at least 4 such SDs: 0.05 for H 0.1 and 0.5,
% 0.04 for H 0.9 (0.007 + 0.030), 0.06 for the walk
% (0.016 + 0.040). 50 disjoint blocks of 8 other seeds
% (1001-1400) all passed.
function o = long_opts()
o = {'Normalisation', 'subtract', 'CalcRange', ...
  [0.1 20], 'FitRange', [0.2 15]};
end

function fgn_recovers_h()
o = long_opts();
H = [0.1 0.5 0.9];
tol = [0.05 0.05 0.04];
for k = 1:3
  a = zeros(1, 8);
  for seed = 1:8
    randn('state', seed);
    r = run_dfa(fgn(2 ^ 14, H(k)), o{:});
    a(seed) = r.alpha;
  end
  assert_true(abs(mean(a) - H(k)) < tol(k), ...
    sprintf('H %.1f: mean alpha %.4f', H(k), mean(a)));
end
end

function random_walk_alpha()
o = long_opts();
a = zeros(1, 8);
for seed = 1:8
  r = run_dfa(cumsum(noise(2 ^ 14, seed)), o{:});
  a(seed) = r.alpha;
end
assert_true(abs(mean(a) - 1.5) < 0.06, ...
  sprintf('mean alpha %.4f', mean(a)));
end

function input_types_refused()
o = opts();
x = noise(6000, 2);
assert_error(@() run_dfa(x > 0, o{:}), ...
  'nbt:common:nonNumeric');
assert_error(@() run_dfa(complex(x, x), o{:}), ...
  'nbt:common:notReal');
assert_error(@() run_dfa([], o{:}), ...
  'nbt:common:empty');
end

function row_equals_column()
o = opts();
x = noise(6000, 2);
a = run_dfa(x, o{:});
b = run_dfa(x', o{:});
assert_true(isequal(a.alpha, b.alpha) && ...
  isequal(a.F, b.F), 'row and column agree');
end

function alternating_alpha_near_zero()
o = opts();
x = repmat([1; -1], 3000, 1);
r = run_dfa(x, o{:});
assert_true(abs(r.alpha) < 0.1, ...
  sprintf('alpha %.4f', r.alpha));
end

% 201 samples hold one 200-sample 'nbt' window.
function minimum_length_warns()
w = 'nbt:dfa:fewWindows';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('error', w);
id = '';
try
  nbt_dfa(noise(201, 2), 100, 'WindowSizes', ...
    [20 200], 'FitRange', [0.2 2], ...
    'Normalisation', 'subtract');
catch err
  id = err.identifier;
end
assert_true(strcmp(id, w), ['want ' w ', got "' id '"']);
end
