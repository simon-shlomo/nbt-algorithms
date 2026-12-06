function res = nbt_dfa(X, fs, varargin)
% NBT_DFA  Detrended fluctuation analysis (DFA).
%
% res = nbt_dfa(X, fs, Name, Value, ...)
%
% Inputs
% X is samples x channels (a vector is one channel), fs
% the sampling rate in Hz. Each channel is analysed on
% its own. The defaults use the original NBT window
% and fluctuation conventions.
%
% Options (defaults in brackets):
%   'Normalisation' ['mean'] 'mean': the signal is
%       divided by its mean before the profile is taken,
%       as NBT does. 'subtract': the
%       profile is cumsum(x - mean(x)), as crosci does.
%       alpha is the same under both; F differs by the
%       factor |mean(x)|. 'mean' is refused unless
%       mean > 0.1 x std in every channel and segment
%       (use the amplitude envelope, or 'subtract').
%   'Windows' ['nbt'] 'nbt': y(k:k+n), so n+1 samples
%       per window, as NBT; 'crosci': y(k:k+n-1), n
%       samples. Windows start at k = 1:step:N-n, so
%       under 'crosci' the last sample is never in a
%       window, as in crosci. Step
%       round(n(1-Overlap)) ('nbt', NBT's expression) or
%       floor(n(1-Overlap)) ('crosci', in integer
%       arithmetic for whole-percent overlaps, so 0.8 with
%       n 10 steps 2), with a minimum step of one sample.
%   'FitRange' (required) seconds; the fit uses the window
%       sizes n with FitRange(1)*fs <= n <= FitRange(2)*fs,
%       compared in samples as NBT does.
%   'CalcRange' (required unless WindowSizes)
%       seconds; window sizes on NBT's
%       logarithmic grid inside this range.
%   'BinsPerDecade' [10] the grid's points per decade.
%   'Overlap' [0.5] the windows' overlap.
%   'Segments' [] n x 2 sample ranges; each is analysed
%       separately and no window crosses a segment edge,
%       so samples outside the segments have no effect.
%   'WindowSizes' [] window sizes in samples, in place
%       of the grid. Sizes are whole numbers, at least
%       2 for 'nbt' and 3 for 'crosci'.
%
% Each window is detrended linearly; F(n) is the mean
% over windows of the RMS fluctuation; alpha the
% least-squares slope of log10 F on log10 n.
% An exactly linear profile within a window has zero
% RMS. A scale with zero F cannot be fitted.
%
% Outputs
% res.alpha has one exponent per channel. res.F has one
% row per window size and one column per channel.
% res.windows gives sizes in samples. res.nWindows is the
% number of windows averaged at each size (windows x
% channels). res.fit holds the fit: windows.samples and
% windows.seconds (the sizes fitted), intercept (log10 F
% = intercept + alpha log10 n, one per channel) and range
% (the fitted sizes' ends in seconds; settings.FitRange
% keeps the requested range). res.settings records
% the effective options, and fs, function and version
% identify the analysis.
%
% Warning: nbt:dfa:fewWindows when a scale in the fit
% averages fewer than 10 windows (Hardstone et al. 2012).
% Warning: nbt:dfa:zeroRun when an analysed segment holds
% a run of exact zeros at least as long as the smallest
% fitted window (zero-filled bad data biases alpha
% upwards; use 'Segments' or cut the data).
%
% Warning: nbt:dfa:constant when a channel is constant
% while others are not; its alpha and F are NaN and the
% other channels are unaffected.
%
% A channel or segment counts as constant when all its
% retained samples are exactly equal. Errors about one
% channel name it (and the segment, if several).
%
% Errors: nbt:dfa:tooShort, nbt:dfa:nonFinite,
% nbt:dfa:missingRange, nbt:dfa:calcRange (the grid
% does not cover FitRange), nbt:dfa:notPositive,
% nbt:dfa:badWindows, nbt:dfa:fitRange,
% nbt:dfa:constant, nbt:dfa:range (F not representable
% in double precision), nbt:common:badFluctuation,
% nbt:common:not2D, nbt:common:badOption.
%
% Reference: Hardstone R, Poil SS, Schiavone G, et al.
% (2012) Front Physiol 3:450. doi:10.3389/fphys.2012.00450
%
% Derived from NBT nbt_doDFA.m, NBTpublic commit 3d5f8eb
% (github.com/NBT-Analytics/NBTpublic,
% Biomarkers/nbt_DFA/nbt_doDFA.m), Copyright (C) 2001
% Klaus Linkenkaer-Hansen, modified by Simon-Shlomo
% Poil (2008, 2009).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

  %% Validate the input shape and read the options.
  % Check finiteness after selecting the retained samples.
  % Unlike NBT, mask non-finite samples for the shape check.
  shapeCheck = X;
  if isnumeric(shapeCheck)
    shapeCheck(~isfinite(shapeCheck)) = 0;
  end
  nbtcore.check_signal(shapeCheck, fs, 'dfa');
  clear shapeCheck
  X = double(X);
  if isvector(X)
    X = X(:);
  end
  settings = parse_options(varargin);
  samplingRate = double(fs);

  %% Select the retained samples.
  segments = double(nbtcore.segments( ...
    size(X, 1), settings.Segments));
  segmentLengths = segments(:, 2) - segments(:, 1) + 1;
  numSegments = size(segments, 1);
  retained = false(size(X, 1), 1);
  for j = 1:numSegments
    rows = segments(j, 1):segments(j, 2);
    retained(rows) = true;
  end

  % Name the first channel with a NaN or Inf.
  for channel = 1:size(X, 2)
    if any(~isfinite(X(retained, channel)))
      error('nbt:dfa:nonFinite', ...
        'X has NaN or Inf in channel %d', channel);
    end
  end
  nbtcore.check_signal(X(retained, :), fs, 'dfa');

  %% Define the window sizes.
  DFA_x = window_sizes(settings, samplingRate);
  if max(segmentLengths) <= max(DFA_x)
    error('nbt:dfa:tooShort', ...
      'the largest window does not fit in the signal');
  end

  %% Steps 1-3. Compute the curve F(n) for each channel.
  F = zeros(numel(DFA_x), size(X, 2));
  nWindows = zeros(size(F));
  exponents = zeros(1, size(X, 2));

  % Unlike NBT, a constant channel among others gives
  % NaN with a warning instead of stopping the analysis.
  % Constant: all retained samples exactly equal, as in
  % check_variation.
  kept = X(retained, :);
  flat = max(kept, [], 1) == min(kept, [], 1);
  clear kept
  if all(flat)

    % With no other channel, a constant signal is an
    % error (raised by check_variation).
    flat(:) = false;
  end
  if any(flat)
    warning('nbt:dfa:constant', ['channel%s %s ' ...
      'constant; alpha and F are NaN there'], ...
      plural_s(sum(flat)), strjoin(arrayfun(@num2str, ...
      find(flat), 'UniformOutput', false), ', '));
  end
  for channel = find(~flat)
    [F(:, channel), nWindows(:, channel), ...
      exponents(channel)] = dfa_curve( ...
      X(:, channel), DFA_x, ...
      settings, segments, segmentLengths, retained, ...
      channel);
  end

  %% Step 4. Fit the power law as in nbt_doDFA.
  % The slope of log10(F) against log10(n) is alpha.
  % Compare in samples, as NBT does (n >= FitRange*fs).
  [low, high] = fit_bounds(settings.FitRange, samplingRate);
  inFit = DFA_x >= low & DFA_x <= high;
  alpha = NaN(1, size(X, 2));
  intercept = NaN(1, size(X, 2));
  F(:, flat) = NaN;
  nWindows(:, flat) = NaN;
  try
    [alpha(~flat), intercept(~flat)] = ...
      nbtcore.loglog_fit(DFA_x(inFit), F(inFit, ~flat));
  catch err
    if ~strcmp(err.identifier, 'nbt:common:fitRange')
      rethrow(err);
    end
    error('nbt:dfa:fitRange', ['FitRange holds fewer ' ...
      'than two distinct window sizes']);
  end

  %% Warn about runs of exact zeros.
  % Zero-filled bad data biases alpha upwards; a run as
  % long as the smallest fitted window is flagged.
  fitted = find(inFit);
  check_zero_runs(X, segments, min(DFA_x(fitted)), ...
    find(~flat));

  %% Warn when a fitted scale rests on few windows.
  % Hardstone et al. (2012) note that F is noisier for
  % windows above 10% of the signal "due to a low number
  % of windows available for averaging (i.e., less than
  % 10 windows)". The warning does not change results.
  [fewest, k] = min(min(nWindows(fitted, ~flat), [], 2));
  at = fitted(k);
  if fewest < 10
    if fewest == 1
      plural = '';
    else
      plural = 's';
    end
    warning('nbt:dfa:fewWindows', ['the %.3g s scale ' ...
      'in FitRange averages only %d window%s (fewer ' ...
      'than 10); F is noisier there'], ...
      DFA_x(at) / samplingRate, fewest, plural);
  end

  %% Undo the power-of-two scaling of each channel.
  % Scaling by 2^e is exact, so F is unchanged where it
  % is representable; alpha was fitted on the scaled F.
  intercept = intercept + exponents * log10(2);
  for channel = 1:size(X, 2)
    scaled = F(:, channel);
    F(:, channel) = pow2(scaled, exponents(channel));
    lost = scaled ~= 0 & ~isnan(scaled) & ...
      (F(:, channel) == 0 | ~isfinite(F(:, channel)));
    if any(lost)
      error('nbt:dfa:range', ['F is outside the ' ...
        'amplitude range double precision can handle']);
    end
  end

  %% Assemble the result.
  fitWindows = DFA_x(inFit);
  fitEnds = [min(fitWindows) max(fitWindows)];
  fit = struct('intercept', intercept, ...
    'range', fitEnds / samplingRate);
  fit.windows = struct('samples', fitWindows, ...
    'seconds', fitWindows / samplingRate);
  values = struct('alpha', alpha, 'F', F, 'windows', DFA_x);
  values.fit = fit;
  values.nWindows = nWindows;
  res = nbtcore.result('nbt_dfa', fs, settings, values);
end

function [DFA_y, counts, exponent] = dfa_curve(y, ...
  DFA_x, settings, segments, segmentLengths, retained, ...
  channel)

  %% Scale the channel by a power of two.
  % Unlike NBT, divide by 2^e near max(abs(y)) first, so
  % the variance and the mean neither underflow nor
  % overflow. The scaling is exact, and alpha does not
  % depend on it; under 'mean' it cancels, so F does not
  % either.
  divideByMean = strcmp(settings.Normalisation, 'mean');
  [~, exponent] = log2(max(abs(y(retained))));
  y = pow2(y, -exponent);

  %% Check that each segment can be analysed.
  check_variation(y, segments, divideByMean, channel);

  % Unlike NBT, which keeps the roundoff RMS, linear
  % windows get zero RMS.
  % Count changes in the original samples, so exact
  % plateaus can be identified after integration.
  changes = y(2:end) ~= y(1:end - 1);
  changeCounts = [];
  if ~all(changes)
    changeCounts = cumsum([0; changes]);
  end

  %% Step 1. Normalise and center the signal.
  % In NBT, division by the mean comes before centering.
  if divideByMean
    y = y ./ mean(y(retained));
    exponent = 0;
  end
  y = y - mean(y(retained));

  %% Step 2. Integrate each segment to form its DFA profile.
  profiles = cell(size(segments, 1), 1);
  for j = 1:numel(profiles)
    rows = segments(j, 1):segments(j, 2);
    profiles{j} = cumsum(y(rows));

    % The profile must be finite in the input's units.
    if any(~isfinite(pow2(profiles{j}, exponent)))
      range_error();
    end
  end

  %% Step 3. Compute F(n) at each window size.
  DFA_y = zeros(numel(DFA_x), 1);
  counts = zeros(numel(DFA_x), 1);
  nbtWindows = strcmp(settings.Windows, 'nbt');
  strideFraction = 1 - double(settings.Overlap);
  for i = 1:numel(DFA_x)

    % Set the length and step for this window size.
    n = DFA_x(i);
    step = n * strideFraction;
    if nbtWindows
      windowStep = round(step);

      % NBT's y(k:k+n) includes both endpoints.
      windowLength = n + 1;
    else

      % floor(n(1 - Overlap)) in integers, the overlap
      % in percent, so 0.8 or 0.9 do not round down.
      percent = round(100 * double(settings.Overlap));
      windowStep = floor(n * (100 - percent) / 100);
      offPercent = 100 * double(settings.Overlap) - percent;
      if abs(offPercent) > 1e-9
        windowStep = floor(step);
      end
      windowLength = n;
    end
    windowStep = max(windowStep, 1);

    % Preallocate for starts 1:windowStep:L-n, where L
    % is the segment length.
    lastStarts = max(segmentLengths - n, 0);
    windowsPerSegment = ceil(lastStarts ./ windowStep);
    windowRms = zeros(1, sum(windowsPerSegment));

    % NBT's fastdetrend fits a slope and intercept.
    time = (1:windowLength)' / windowLength;
    lineDesign = [time ones(windowLength, 1)];

    % Detrend and record the RMS of each window.
    nWindows = 0;
    for j = 1:numel(profiles)
      y = profiles{j};
      starts = 1:windowStep:lastStarts(j);
      for first = starts
        last = first + windowLength - 1;
        window = y(first:last);
        trend = lineDesign * (lineDesign \ window);
        residual = window - trend;
        nWindows = nWindows + 1;
        windowRms(nWindows) = sqrt(mean(residual .^ 2));

        % The squared residuals must be finite in the
        % input's units.
        largest = pow2(max(abs(residual)), exponent);
        if ~isfinite(largest ^ 2)
          range_error();
        end
      end

      % Unlike NBT, which keeps the roundoff RMS, zero them.
      % A profile is linear if the raw samples after
      % its first sample are all equal. Its true RMS
      % is zero even if the line fit leaves roundoff.
      if ~isempty(changeCounts)
        offset = segments(j, 1) - 1;
        firstIncrement = offset + starts + 1;
        lastIncrement = offset + starts + windowLength - 1;
        linear = changeCounts(firstIncrement) == ...
          changeCounts(lastIncrement);
        firstRms = nWindows - numel(starts);
        windowRms(firstRms + find(linear)) = 0;
      end
    end

    % NBT's F(n) is the mean of the individual window RMS
    % values at this size.
    DFA_y(i) = mean(windowRms);
    counts(i) = nWindows;
  end
end

function range_error()
  error('nbt:dfa:range', ['F is outside the ' ...
    'amplitude range double precision can handle']);
end

function check_zero_runs(X, segments, shortest, channels)

  % Constant channels already warned nbt:dfa:constant.

  %% Find runs of exact zeros in the analysed segments.
  for channel = channels
    for j = 1:size(segments, 1)
      rows = segments(j, 1):segments(j, 2);
      zero = [0; X(rows, channel) == 0; 0];
      edges = diff(zero);
      runs = find(edges == -1) - find(edges == 1);
      if any(runs >= shortest)
        warning('nbt:dfa:zeroRun', ['channel %d has ' ...
          'a run of %d zeros, at least the smallest ' ...
          'fitted window; zero-filled bad data biases ' ...
          'alpha upwards: use ''Segments'' or cut the ' ...
          'data'], channel, max(runs));
        return
      end
    end
  end
end

function check_variation(signal, segments, divideByMean, ...
  channel)

  % Each retained segment must have some variation.
  numSegments = size(segments, 1);

  % Compare the samples, not std, which summation
  % roundoff makes nonzero for some constants. Only
  % exactly equal samples count as constant.
  segmentStd = zeros(numSegments, 1);
  for j = 1:numSegments
    rows = segments(j, 1):segments(j, 2);
    part = signal(rows);
    segmentStd(j) = std(part);
    spread = max(part) - min(part);
    if spread == 0
      where = '';
      if numSegments > 1
        where = sprintf(', segment %d', j);
      end
      error('nbt:dfa:constant', ['the signal is ' ...
        'constant in channel %d%s'], channel, where);
    end
  end

  % Check the mean of each segment for NBT normalisation.
  if divideByMean
    for j = 1:numSegments
      rows = segments(j, 1):segments(j, 2);
      if ~(mean(signal(rows)) > 0.1 * segmentStd(j))
        error('nbt:dfa:notPositive', ['''mean'' ' ...
          'normalisation needs mean > 0.1 x std; use ' ...
          'the amplitude envelope, or ' ...
          '''Normalisation'', ''subtract''']);
      end
    end
  end
end

function windows = window_sizes(s, fs)

  %% Choose explicit sizes or build the NBT grid.
  if ~isempty(s.WindowSizes)
    windows = s.WindowSizes(:);
  else

    % NBT's grid: log-equidistant from 10^d1 to 10^d2.
    calcRange = double(s.CalcRange);
    calcSamples = calcRange * fs;
    d1 = floor(log10(calcSamples(1)));
    d2 = ceil(log10(calcSamples(2)));
    grid = round(logspace(d1, d2, ...
      (d2 - d1) * double(s.BinsPerDecade)));

    % Compare in samples, as NBT does (CalcRange*fs <= n).
    windows = grid(calcRange(1) * fs <= grid & ...
      grid <= calcRange(2) * fs);
    windows = windows(:);
    if isempty(windows)
      error('nbt:common:badOption', ...
        ['CalcRange holds no window size on the ' ...
        'grid (%g per decade); widen CalcRange or ' ...
        'raise BinsPerDecade'], double(s.BinsPerDecade));
    end

    % The grid must cover FitRange, as nbt_doDFA checks
    % (Scaling_DFA:WrongCalcInterval).
    fitRange = double(s.FitRange);
    if windows(1) / fs > fitRange(1) || ...
        windows(end) / fs < fitRange(2)
      error('nbt:dfa:calcRange', ['the window sizes ' ...
        'reach %g to %g s, which does not cover ' ...
        'FitRange; widen CalcRange'], ...
        windows(1) / fs, windows(end) / fs);
    end
  end

  %% Validate the window sizes.
  % Linear detrending needs at least three actual samples.
  minSize = 2 + strcmp(s.Windows, 'crosci');
  if ~isnumeric(windows) || ~isreal(windows) || ...
      any(~isfinite(windows)) || ...
      any(windows ~= round(windows)) || ...
      any(windows < minSize)
    error('nbt:dfa:badWindows', ...
      'Window sizes must be whole samples, at least %d', ...
      minSize);
  end
  windows = double(windows);
end

function s = parse_options(args)

  %% Set the defaults.
  s = struct('Normalisation', 'mean', 'Windows', 'nbt', ...
    'FitRange', [], 'CalcRange', [], ...
    'BinsPerDecade', 10, 'Overlap', 0.5, ...
    'Segments', [], ...
    'WindowSizes', []);

  %% Read the name-value pairs.
  names = fieldnames(s);
  if mod(numel(args), 2) ~= 0
    error('nbt:common:badOption', ...
      'options come in name-value pairs');
  end
  for k = 1:2:numel(args)
    if isa(args{k}, 'string') && isscalar(args{k})
      args{k} = char(args{k});
    end
    m = [];
    if ischar(args{k})
      m = find(strcmpi(args{k}, names));
    end
    if isempty(m)
      if ischar(args{k})
        error('nbt:common:badOption', ...
          'unknown option ''%s''', args{k});
      end
      error('nbt:common:badOption', ...
        'unknown option (option %d is not a name)', ...
        (k + 1) / 2);
    end
    s.(names{m}) = args{k + 1};
  end

  %% Use double for every numeric option, so single
  % input behaves exactly as double: a single value
  % becomes the shortest decimal that rounds to it, so
  % single(0.1) gives 0.1, not 0.100000001490116.
  for k = 1:numel(names)
    v = s.(names{k});
    if isa(v, 'single')
      s.(names{k}) = arrayfun(@short_double, v);
    elseif isnumeric(v)
      s.(names{k}) = double(v);
    end
  end

  %% Check that the required ranges were supplied.
  need = isempty(s.WindowSizes) && isempty(s.CalcRange);
  if isempty(s.FitRange) || need
    error('nbt:dfa:missingRange', ['FitRange and ' ...
      'CalcRange are required (seconds); the old NBT ' ...
      'used FitRange [1 20] and CalcRange [0.1 110]']);
  end

  %% Validate the option values.
  bad = '';
  if ~is_choice(s.Normalisation, {'mean', 'subtract'})
    bad = 'Normalisation is ''mean'' or ''subtract''';
  elseif ~is_choice(s.Windows, {'nbt', 'crosci'})
    bad = 'Windows is ''nbt'' or ''crosci''';
  elseif ~is_range(s.FitRange) || ...
      (isempty(s.WindowSizes) && ~is_range(s.CalcRange))
    bad = 'FitRange and CalcRange are [low high] seconds';
  elseif ~(isnumeric(s.Overlap) && isreal(s.Overlap) && ...
      isscalar(s.Overlap) && ...
      s.Overlap >= 0 && s.Overlap < 1)
    bad = 'Overlap is in [0, 1)';
  elseif ~(isnumeric(s.BinsPerDecade) && ...
      isreal(s.BinsPerDecade) && ...
      isscalar(s.BinsPerDecade) && ...
      isfinite(s.BinsPerDecade) && s.BinsPerDecade >= 1)
    bad = 'BinsPerDecade is a finite number at least 1';
  end
  if ~isempty(bad)
    error('nbt:common:badOption', '%s', bad);
  end
end

function ok = is_choice(value, choices)
  isText = (ischar(value) && isrow(value)) || ...
    (isa(value, 'string') && isscalar(value));
  ok = isText && any(strcmp(value, choices));
end

function ok = is_range(r)
  ok = isnumeric(r) && isreal(r) && numel(r) == 2 && ...
    all(isfinite(r(:))) && r(1) > 0 && r(1) < r(2);
end

function s = plural_s(n)
  s = '';
  if n > 1
    s = 's';
  end
end

function [low, high] = fit_bounds(fitRange, fs)

  % FitRange * fs in samples (double, from parse_options).
  low = fitRange(1) * fs;
  high = fitRange(2) * fs;
end

function d = short_double(v)

  % The shortest decimal (at most 9 digits, enough for
  % any single) that converts back to the same single.
  d = double(v);
  for digits = 1:9
    candidate = str2double(sprintf('%.*g', digits, d));
    if single(candidate) == v
      d = candidate;
      return
    end
  end
end
