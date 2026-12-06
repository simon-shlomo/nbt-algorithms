function tests = test_study_outputs()
% The outputs a study reports: the windows used in the
% fit, the intercept, the range actually fitted and the
% number of windows averaged per scale, each checked
% against an independent computation. Simulated
% white-noise fixture plus an offset.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@fit_windows_and_range, ...
  @intercept_and_alpha_by_polyfit, ...
  @n_windows_continuous, @n_windows_segments};
end

function x = white_offset(n)
x = read_f64('white.f64');
x = 3 + x(1:n);
end

% Fit windows are res.windows inside FitRange*fs,
% inclusive; FitRange stays as requested.
function fit_windows_and_range()
fs = 100;
fitr = [0.5 10];
r = nbt_dfa(white_offset(60000), fs, 'FitRange', ...
  fitr, 'CalcRange', [0.1 30]);
w = r.windows(:);
in = w >= fitr(1) * fs & w <= fitr(2) * fs;
want = w(in);
assert_true(isequal(r.fit.windows.samples, want), ...
  'fit.windows.samples');
assert_rel(r.fit.windows.seconds, want / fs, ...
  1e-15, 'fit.windows.seconds');
assert_rel(r.fit.range, [want(1) want(end)] / fs, ...
  1e-15, 'fit.range');
assert_true(isequal(r.settings.FitRange, fitr), ...
  'settings.FitRange as requested');
end

% log10 F = intercept + alpha * log10 n, per channel.
function intercept_and_alpha_by_polyfit()
fs = 100;
fitr = [0.5 10];
x = white_offset(60000);
x = [x, 2 + 0.5 * cumsum(x - 3) / 100 + 40];
r = nbt_dfa(x, fs, 'FitRange', fitr, ...
  'CalcRange', [0.1 30]);
w = r.windows(:);
in = w >= fitr(1) * fs & w <= fitr(2) * fs;
assert_true(isequal(size(r.fit.intercept), [1 2]), ...
  'intercept is 1 x channels');
for c = 1:2
  p = polyfit(log10(w(in)), log10(r.F(in, c)), 1);
  assert_rel(r.alpha(c), p(1), 1e-10, 'alpha');
  assert_rel(r.fit.intercept(c), p(2), 1e-10, ...
    'intercept');
end
end

% Default 'nbt' windows, Overlap 0.5, one segment of N
% samples: numel(1:step:N-n) windows per size n.
function n_windows_continuous()
N = 6000;
x = white_offset(N);
r = nbt_dfa([x, x + 1], 100, 'FitRange', [0.5 10], ...
  'CalcRange', [0.1 30]);
w = r.windows(:);
want = zeros(numel(w), 1);
for k = 1:numel(w)
  step = max(1, round(w(k) * 0.5));
  want(k) = numel(1:step:N - w(k));
end
assert_true(isequal(r.nWindows, [want want]), ...
  'nWindows, windows x channels');
end

% With Segments: the sum over segments of
% numel(1:step:L_j-n).
function n_windows_segments()
x = white_offset(6000);
seg = [1 1500; 2001 4000; 4301 6000];
L = seg(:, 2) - seg(:, 1) + 1;
sizes = [10 20 40 80 160 320];
r = nbt_dfa(x, 100, 'Segments', seg, ...
  'WindowSizes', sizes, 'FitRange', [0.1 3.2], ...
  'Overlap', 0.3);
want = zeros(numel(sizes), 1);
for k = 1:numel(sizes)
  n = sizes(k);
  step = max(1, round(n * 0.7));
  for j = 1:numel(L)
    want(k) = want(k) + numel(1:step:L(j) - n);
  end
end
assert_true(isequal(r.nWindows, want), ...
  'nWindows with Segments');
end
