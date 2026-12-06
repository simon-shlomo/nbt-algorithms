function seg = segments(N, seg)
% seg = nbtcore.segments(N, seg) checks n x 2 sample
% ranges inside 1..N (integers, start <= end, sorted,
% not overlapping); [] gives [1 N].
% Errors: nbt:common:badOption.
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

if isempty(seg)
  seg = [1 N];
  return
end
ok = isnumeric(seg) && isreal(seg) && ismatrix(seg) && ...
  size(seg, 2) == 2 && ...
  all(seg(:) == round(seg(:))) && all(seg(:) >= 1) && ...
  all(seg(:) <= N) && all(seg(:, 1) <= seg(:, 2)) && ...
  all(seg(2:end, 1) > seg(1:end - 1, 2));
if ~ok
  error('nbt:common:badOption', ['Segments must be ' ...
    'sorted, non-overlapping n x 2 sample ranges ' ...
    'inside the signal']);
end
end
