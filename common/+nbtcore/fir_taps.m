function b = fir_taps(fs, band, order)
% Hamming windowed-sinc taps scaled as in NBT's fir1.
% Derived from NBT nbt_filter_fir.m, NBTpublic commit
% 3d5f8eb, Copyright (C) 2007 Klaus Linkenkaer-Hansen.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

  low = band(1);
  high = band(2);
  t = (0:order)' - order / 2;
  b = ideal_lowpass(high, fs, t) - ...
    ideal_lowpass(low, fs, t);
  b = b .* (0.54 - 0.46 * cos(2*pi*(0:order)'/order));

  % Match the passband scaling of fir1.
  center = (low + high) / 2;
  if low == 0
    center = 0;
  end
  gain = sum(b .* cos(2*pi*center*t/fs));
  if ~isfinite(gain) || gain <= 0
    error('nbt:fir:gain', ...
      'Filter has no usable passband gain');
  end
  b = (b / gain).';
end

function h = ideal_lowpass(edge, fs, t)
  h = zeros(size(t));
  nonzero = t ~= 0;
  h(nonzero) = sin(2*pi*edge*t(nonzero)/fs) ./ ...
    (pi*t(nonzero));
  h(~nonzero) = 2 * edge / fs;
end
