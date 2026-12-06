% DFA_EXAMPLE  Detrended fluctuation analysis on simulated
% signals with known exponents.
%
% Run from the library root:
%   addpath(pwd); run('examples/dfa_example.m')
% Three signals, 600 s at 250 Hz, fixed seed:
%   white noise, expected alpha 0.5;
%   a random walk (integrated white noise), expected 1.5;
%   the 8-13 Hz amplitude envelope of white noise,
%   about 0.5, slightly higher because of the band-pass
%   filter (its correlations below ~2 s raise it).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

nbt_setup();

% A fixed seed makes the output reproducible.
randn('state', 42);
fs = 250;
x = randn(600 * fs, 1);
fitr = [1 20];
calcr = [0.1 110];

% Raw noise has mean near zero, so subtract the mean.
r = nbt_dfa(x, fs, 'FitRange', fitr, ...
  'CalcRange', calcr, 'Normalisation', 'subtract');
fprintf(['white noise:      alpha = %.3f ' ...
  '(expected 0.5)\n'], r.alpha);

r = nbt_dfa(cumsum(x), fs, 'FitRange', fitr, ...
  'CalcRange', calcr, 'Normalisation', 'subtract');
fprintf(['random walk:      alpha = %.3f ' ...
  '(expected 1.5)\n'], r.alpha);

% The envelope is positive, so NBT's default 'mean'
% normalisation applies; the 0.25 s filter sets the
% shortest meaningful scale, well below FitRange(1).
[A, ~, b] = nbt_amplitude_envelope(x, fs, [8 13], 0.25);

% Drop the filter's start-up transient, the first
% numel(b) - 1 samples (envelope/README.md).
A = A(numel(b):end);
r = nbt_dfa(A, fs, 'FitRange', fitr, 'CalcRange', calcr);
fprintf(['8-13 Hz envelope: alpha = %.3f ' ...
  '(about 0.5, slightly higher because of the ' ...
  'band-pass filter)\n'], ...
  r.alpha);
