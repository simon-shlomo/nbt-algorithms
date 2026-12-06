function res = result(fname, fs, settings, values)
% res = nbtcore.result(fname, fs, settings, values) is
% the fields of values plus settings, fs, function
% (fname) and version, the library's version.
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

res = values;
res.settings = settings;
res.fs = fs;
res.function = fname;
res.version = nbtcore.version();
end
