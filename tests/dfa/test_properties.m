function tests = test_properties()
% Deterministic generated cases for DFA across window
% conventions, overlap, gaps, and signal transformations.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@segmented_curves_match_oracle, ...
  @subtract_is_affine_in_each_channel};
end

% Compare both window conventions and normalizations against
% an explicit segmented DFA oracle.
function segmented_curves_match_oracle()

% The few-windows warning is not the subject here.
quiet = silence_few_windows();
fs = 32;
for variant = 1:3
  [x, segments, sizes] = example(variant);
  bounds = [3 32] + variant;
  inFit = sizes >= bounds(1) & sizes <= bounds(2);
  for convention = {'nbt', 'crosci'}
    mode = convention{1};
    for overlap = [0 0.17 0.5 0.8 0.9 0.95]
      res = nbt_dfa(x, fs, 'Segments', segments, ...
        'WindowSizes', sizes, 'FitRange', bounds / fs, ...
        'Windows', mode, 'Overlap', overlap);
      expected = oracle_curve(x, segments, sizes, mode, ...
        overlap);
      label = sprintf('%s, overlap %g, example %d', ...
        mode, overlap, variant);
      assert_true(isequal(res.windows, sizes(:)), label);
      assert_rel(res.F, expected, 1e-10, label);
      for channel = 1:size(x, 2)
        p = polyfit(log10(sizes(inFit)), ...
          log10(expected(inFit, channel)), 1);
        assert_rel(res.alpha(channel), p(1), 1e-10, label);
      end
    end
  end
end
end

% Preserve slopes and scale fluctuation curves under
% channel-specific affine transformations.
function subtract_is_affine_in_each_channel()

% The few-windows warning is not the subject here.
quiet = silence_few_windows();
gain = [-3 2];
offset = [9 -12];
for variant = 1:3
  [x, segments, sizes] = example(variant);
  options = {'Segments', segments, 'WindowSizes', sizes, ...
    'FitRange', ([3 32] + variant) / 32, ...
    'Normalisation', 'subtract'};
  original = nbt_dfa(x, 32, options{:});
  scaled = nbt_dfa(x .* gain + offset, 32, options{:});
  assert_rel(scaled.F, original.F .* abs(gain), ...
    1e-10, 'gain changes F by its absolute value');
  assert_rel(scaled.alpha, original.alpha, ...
    1e-10, 'per-channel gain and offset preserve alpha');
end
end

function [x, segments, sizes] = example(variant)
t = (1:96 + 4 * variant)';
x = [3 + sin(t .* (t + variant) / 47) / 3, ...
     6 + cos(t .* (t + 3 * variant) / 31) / 2];
segments = [1 17 + variant; ...
  23 + variant 72 + variant; 78 + variant numel(t)];
middle = segments(2, 1):segments(2, 2);
x(middle, :) = 5 + 3 * x(middle, :);
x(18 + variant:22 + variant, :) = NaN;
x(73 + variant:77 + variant, :) = Inf;

% Keep the repeated, unsorted scale and one outside the
% fit. The largest scale fits in the middle segment only.
sizes = [[7 3 12 7 20 32] + variant 49];
end

function F = oracle_curve(x, segments, sizes, mode, ...
  overlap)

% Scalar window enumeration and a centered closed-form
% fit check the window count and the least-squares solve.
kept = [segments(1, 1):segments(1, 2), ...
  segments(2, 1):segments(2, 2), ...
  segments(3, 1):segments(3, 2)];
mu = mean(x(kept, :), 1);
F = zeros(numel(sizes), size(x, 2));
for i = 1:numel(sizes)
  n = sizes(i);
  nbt = strcmp(mode, 'nbt');
  width = n + nbt;

  % The step by definition. 'nbt' is NBT's literal
  % round(n*(1-Overlap)) (nbt_doDFA.m:137), floating
  % point included. 'crosci' is floor(n(1 - Overlap))
  % in exact integer arithmetic, the overlap in percent.
  if nbt
    step = max(1, round(n * (1 - overlap)));
  else
    q = n * (100 - round(100 * overlap));
    step = max(1, floor(q / 100));
  end
  time = (1:width)' - (width + 1) / 2;

  % Mean-normalise after detrending by linearity.
  total = zeros(1, size(x, 2));
  count = 0;
  for j = 1:size(segments, 1)
    rows = segments(j, 1):segments(j, 2);
    profile = cumsum(x(rows, :) - mu, 1);
    first = 1;
    while first <= numel(rows) - n
      window = profile(first:first + width - 1, :);
      slope = (time' * window) / sum(time .^ 2);
      residual = window - mean(window, 1) - time * slope;
      total = total + sqrt(mean(residual .^ 2, 1));
      count = count + 1;
      first = first + step;
    end
  end
  F(i, :) = (total / count) ./ mu;
end
end
