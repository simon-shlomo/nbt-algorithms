function tests = test_gaps()
% Mutation-gap tests for nbt_dfa: the fit intercept and
% its least-squares line, the 10-window edge of
% nbt:dfa:fewWindows, the tooShort edge and option
% validation (shared segment edges, Overlap, FitRange).
% Simulated white noise with a fixed seed.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@intercept_scales_with_signal, ...
  @fit_is_least_squares, @ten_windows_silent, ...
  @nine_windows_warn, @too_short_edge, ...
  @shared_segment_edge, @bad_overlap, ...
  @reversed_fit_range};
end

function x = noise(n)
randn('state', 7);
x = randn(n, 1);
end

function r = run_dfa(x, varargin)
c = silence_few_windows();
r = nbt_dfa(x, 100, varargin{:});
end

% Scaling x by 1024 scales F by 1024 under 'subtract',
% so the intercept moves by log10(1024).
function intercept_scales_with_signal()
x = noise(6000);
o = {'Normalisation', 'subtract', 'CalcRange', ...
  [0.1 10], 'FitRange', [0.2 8]};
a = run_dfa(x, o{:});
b = run_dfa(1024 * x, o{:});
d = b.fit.intercept - a.fit.intercept;
assert_true(abs(d - log10(1024)) < 1e-12, ...
  sprintf('intercept shift %.15g', d));
end

function fit_is_least_squares()
x = noise(6000);
r = run_dfa(x, 'Normalisation', 'subtract', ...
  'CalcRange', [0.1 10], 'FitRange', [0.2 8]);
n = r.fit.windows.samples(:);
rows = ismember(r.windows(:), n);
lf = log10(r.F(rows, 1));
ln = log10(n);
e = lf - (r.fit.intercept + r.alpha * ln);
assert_true(abs(mean(e)) < 1e-10, 'residual mean');
p = polyfit(ln, lf, 1);
assert_true(abs(p(1) - r.alpha) < 1e-10 && ...
  abs(p(2) - r.fit.intercept) < 1e-10, ...
  'polyfit reproduces alpha and intercept');
end

% N = 1000, Overlap 0.5: numel(1:round(n/2):N-n) is 10
% for n = 170 and 9 for n = 190.
function id = few_id(n)
w = 'nbt:dfa:fewWindows';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('error', w);
id = '';
try
  nbt_dfa(noise(1000), 100, 'WindowSizes', [20 n], ...
    'FitRange', [0.2 n / 100], ...
    'Normalisation', 'subtract');
catch err
  id = err.identifier;
end
end

function ten_windows_silent()
c = @(n) numel(1:round(n / 2):1000 - n);
assert_true(c(170) == 10, 'count assumed');
r = run_dfa(noise(1000), 'WindowSizes', [20 170], ...
  'FitRange', [0.2 1.7], 'Normalisation', 'subtract');
assert_true(r.nWindows(end, 1) == 10, 'nWindows 10');
id = few_id(170);
assert_true(isempty(id), ['no warning, got "' id '"']);
end

function nine_windows_warn()
c = @(n) numel(1:round(n / 2):1000 - n);
assert_true(c(190) == 9, 'count assumed');
r = run_dfa(noise(1000), 'WindowSizes', [20 190], ...
  'FitRange', [0.2 1.9], 'Normalisation', 'subtract');
assert_true(r.nWindows(end, 1) == 9, 'nWindows 9');
id = few_id(190);
assert_true(strcmp(id, 'nbt:dfa:fewWindows'), ...
  ['want fewWindows, got "' id '"']);
end

% An 'nbt' window of n takes n+1 samples, so a segment of
% exactly n samples is too short and n+1 holds one window.
function too_short_edge()
o = {'WindowSizes', [20 200], 'FitRange', [0.2 2], ...
  'Normalisation', 'subtract'};
x = noise(200);
assert_error(@() run_dfa(x, o{:}), 'nbt:dfa:tooShort');
r = run_dfa(noise(201), o{:});
assert_true(r.nWindows(end, 1) >= 1, 'one window');
end

function shared_segment_edge()
assert_error(@() run_dfa(noise(400), ...
  'Segments', [1 100; 100 200], 'WindowSizes', ...
  [10 20], 'FitRange', [0.1 0.2], ...
  'Normalisation', 'subtract'), 'nbt:common:badOption');
end

function bad_overlap()
o = {'CalcRange', [0.1 5], 'FitRange', [0.2 4], ...
  'Normalisation', 'subtract'};
x = noise(2000);
assert_error(@() run_dfa(x, o{:}, 'Overlap', 1), ...
  'nbt:common:badOption');
assert_error(@() run_dfa(x, o{:}, 'Overlap', -0.1), ...
  'nbt:common:badOption');
end

function reversed_fit_range()
assert_error(@() run_dfa(noise(2000), 'CalcRange', ...
  [0.1 5], 'FitRange', [20 1], ...
  'Normalisation', 'subtract'), 'nbt:common:badOption');
end
