function tests = test_dfa_edge_cases()
% Edge cases:
% fit.range for unsorted
% window sizes, the 'crosci' step at Overlap 0.8 and 0.9,
% a single-typed FitRange, a flat channel among others,
% NBT's duplicate grid sizes (pinned), and the option
% name in the unknown-option message.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@fit_range_unsorted_sizes, ...
  @crosci_step_overlap_08, @crosci_step_overlap_09, ...
  @single_fit_range, @flat_channel_nan, ...
  @duplicate_grid_sizes_pinned, ...
  @unknown_option_named};
end

function x = white_offset(n)
x = read_f64('white.f64');
x = 3 + x(1:n);
end

% fit.range is [min max] of the fitted sizes (seconds).
function fit_range_unsorted_sizes()
c = silence_few_windows();
r = nbt_dfa(white_offset(6000), 100, 'WindowSizes', ...
  [50 10 100 20], 'FitRange', [0.1 1]);
assert_rel(r.fit.range, [0.1 1], 1e-12, 'fit.range');
s = r.fit.windows.seconds;
assert_rel(r.fit.range, [min(s) max(s)], 1e-12, ...
  'fit.range equals the fitted extremes');
end

% The definition in integer arithmetic: the overlap in
% percent, step floor(n * (100 - p) / 100), at least 1.
function k = crosci_count(N, n, overlap)
p = round(100 * overlap);
step = max(1, floor(n * (100 - p) / 100));
k = numel(1:step:N - n);
end

function check_crosci(overlap)
c = silence_few_windows();
x = white_offset(6000);
sizes = [10 20 30 50 100];
r = nbt_dfa(x, 100, 'Windows', 'crosci', ...
  'Normalisation', 'subtract', 'WindowSizes', sizes, ...
  'FitRange', [0.1 1], 'Overlap', overlap);
want = arrayfun(@(n) crosci_count(6000, n, overlap), ...
  sizes);
assert_true(isequal(r.nWindows(:)', want), ...
  sprintf('Overlap %.1f: windows %s, want %s', overlap, ...
  mat2str(r.nWindows(:)'), mat2str(want)));
end

function crosci_step_overlap_08()
assert_true(crosci_count(6000, 10, 0.8) == 2995, ...
  'oracle: N 6000, n 10, Overlap 0.8 gives 2995');
check_crosci(0.8);
end

function crosci_step_overlap_09()
check_crosci(0.9);
end

function single_fit_range()
c = silence_few_windows();
x = white_offset(6000);
sizes = [10 20 50 100];
rd = nbt_dfa(x, 100, 'WindowSizes', sizes, ...
  'FitRange', [0.1 1]);
rs = nbt_dfa(x, 100, 'WindowSizes', sizes, ...
  'FitRange', single([0.1 1]));
assert_true(isequal(rs.fit.windows.samples(:)', sizes), ...
  ['single FitRange fits ' ...
  mat2str(rs.fit.windows.samples(:)')]);
assert_rel(rs.alpha, rd.alpha, 1e-12, 'alpha as double');
end

% A flat channel gives NaN and nbt:dfa:constant as a
% warning; the others equal single-channel calls.
function flat_channel_nan()
c = silence_few_windows();
x = white_offset(6000);
X = [x, zeros(6000, 1), x + 1];
o = {'Normalisation', 'subtract', 'WindowSizes', ...
  [10 20 50 100], 'FitRange', [0.1 1]};
w = 'nbt:dfa:constant';
old = warning('query', w);
restore = onCleanup(@() warning(old.state, w));
warning('off', w);
lastwarn('');
r = nbt_dfa(X, 100, o{:});
[~, id] = lastwarn();
assert_true(strcmp(id, w), ['want warning ' w ', got "' ...
  id '"']);
assert_true(isnan(r.alpha(2)), 'flat channel alpha NaN');
assert_true(all(isnan(r.F(:, 2))), 'flat channel F NaN');
r1 = nbt_dfa(x, 100, o{:});
r3 = nbt_dfa(x + 1, 100, o{:});
assert_rel(r.alpha([1 3]), [r1.alpha r3.alpha], 1e-12, ...
  'other channels alpha');
assert_rel(r.F(:, [1 3]), [r1.F r3.F], 1e-12, ...
  'other channels F');
end

% NBT's log grid repeats sizes at small CalcRange (here
% 2 and 3 samples come out more than once); the repeats
% count twice in the fit, as in NBT. Kept deliberately.
function duplicate_grid_sizes_pinned()
c = silence_few_windows();
addpath(fullfile(tests_root(), 'reference'));
x = white_offset(6000);
g = nbt_golden_dfa(x, 100, [0.03 0.5], [0.02 1.5]);
r = nbt_dfa(x, 100, 'CalcRange', [0.02 1.5], ...
  'FitRange', [0.03 0.5]);
assert_true(numel(unique(r.windows)) < numel(r.windows), ...
  'the grid has repeated sizes');
assert_true(isequal(r.windows(:), g.windows(:)), ...
  'windows equal NBT, repeats kept');
assert_rel(r.alpha, g.alpha, 1e-12, 'alpha equals NBT');
assert_true(abs(r.alpha - 0.5348) < 5e-5, ...
  sprintf('alpha %.6f, NBT 0.5348', r.alpha));
end

function unknown_option_named()
x = white_offset(6000);
msg = '';
id = '';
try
  nbt_dfa(x, 100, 'WindowSizes', [10 20 50 100], ...
    'FitRange', [0.1 1], 'Normalization', 'subtract');
catch err
  msg = err.message;
  id = err.identifier;
end
assert_true(strcmp(id, 'nbt:common:badOption'), ...
  ['want nbt:common:badOption, got "' id '"']);
assert_true(~isempty(strfind(msg, 'Normalization')), ...
  ['message names the option: "' msg '"']);
end
