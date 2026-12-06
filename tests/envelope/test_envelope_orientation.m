function tests = test_envelope_orientation()
% nbt_fir_bandpass orientation:
% input that looks like channels x samples warns, as
% the original did.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@fir_channels_by_samples_warns, ...
  @fir_samples_by_channels_silent};
end

% The original warned 'Filter_fir:Dimension' when the
% input has more columns than rows
% (reference/nbt_filter_fir.m:89-91).
function fir_channels_by_samples_warns()
randn('state', 4);
X = randn(64, 1800);
w = 'nbt:fir:orientation';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('error', w);
s = silence_fir();
id = '';
try
  nbt_fir_bandpass(X, 250, [8 13], 0.25);
catch err
  id = err.identifier;
end
assert_true(strcmp(id, w), ['want ' w ', got "' id '"']);
end

function fir_samples_by_channels_silent()
randn('state', 4);
X = randn(1800, 64);
w = 'nbt:fir:orientation';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('error', w);
s = silence_fir();
id = '';
try
  nbt_fir_bandpass(X, 250, [8 13], 0.25);
catch err
  id = err.identifier;
end
assert_true(isempty(id), ['no warning, got "' id '"']);
end
