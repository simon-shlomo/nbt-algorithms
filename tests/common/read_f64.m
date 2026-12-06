function x = read_f64(name)
% Read a fixture signal (little-endian float64, one
% column) from tests/fixtures/.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

f = fullfile(tests_root(), 'fixtures', name);
fid = fopen(f, 'r', 'ieee-le');
if fid < 0
  error('nbt:tests:noFixture', 'missing %s', f);
end
x = fread(fid, Inf, 'double');
fclose(fid);
end
