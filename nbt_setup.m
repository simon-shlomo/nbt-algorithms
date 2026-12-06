function nbt_setup()
% NBT_SETUP  Put nbt-algorithms on the path: the root,
% common/ (the package nbtcore) and the algorithm
% folders. Calling it again changes nothing.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

root = fileparts(mfilename('fullpath'));
d = {root, fullfile(root, 'common'), ...
  fullfile(root, 'dfa'), ...
  fullfile(root, 'envelope')};
p = strsplit(path(), pathsep());
for k = numel(d):-1:1
  if ~any(strcmp(p, d{k}))
    addpath(d{k});
  end
end
end
