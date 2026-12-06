function tests = test_calc_range()
% CalcRange must cover FitRange on the window grid that is
% actually reached, as nbt_doDFA checks (NBTpublic
% 3d5f8eb, Scaling_DFA:WrongCalcInterval). The signal is
% the simulated white-noise fixture plus an offset.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@upper_end_short_errors_as_nbt, ...
  @covering_grid_passes_as_nbt, ...
  @lower_end_short_errors_as_nbt};
end

function x = white_offset()
x = 3 + read_f64('white.f64');
end

function g = golden(x, fs, fitr, calcr)
addpath(fullfile(tests_root(), 'reference'));
g = nbt_golden_dfa(x, fs, fitr, calcr);
end

% fs 100, CalcRange [0.1 20]: the grid ends at 1887
% samples (18.87 s), short of FitRange(2) = 20 s.
function upper_end_short_errors_as_nbt()
x = white_offset();
assert_error(@() golden(x, 100, [1 20], [0.1 20]), ...
  'Scaling_DFA:WrongCalcInterval');
assert_error(@() nbt_dfa(x, 100, 'FitRange', [1 20], ...
  'CalcRange', [0.1 20]), 'nbt:dfa:calcRange');
try
  nbt_dfa(x, 100, 'FitRange', [1 20], ...
    'CalcRange', [0.1 20]);
catch err
  assert_true(~isempty(strfind(err.message, ...
    sprintf('%g', 1887 / 100))), ...
    'message names the largest window in seconds');
end
end

% fs 100, CalcRange [0.1 30]: the grid runs from 10 to
% 2395 samples, covering FitRange [1 10].
function covering_grid_passes_as_nbt()
x = white_offset();
g = golden(x, 100, [1 10], [0.1 30]);
r = nbt_dfa(x, 100, 'FitRange', [1 10], ...
  'CalcRange', [0.1 30]);
assert_true(isequal(r.windows, g.windows), ...
  'windows equal NBT');
assert_rel(r.alpha, g.alpha, 1e-12, 'alpha');
end

% fs 100, CalcRange [0.15 10]: the grid starts at 16
% samples (0.16 s), above FitRange(1) = 0.15 s.
function lower_end_short_errors_as_nbt()
x = white_offset();
assert_error(@() golden(x, 100, [0.15 5], ...
  [0.15 10]), 'Scaling_DFA:WrongCalcInterval');
assert_error(@() nbt_dfa(x, 100, 'FitRange', ...
  [0.15 5], 'CalcRange', [0.15 10]), ...
  'nbt:dfa:calcRange');
end
