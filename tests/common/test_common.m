function tests = test_common()
% Unit tests of the shared helpers, the package
% common/+nbtcore/ (GNU Octave 4.0 or newer for package
% folders; tested on 11.3.0):
%   X = nbtcore.check_signal(X, fs, name)
%   seg = nbtcore.segments(N, seg)
%   res = nbtcore.result(fname, fs, settings, values)
%   [slope, icpt] = nbtcore.loglog_fit(x, F, range)
% (see tests/README.md).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@check_orientation_and_class, ...
  @check_non_finite_uses_caller_id, ...
  @check_non_numeric, @check_not_real, ...
  @check_not_2d_and_empty, @check_sampling_rate, ...
  @segments_default_and_given, @segments_bad, ...
  @result_fields, @loglog_equals_polyfit, ...
  @loglog_per_column, @loglog_too_few_points, ...
  @loglog_invalid_fluctuation};
end

% ---- nbtcore.check_signal

% Confirm that row signals become columns and accepted
% numeric classes become double.
function check_orientation_and_class()
v = (1:10)';
y = nbtcore.check_signal(v', 100, 'dfa');
assert_true(isequal(y, v), 'row vector to column');
y = nbtcore.check_signal(v, 100, 'dfa');
assert_true(isequal(y, v), 'column unchanged');
M = [v 2 * v];
y = nbtcore.check_signal(M, 100, 'dfa');
assert_true(isequal(y, M), 'samples x channels kept');
y = nbtcore.check_signal(single(M), 100, 'dfa');
assert_true(isa(y, 'double') && isequal(y, M), ...
  'single cast to double');
end

% Report NaN and Inf using the calling algorithm's error
% identifier.
function check_non_finite_uses_caller_id()
v = (1:10)';
v(3) = NaN;
assert_error(@() nbtcore.check_signal(v, 100, 'dfa'), ...
  'nbt:dfa:nonFinite');
v(3) = -Inf;
assert_error(@() nbtcore.check_signal(v, 100, 'psd'), ...
  'nbt:psd:nonFinite');
end

% Reject nonnumeric values as input signals.
function check_non_numeric()
id = 'nbt:common:nonNumeric';
bad = {'abcdef', {1, 2}, struct('a', 1), true(5, 1)};
for k = 1:numel(bad)
  x = bad{k};
  assert_error(@() nbtcore.check_signal(x, 100, 'dfa'), id);
end
end

% Reject complex input for real-signal algorithms.
function check_not_real()
x = (1:10)' + 1i;
assert_error(@() nbtcore.check_signal(x, 100, 'dfa'), ...
  'nbt:common:notReal');
end

% Reject empty inputs and arrays with more than two
% dimensions.
function check_not_2d_and_empty()
assert_error(@() nbtcore.check_signal(ones(4, 3, 2), ...
  100, 'dfa'), 'nbt:common:not2D');
assert_error(@() nbtcore.check_signal([], 100, 'dfa'), ...
  'nbt:common:empty');
end

% Accept finite positive scalar rates and reject invalid
% rate types or values.
function check_sampling_rate()
v = (1:10)';
bad = {0, -100, NaN, Inf, [100 100], '100', 1i};
for k = 1:numel(bad)
  fs = bad{k};
  assert_error(@() nbtcore.check_signal(v, fs, 'dfa'), ...
    'nbt:common:badFs');
end
end

% ---- nbtcore.segments

% Use the full recording by default and preserve explicit
% valid segment bounds.
function segments_default_and_given()
assert_true(isequal(nbtcore.segments(100, []), [1 100]), ...
  'empty means the whole signal');
s = [1 40; 61 100];
assert_true(isequal(nbtcore.segments(100, s), s), ...
  'valid segments returned');
end

% Reject invalid, overlapping, or unordered inclusive
% segment ranges.
function segments_bad()
id = 'nbt:common:badOption';
bad = {[0 10], [1 101], [50 40], [1.5 10], ...
  [1 50; 40 100], [1 10 20], [60 100; 1 40], ...
  cat(3, [1 40], [60 100]), [1 10 + 1i]};
for k = 1:numel(bad)
  s = bad{k};
  assert_error(@() nbtcore.segments(100, s), id);
end
end

% ---- nbtcore.result

% Return the standard result metadata alongside
% caller-supplied values.
function result_fields()
s = struct('FitRange', [1 10], 'Windows', 'nbt');
v = struct('alpha', [0.5 0.7], 'F', ones(4, 2));
r = nbtcore.result('nbt_dfa', 250, s, v);
assert_true(isequal(r.alpha, v.alpha), 'value alpha');
assert_true(isequal(r.F, v.F), 'value F');
assert_true(isequal(r.settings, s), 'settings');
assert_true(r.fs == 250, 'fs');
assert_true(strcmp(r.function, 'nbt_dfa'), 'function');
ok = ischar(r.version) && ~isempty(regexp(r.version, ...
  '^\d+\.\d+\.\d+', 'once'));
assert_true(ok, 'version is semantic');
end

% ---- nbtcore.loglog_fit

function [x, F] = curve()
x = round(logspace(1, 3, 20))';
F = 3 * x .^ 0.7 .* (1 + 0.05 * sin(x));
end

% Match the fitted log-log slope from MATLAB's polynomial
% fit.
function loglog_equals_polyfit()
[x, F] = curve();
rg = [20 500];
[b, c] = nbtcore.loglog_fit(x, F, rg);
in = x >= rg(1) & x <= rg(2);
p = polyfit(log10(x(in)), log10(F(in)), 1);
assert_rel(b, p(1), 1e-12, 'slope');
assert_rel(c, p(2), 1e-12, 'intercept');
end

% Fit slopes independently in each channel column.
function loglog_per_column()
[x, F] = curve();
G = [F, 2 * F .^ 1.5];
rg = [10 1000];
b = nbtcore.loglog_fit(x, G, rg);
assert_true(isequal(size(b), [1 2]), 'one per column');
for k = 1:2
  p = polyfit(log10(x), log10(G(:, k)), 1);
  assert_rel(b(k), p(1), 1e-12, 'column slope');
end
end

% Reject fewer than two distinct scales.
function loglog_too_few_points()
[x, F] = curve();
assert_error(@() nbtcore.loglog_fit(x, F, [11 12]), ...
  'nbt:common:fitRange');
end

% Reject nonpositive or nonfinite fluctuations in the fit.
function loglog_invalid_fluctuation()
x = [4; 8; 16];
F = [1; 2; 0];
assert_rel(nbtcore.loglog_fit(x, F, [4 8]), ...
  1, 1e-12, 'zero outside the fit range');
assert_error(@() nbtcore.loglog_fit(x, F, [4 16]), ...
  'nbt:common:badFluctuation');
F(3) = Inf;
assert_error(@() nbtcore.loglog_fit(x, F, [4 16]), ...
  'nbt:common:badFluctuation');
end
