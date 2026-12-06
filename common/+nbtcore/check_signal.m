function X = check_signal(X, fs, name)
% X = nbtcore.check_signal(X, fs, name) checks a signal,
% samples x channels, and its sampling rate fs. A row
% vector becomes a column, single becomes double.
% Errors: nbt:<name>:nonFinite, nbt:common:nonNumeric,
% nbt:common:notReal, nbt:common:not2D,
% nbt:common:empty, nbt:common:badFs.
% Extracted from nbt_dfa, derived from NBT nbt_doDFA.m
% (NBTpublic commit 3d5f8eb).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

if ~isnumeric(X)
  error('nbt:common:nonNumeric', 'X must be numeric');
end
if ~isreal(X)
  error('nbt:common:notReal', 'X must be real');
end
if ndims(X) > 2
  error('nbt:common:not2D', 'X must be 2-D');
end
if isempty(X)
  error('nbt:common:empty', 'X is empty');
end
ok = isnumeric(fs) && isscalar(fs) && isreal(fs) && ...
  isfinite(fs) && fs > 0;
if ~ok
  error('nbt:common:badFs', ['fs must be a positive ' ...
    'finite real scalar']);
end
X = double(X);
if isvector(X)
  X = X(:);
end
if any(~isfinite(X(:)))
  error(['nbt:' name ':nonFinite'], 'X has NaN or Inf');
end
end
