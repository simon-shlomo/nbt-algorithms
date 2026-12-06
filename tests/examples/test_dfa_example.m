function tests = test_dfa_example()
% examples/dfa_example.m runs and prints the exponents
% DFA theory gives for its simulated signals: 0.5 for
% white noise, 1.5 for a random walk, and about 0.5 for
% the envelope of white noise (a small upward bias from
% the filter's correlations at short scales).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@example_prints_expected_exponents};
end

function example_prints_expected_exponents()
root = fileparts(tests_root());
old = path();
here = pwd();
cleanup = onCleanup(@() restore(old, here));
cd(root);
addpath(pwd);
out = evalc('run(''examples/dfa_example.m'')');
a = parse(out, 'white noise');
assert_true(abs(a - 0.5) <= 0.05, ...
  sprintf('white noise alpha %.3f', a));
a = parse(out, 'random walk');
assert_true(abs(a - 1.5) <= 0.05, ...
  sprintf('random walk alpha %.3f', a));
a = parse(out, 'envelope');
assert_true(abs(a - 0.5) <= 0.1, ...
  sprintf('envelope alpha %.3f', a));
end

function a = parse(out, label)
L = strsplit(out, sprintf('\n'));
hit = L(~cellfun(@isempty, strfind(L, label)));
assert_true(numel(hit) == 1, ['one line for ' label]);
tok = regexp(hit{1}, 'alpha = ([0-9.]+)', ...
  'tokens', 'once');
assert_true(~isempty(tok), ['alpha for ' label]);
a = str2double(tok{1});
end

function restore(p, d)
path(p);
cd(d);
end
