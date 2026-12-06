function [slope, icpt] = loglog_fit(x, F, range)
% [slope, icpt] = nbtcore.loglog_fit(x, F, range) fits,
% per column of F, the least-squares line of log10 F on
% log10 x over range(1) <= x <= range(2), as nbt_doDFA
% does (X\Y). Omit range to fit all rows of F.
% Errors: nbt:common:fitRange (fewer than
% two distinct sizes), nbt:common:badFluctuation (the fit
% uses nonpositive or nonfinite F).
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

x = x(:);
if nargin >= 3
  in = x >= range(1) & x <= range(2);
  x = x(in);
  F = F(in, :);
end
if numel(unique(x)) < 2
  error('nbt:common:fitRange', ['the fit range holds ' ...
    'fewer than two distinct window sizes']);
end
if ~isreal(F) || any(~isfinite(F(:))) || any(F(:) <= 0)
  error('nbt:common:badFluctuation', ...
    'the fit needs real, finite and positive F');
end
A = [ones(size(x)) log10(x)];
slope = zeros(1, size(F, 2));
icpt = zeros(1, size(F, 2));
for c = 1:size(F, 2)
  b = A \ log10(F(:, c));
  icpt(c) = b(1);
  slope(c) = b(2);
end
end
