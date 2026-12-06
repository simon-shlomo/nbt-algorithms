function tests = test_dfa_range_types()
% Single-typed CalcRange and FitRange
% behave as double; a channel is constant only when its
% retained samples are exactly equal; the outputs and
% warning of a constant channel; string option names;
% the 'crosci' step for a non-whole percent; the
% constant check respects Segments.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@single_fit_range_upper_end, ...
  @single_calc_range_start, ...
  @single_fit_range_sizes, ...
  @offset_not_constant_one_channel, ...
  @offset_not_constant_among_others, ...
  @constant_channel_outputs, ...
  @constant_warning_lists_channels, ...
  @string_option_names, ...
  @crosci_non_whole_percent, ...
  @constant_outside_segments_not_constant, ...
  @constant_inside_segments_constant};
end

function x = white(n)
x = read_f64('white.f64');
x = x(1:n);
end

function x = white_offset(n)
x = 3 + white(n);
end

% CalcRange [0.1 0.6] reaches 0.6 s, so a single
% FitRange ending at 0.6 is covered.
function single_fit_range_upper_end()
c = silence_few_windows();
x = white_offset(6000);
rd = nbt_dfa(x, 100, 'CalcRange', [0.1 0.6], ...
  'FitRange', [0.2 0.6]);
rs = nbt_dfa(x, 100, 'CalcRange', [0.1 0.6], ...
  'FitRange', single([0.2 0.6]));
assert_true(isequal(rs.windows, rd.windows), ...
  'windows as double');
assert_rel(rs.alpha, rd.alpha, 1e-12, 'alpha as double');
end

function single_calc_range_start()
c = silence_few_windows();
x = white_offset(6000);
rd = nbt_dfa(x, 100, 'CalcRange', [0.1 6], ...
  'FitRange', [0.2 4]);
rs = nbt_dfa(x, 100, 'CalcRange', single([0.1 6]), ...
  'FitRange', [0.2 4]);
assert_true(rd.windows(1) == 10, 'double starts at 10');
assert_true(isequal(rs.windows, rd.windows), ...
  ['single CalcRange windows ' mat2str(rs.windows(:)')]);
end

function single_fit_range_sizes()
c = silence_few_windows();
x = white_offset(6000);
o = {'CalcRange', [0.05 2]};
rd = nbt_dfa(x, 100, o{:}, 'FitRange', [0.07 1]);
rs = nbt_dfa(x, 100, o{:}, 'FitRange', single([0.07 1]));
a = rs.fit.windows.samples(:)';
b = rd.fit.windows.samples(:)';
assert_true(isequal(a, b), ['single fits ' ...
  mat2str(a) ', double ' mat2str(b)]);
end

function o = sub_opts()
o = {'Normalisation', 'subtract', 'WindowSizes', ...
  [10 20 50 100], 'FitRange', [0.1 1]};
end

% A huge offset with real variation is not constant.
function offset_not_constant_one_channel()
c = silence_few_windows();
z = 3 * white(6000);
o = sub_opts();
r0 = nbt_dfa(z, 100, o{:});
r = nbt_dfa(1.8e12 + z, 100, o{:});
assert_true(isfinite(r.alpha), 'alpha finite');
assert_true(abs(r.alpha - r0.alpha) < 1e-4, ...
  sprintf('alpha %.6f, without offset %.6f', ...
  r.alpha, r0.alpha));
end

function offset_not_constant_among_others()
c = silence_few_windows();
z = 3 * white(6000);
o = sub_opts();
r0 = nbt_dfa(z, 100, o{:});
w = 'nbt:dfa:constant';
old = warning('query', w);
restore = onCleanup(@() warning(old.state, w));
warning('off', w);
lastwarn('');
r = nbt_dfa([z + 1, 1.8e12 + z], 100, o{:});
[~, id] = lastwarn();
assert_true(~strcmp(id, w), 'no constant warning');
assert_true(isfinite(r.alpha(2)), 'alpha finite');
assert_true(abs(r.alpha(2) - r0.alpha) < 1e-4, ...
  sprintf('alpha %.6f, without offset %.6f', ...
  r.alpha(2), r0.alpha));
end

% Runs X with nbt:dfa:constant off; the warning message.
function [r, msg] = run_quiet(X, o)
c = silence_few_windows();
w = 'nbt:dfa:constant';
old = warning('query', w);
restore = onCleanup(@() warning(old.state, w));
warning('off', w);
lastwarn('');
r = nbt_dfa(X, 100, o{:});
[msg, id] = lastwarn();
if ~strcmp(id, w)
  msg = '';
end
end

function constant_channel_outputs()
x = white_offset(6000);
[r, msg] = run_quiet([x, 5 * ones(6000, 1)], sub_opts());
assert_true(~isempty(msg), 'constant warning');
assert_true(all(isnan(r.nWindows(:, 2))), ...
  'nWindows NaN for the constant channel');
assert_true(isnan(r.fit.intercept(2)), ...
  'fit.intercept NaN for the constant channel');
assert_true(all(isfinite(r.nWindows(:, 1))), ...
  'nWindows finite for the other');
assert_true(isfinite(r.fit.intercept(1)), ...
  'fit.intercept finite for the other');
end

function constant_warning_lists_channels()
x = white_offset(6000);
k = ones(6000, 1);
[~, msg] = run_quiet([k, x, 2 * k], sub_opts());
assert_true(~isempty(strfind(msg, 'channels 1, 3')), ...
  ['want "channels 1, 3" in "' msg '"']);
end

% String option names (what double quotes give in
% MATLAB; test_style bans the literal). Skipped where
% string() does not exist: GNU Octave, whose double
% quotes give char, already covered.
function string_option_names()
if ~exist('string')
  return
end
c = silence_few_windows();
x = white_offset(6000);
rs = nbt_dfa(x, 100, string('WindowSizes'), ...
  [10 20 50 100], string('FitRange'), [0.1 1]);
rc = nbt_dfa(x, 100, 'WindowSizes', [10 20 50 100], ...
  'FitRange', [0.1 1]);
assert_rel(rs.alpha, rc.alpha, 1e-12, 'alpha as char');
end

% Documented: a non-whole percent steps by
% floor(n * (1 - Overlap)) in floating point. At 0.925
% and n 27 that is 2 (the rounded percent, 93, would
% give 1).
function crosci_non_whole_percent()
c = silence_few_windows();
x = white_offset(6000);
ov = 0.925;
sizes = [27 40 100];
r = nbt_dfa(x, 100, 'Windows', 'crosci', ...
  'Normalisation', 'subtract', 'WindowSizes', sizes, ...
  'FitRange', [0.27 1], 'Overlap', ov);
want = zeros(size(sizes));
for i = 1:numel(sizes)
  n = sizes(i);
  step = max(1, floor(n * (1 - ov)));
  want(i) = numel(1:step:6000 - n);
end
assert_true(want(1) == numel(1:2:5973), 'oracle n 27');
assert_true(isequal(r.nWindows(:)', want), ...
  sprintf('windows %s, want %s', ...
  mat2str(r.nWindows(:)'), mat2str(want)));
end

function constant_outside_segments_not_constant()
x = white_offset(6000);
y = x;
y(3001:end) = 7;
o = [sub_opts(), {'Segments', [1 3000]}];
[r, msg] = run_quiet([x, y], o);
assert_true(isempty(msg), ['no constant warning, ' ...
  'got "' msg '"']);
assert_true(all(isfinite(r.alpha)), 'alpha finite');
end

function constant_inside_segments_constant()
x = white_offset(6000);
y = x;
y(1:3000) = 7;
o = [sub_opts(), {'Segments', [1 3000]}];
[r, msg] = run_quiet([x, y], o);
assert_true(~isempty(msg), 'constant warning');
assert_true(isnan(r.alpha(2)), 'alpha NaN');
assert_true(isfinite(r.alpha(1)), 'other alpha finite');
end
