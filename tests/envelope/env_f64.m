function x = env_f64(name)
% ENV_F64  Read a little-endian float64 file of the stored
% envelope reference, tests/reference/envelope/<name>
% (written by tests/reference/make_envelope_reference.py).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

f = fullfile(tests_root(), 'reference', 'envelope', name);
fid = fopen(f, 'r', 'ieee-le');
if fid < 0
  error('nbt:tests:noFixture', 'missing %s', f);
end
x = fread(fid, Inf, 'double');
fclose(fid);
end
