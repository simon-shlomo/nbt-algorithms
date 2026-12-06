function c = env_case(k)
% ENV_CASE  Case k of the stored filter and envelope
% reference: c.fs, c.band, c.duration, c.b (taps, row),
% c.x, c.y, c.a (samples x channels).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

idx = read_kv(fullfile('reference', 'envelope', ...
  'cases.txt'));
v = idx.(sprintf('case%d', k));
c.fs = v(1);
c.band = v(2:3);
c.duration = v(4);
nch = v(5);
n = v(6);
nb = v(7);
d = env_f64(sprintf('case%d.f64', k));
assert_true(numel(d) == nb + 3 * n * nch, ...
  sprintf('case%d.f64 length', k));
c.b = d(1:nb)';
m = n * nch;
c.x = reshape(d(nb + (1:m)), n, nch);
c.y = reshape(d(nb + m + (1:m)), n, nch);
c.a = reshape(d(nb + 2 * m + (1:m)), n, nch);
end
