function Z = analytic_signal(X)
% Hilbert analytic signal along the sample axis.
% Replaces hilbert in NBT nbt_GetAmplitudeEnvelope.m,
% NBTpublic commit 3d5f8eb, Copyright (C) 2009
% Simon-Shlomo Poil.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

  n = size(X, 1);
  h = zeros(n, 1);
  h(1) = 1;
  h(2:floor((n + 1) / 2)) = 2;
  if mod(n, 2) == 0
    h(n / 2 + 1) = 1;
  end
  Z = ifft(bsxfun(@times, fft(X, [], 1), h), [], 1);
end
