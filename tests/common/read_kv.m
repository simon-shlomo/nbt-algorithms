function s = read_kv(rel)
% Read a 'name: v1 v2 ...' file (relative to tests/) into
% a struct of row vectors.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

f = fullfile(tests_root(), rel);
fid = fopen(f, 'r');
if fid < 0
  error('nbt:tests:noFixture', 'missing %s', f);
end
s = struct();
line = fgetl(fid);
while ischar(line)
  k = strfind(line, ':');
  if ~isempty(k)
    key = strtrim(line(1:k(1) - 1));

    % a valid field name in MATLAB and Octave alike
    key = regexprep(key, '[^A-Za-z0-9_]', '_');
    s.(key) = sscanf(line(k(1) + 1:end), '%f')';
  end
  line = fgetl(fid);
end
fclose(fid);
end
