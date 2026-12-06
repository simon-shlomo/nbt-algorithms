function obj = nbt_DFA(nch)
% Test shim for NBT's nbt_DFA class: the fields nbt_doDFA
% reads and writes, as a struct (defaults as NBTpublic
% 3d5f8eb, Biomarkers/nbt_DFA/nbt_DFA.m).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

obj = struct();
obj.DFA_y = cell(nch, 1);
obj.DFA_x = [];
obj.MarkerValues = nan(nch, 1);
obj.res_logbin = 10;
end
