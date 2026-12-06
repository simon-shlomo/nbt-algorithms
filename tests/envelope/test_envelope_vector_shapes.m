function tests = test_envelope_vector_shapes()
% The orientation warning of
% nbt_fir_bandpass: a row vector is one channel (no
% warning); only more columns than rows warns, so a
% square input is silent and N x (N + 1) warns.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@row_vector_silent, @square_silent, ...
  @one_more_column_warns};
end

% The orientation warning id raised for X, or ''.
function id = orientation_id(X)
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
end

function row_vector_silent()
randn('state', 5);
id = orientation_id(randn(1, 2000));
assert_true(isempty(id), ['row vector: no warning, ' ...
  'got "' id '"']);
end

function square_silent()
randn('state', 6);
id = orientation_id(randn(300, 300));
assert_true(isempty(id), ['300 x 300: no warning, ' ...
  'got "' id '"']);
end

function one_more_column_warns()
randn('state', 7);
id = orientation_id(randn(300, 301));
w = 'nbt:fir:orientation';
assert_true(strcmp(id, w), ['300 x 301: want ' w ...
  ', got "' id '"']);
end
