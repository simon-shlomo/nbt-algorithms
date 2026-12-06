function tests = test_scale_safety()
% alpha does not depend on the signal's scale, down to
% 1e-300 and up to 1e300 ('mean') or 1e305 ('subtract'),
% where an overflow may instead be refused with
% nbt:dfa:range. A constant signal is still refused.
% Simulated fixtures (envelope and white noise).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@mean_tiny_and_huge_scales, ...
  @subtract_near_overflow, @constant_still_refused};
end

function a = alpha_of(x, varargin)
a = nbt_dfa(x, 100, 'FitRange', [0.5 10], ...
  'CalcRange', [0.1 30], varargin{:}).alpha;
end

function mean_tiny_and_huge_scales()
x = read_f64('envelope.f64');
a = alpha_of(x);
assert_rel(alpha_of(x * 1e-300), a, 1e-10, ...
  'alpha at 1e-300');
assert_rel(alpha_of(x * 1e300), a, 1e-10, ...
  'alpha at 1e300');
end

% Either the same alpha or nbt:dfa:range, never another
% error.
function subtract_near_overflow()
x = read_f64('white.f64');
x = x(1:36000);
a = alpha_of(x, 'Normalisation', 'subtract');
try
  b = alpha_of(x * 1e305, 'Normalisation', 'subtract');
catch err
  assert_true(strcmp(err.identifier, 'nbt:dfa:range'), ...
    ['want nbt:dfa:range, got ' err.identifier]);
  return
end
assert_rel(b, a, 1e-10, 'alpha at 1e305, subtract');
end

% As in test_dfa, under 'subtract'.
function constant_still_refused()
x = 5 * ones(36000, 1);
s = {'Normalisation', 'subtract'};
assert_error(@() alpha_of(x, s{:}), 'nbt:dfa:constant');
assert_error(@() alpha_of(x * 1e300, s{:}), ...
  'nbt:dfa:constant');
assert_error(@() alpha_of(x * 1e-300, s{:}), ...
  'nbt:dfa:constant');
end
