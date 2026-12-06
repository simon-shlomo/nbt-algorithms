function tests = test_few_windows()
% Warning nbt:dfa:fewWindows when a scale inside the fit
% range averages fewer than 10 windows (Hardstone et al.,
% 2012, Front Physiol 3:450); none when only scales
% outside the fit have so few. The results do not depend
% on the warning. Simulated white-noise fixture plus an
% offset; N = 6000 samples, fs 100, so (Overlap 0.5) the
% 924-sample window gives 11 windows and the 1172-sample
% window 9.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@counts_as_assumed, @warns_when_fit_has_few, ...
  @silent_when_only_unfitted_have_few, ...
  @message_names_scale};
end

function x = white_offset()
x = read_f64('white.f64');
x = 3 + x(1:6000);
end

% Run nbt_dfa with the warning turned into an error, so
% its id is caught whatever other warnings occur; id is
% '' when there is none. The state is restored after.
function id = warning_id(fitr)
w = 'nbt:dfa:fewWindows';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('error', w);
id = '';
try
  nbt_dfa(white_offset(), 100, 'FitRange', fitr, ...
    'CalcRange', [0.1 15]);
catch err
  id = err.identifier;
end
end

% Run nbt_dfa with the warning off or on, its display
% captured by evalc.
function r = quiet(fitr, state)
w = 'nbt:dfa:fewWindows';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning(state, w);
x = white_offset();
r = [];
evalc(['r = nbt_dfa(x, 100, ''FitRange'', fitr, ' ...
  '''CalcRange'', [0.1 15]);']);
end

function counts_as_assumed()
c = @(n) numel(1:round(n / 2):6000 - n);
assert_true(c(924) == 11 && c(1172) == 9, ...
  'window counts behind these cases');
end

function warns_when_fit_has_few()
id = warning_id([0.1 11.8]);
assert_true(strcmp(id, 'nbt:dfa:fewWindows'), ...
  ['want nbt:dfa:fewWindows, got "' id '"']);
q = quiet([0.1 11.8], 'off');
r = quiet([0.1 11.8], 'on');
assert_true(isequal(q.alpha, r.alpha) && ...
  isequal(q.F, r.F), 'results identical');
end

function silent_when_only_unfitted_have_few()
r = quiet([0.1 9.3], 'off');
assert_true(any(r.windows == 1172), ...
  'an unfitted scale has fewer than 10 windows');
id = warning_id([0.1 9.3]);
assert_true(isempty(id), ['no warning, got "' id '"']);
end

% The message names the scale in seconds and counts in
% the plural; one window reads in the singular. The 1172
% sample window (11.72 s) has 9 windows.
function message_names_scale()
lastwarn('');
quiet([0.1 11.8], 'on');
[msg, id] = lastwarn();
assert_true(strcmp(id, 'nbt:dfa:fewWindows'), 'id');
assert_true(~isempty(strfind(msg, 'the 11.7 s scale')) ...
  && ~isempty(strfind(msg, 'only 9 windows')), msg);

% A 1000-sample signal and a 900-sample window.
x = 3 + read_f64('white.f64');
x = x(1:1000);
w = 'nbt:dfa:fewWindows';
old = warning('query', w);
cleanup = onCleanup(@() warning(old.state, w));
warning('on', w);
lastwarn('');
evalc(['nbt_dfa(x, 100, ''FitRange'', [1 9], ' ...
  '''WindowSizes'', [100 900]);']);
msg = lastwarn();
assert_true(~isempty(strfind(msg, 'only 1 window (')), msg);
end
