function [Y, b] = nbt_fir_bandpass(X, fs, band, duration)
% NBT_FIR_BANDPASS  Apply a causal Hamming FIR filter.
%
% [Y, b] = nbt_fir_bandpass(X, fs, band, duration) takes
% a samples-by-channels matrix, fs in Hz, band = [low high]
% in Hz, and duration in seconds.
%
% For a positive lower edge, the order is
% floor(duration * fs). When low is zero, the filter is
% low-pass and the order is floor((2 / high) * fs), NBT's
% expression. The taps are fir1's (Hamming window,
% scaled to unit gain at the band centre), applied once,
% forwards, with filter, as in NBT's nbt_filter_fir.
%
% Y contains the filtered samples. The group delay is
% order/2 samples and the first order samples are the
% start-up transient; neither is removed (nor were they
% in NBT's nbt_GetAmplitudeEnvelope). b contains the
% taps. DC rejection is weak (about 46 dB for 8-13 Hz at
% 0.25 s), so remove the mean or high-pass first when
% the signal has a large offset or offset step.
%
% Warnings (none changes the output):
% nbt:fir:orientation  more columns than rows (NBT's
%                      Filter_fir:Dimension); a row
%                      vector is one channel, no warning
% nbt:fir:shortFilter  2/low > duration, low > 0 (NBT's)
% nbt:fir:shortSignal  no more samples than taps
% nbt:fir:zeroRun      a channel with a run of exact
%                      zeros of at least max(numel(b),
%                      fs) samples (the longer of the
%                      filter and 1 s), or a channel
%                      that is all zeros (reported as
%                      flat); it names the channels
%
% Departures from NBT: a row vector is one channel (NBT
% filtered each sample alone); NaN or Inf is an error
% (NBT propagated it); single or integer input gives
% double output; no shortFilter warning on a low-pass.
%
% Derived from NBT nbt_filter_fir.m, NBTpublic commit
% 3d5f8eb (github.com/NBT-Analytics/NBTpublic,
% PreProcessing/nbt_filter_fir.m), Copyright (C) 2007
% Klaus Linkenkaer-Hansen, modified by Simon-Shlomo
% Poil (2008).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

  %% Check the signal and filter settings.
  % NBT warned when time did not look like the first
  % dimension (more columns than rows).
  if ndims(X) == 2 && size(X, 2) > size(X, 1) && ...
      size(X, 1) > 1
    warning('nbt:fir:orientation', ['X has more ' ...
      'columns than rows; time should run down the ' ...
      'columns (samples x channels)']);
  end
  X = nbtcore.check_signal(X, fs, 'fir');
  fs = double(fs);
  validateattributes(band, {'numeric'}, ...
    {'real','finite','vector','numel',2,'nonnegative'});
  validateattributes(duration, {'numeric'}, ...
    {'real','finite','scalar','positive'});
  low = double(band(1));
  high = double(band(2));
  if low >= high || high >= fs / 2
    error('nbt:fir:band', 'Use 0 <= low < high < Nyquist');
  end

  %% Design a Hamming-windowed ideal filter, as in fir1.
  duration = double(duration);
  order = floor(duration * fs);
  if low == 0
    order = floor((2 / high) * fs);
  end
  if ~isfinite(order) || order < 1
    error('nbt:fir:order', 'Filter order must be positive');
  end
  if low > 0 && 2 / low > duration
    warning('nbt:fir:shortFilter', ['Filter order too ' ...
      'low for the high-pass edge; use at least %g s'], ...
      2 / low);
  end
  b = nbtcore.fir_taps(fs, [low high], order);
  warn_signal(X, numel(b), fs);

  %% Apply the one-pass filter to each channel.
  Y = filter(b, 1, X, [], 1);
end

function warn_signal(X, ntaps, fs)

  % The output is all transient when the signal is not
  % longer than the filter.
  if size(X, 1) <= ntaps
    warning('nbt:fir:shortSignal', ['Signal not longer ' ...
      'than the filter; the output is all transient']);
  end

  % Find the longest run of exact zeros in each channel.
  % The limit is the longer of the filter and 1 s, so
  % quiet integer data with short zero runs passes.
  limit = max(ntaps, fs);
  [n, nch] = size(X);
  flat = [];
  long = [];
  secs = [];
  for k = 1:nch
    z = [false; X(:, k) == 0; false];
    d = diff(double(z));
    run = max([0; find(d == -1) - find(d == 1)]);
    if run == n
      flat(end + 1) = k;
    elseif run >= limit
      long(end + 1) = k;
      secs(end + 1) = run / fs;
    end
  end

  % One warning lists every channel concerned.
  msg = {};
  for i = 1:numel(long)
    msg{end + 1} = sprintf(['channel %d has %.3g s of ' ...
      'exact zeros'], long(i), secs(i));
  end
  if ~isempty(long)
    msg{end} = [msg{end} '; if these mark removed or ' ...
      'bad data, zero-filling biases later analyses ' ...
      'such as DFA, so cut the data or pass segments ' ...
      'instead'];
  end
  for i = 1:numel(flat)
    msg{end + 1} = sprintf(['channel %d is flat (all ' ...
      'zeros)'], flat(i));
  end
  if ~isempty(msg)
    warning('nbt:fir:zeroRun', '%s', ...
      strjoin(msg, '. '));
  end
end
