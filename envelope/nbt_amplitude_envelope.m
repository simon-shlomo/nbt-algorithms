function [A, Y, b] = nbt_amplitude_envelope(X, fs, band, T)
% NBT_AMPLITUDE_ENVELOPE  Compute a band-limited envelope.
%
% [A, Y, b] = nbt_amplitude_envelope(X, fs, band, T) uses
% a one-pass Hamming FIR filter on a samples-by-channels
% matrix. fs is in Hz, band is [low high] in Hz, and T is
% the duration used to choose the filter order in seconds.
%
% A is the magnitude of the analytic signal, Y is the
% filtered signal, and b contains the FIR taps. Both
% are samples x channels, the size of the input, except
% that a row vector is one channel and gives a column.
% The causal delay and start-up transient are retained.
% See nbt_fir_bandpass for the low-pass case.
%
% Hardstone et al. (2012),
% 10.3389/fphys.2012.00450.
%
% Derived from NBT nbt_GetAmplitudeEnvelope.m and
% nbt_filter_fir.m, NBTpublic commit 3d5f8eb
% (github.com/NBT-Analytics/NBTpublic, PreProcessing/).
% nbt_GetAmplitudeEnvelope.m: Copyright (C) 2009
% Simon-Shlomo Poil. nbt_filter_fir.m: Copyright (C)
% 2007 Klaus Linkenkaer-Hansen.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

  %% Filter the requested frequency band.
  [Y, b] = nbt_fir_bandpass(X, fs, band, T);

  %% Take the magnitude of the analytic signal.
  A = abs(nbtcore.analytic_signal(Y));
end
