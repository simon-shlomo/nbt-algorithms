function tests = test_nbt_boundaries()
% Range ends against the vendored nbt_doDFA (NBTpublic
% 3d5f8eb): NBT compares window sizes with the range ends
% in samples (n >= a*fs), so a decimal end whose product
% rounds above a whole number excludes that window. The
% signal is the simulated white-noise fixture plus a
% positive offset, so the default 'mean' normalisation
% applies.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@fit_boundary_equals_nbt, ...
  @calc_boundary_equals_nbt, ...
  @boundary_sweep_equals_nbt};
end

function x = white_offset(n)
x = read_f64('white.f64');
x = 3 + x(1:n);
end

function check_equal(x, fs, fitr, calcr, what)
addpath(fullfile(tests_root(), 'reference'));
g = nbt_golden_dfa(x, fs, fitr, calcr);
r = nbt_dfa(x, fs, 'FitRange', fitr, 'CalcRange', calcr);
assert_true(isequal(r.windows, g.windows), ...
  [what ': windows equal NBT']);
assert_rel(r.F, g.F, 1e-12, [what ': F']);
assert_rel(r.alpha, g.alpha, 1e-12, [what ': alpha']);
end

% Boundary case: 0.07 * 100 is just above 7.
function fit_boundary_equals_nbt()
check_equal(white_offset(120000), 100, [0.07 1], ...
  [0.03 2], 'fs 100, FitRange [0.07 1]');
end

% Boundary case: CalcRange [0.07 8].
function calc_boundary_equals_nbt()
check_equal(white_offset(120000), 100, [0.1 5], ...
  [0.07 8], 'fs 100, CalcRange [0.07 8]');
end

% Sampling rates and two-decimal range ends, first as
% FitRange, then as the lower CalcRange end.
function boundary_sweep_equals_nbt()
x = white_offset(6000);
rates = [100 128 250 256 500 1000];
ends = [0.03 0.07; 0.07 0.29; 0.11 0.57; ...
  0.14 0.58; 0.29 0.83];
for fs = rates
  for k = 1:size(ends, 1)
    range = ends(k, :);
    what = sprintf('fs %d, range [%g %g]', fs, range);
    check_equal(x, fs, range, [0.02 1.5], ...
      ['FitRange, ' what]);
    check_equal(x, fs, [0.5 1], [range(1) 1.5], ...
      ['CalcRange, ' what]);
  end
end
end
