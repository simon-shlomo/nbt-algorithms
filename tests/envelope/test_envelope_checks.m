function tests = test_envelope_checks()
% The input errors of nbt_fir_bandpass and
% nbt_amplitude_envelope, and the warnings
% nbt:fir:shortFilter (2/band(1) > duration, as NBT's
% 2/hp > fir_order, for band(1) > 0 only; never on a
% low-pass),
% nbt:fir:shortSignal (no more samples than taps) and
% nbt:fir:zeroRun (a run of exact zeros of at least
% max(numel(b), fs) samples, or an all-zero channel, which
% is reported as flat). Each warning fires on its side of
% the boundary only, and none changes the output.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@errors_band, @errors_order, ...
  @errors_signal, @short_filter_warning, ...
  @short_signal_warning, @zero_run_short_filter, ...
  @zero_run_long_filter, @zero_run_half_second, ...
  @zero_run_names_channel, @zero_run_quiet_int16, ...
  @zero_run_flat_channel, @clean_signal_silent, ...
  @warnings_leave_output};
end

function x = noise(n)
w = read_f64('white.f64');
x = w(1:n);
end

function errors_band()
s = silence_fir();
x = noise(2000);
assert_error(@() nbt_fir_bandpass(x, 250, [8 125], ...
  0.25), 'nbt:fir:band');
assert_error(@() nbt_fir_bandpass(x, 250, [8 130], ...
  0.25), 'nbt:fir:band');
assert_error(@() nbt_fir_bandpass(x, 250, [13 8], ...
  0.25), 'nbt:fir:band');
assert_error(@() nbt_fir_bandpass(x, 250, [8 8], ...
  0.25), 'nbt:fir:band');
assert_error(@() nbt_amplitude_envelope(x, 250, ...
  [8 125], 0.25), 'nbt:fir:band');
end

% floor(0.003 * 250) = 0 taps of order.
function errors_order()
s = silence_fir();
x = noise(2000);
assert_error(@() nbt_fir_bandpass(x, 250, [8 13], ...
  0.003), 'nbt:fir:order');
assert_error(@() nbt_amplitude_envelope(x, 250, ...
  [8 13], 0.003), 'nbt:fir:order');
end

function errors_signal()
s = silence_fir();
x = noise(2000);
bad = {'nbt:fir:nonFinite', 'nbt:fir:nonFinite', ...
  'nbt:common:notReal', 'nbt:common:empty'};
xn = x;
xn(100) = NaN;
xi = x;
xi(100) = Inf;
in = {xn, xi, x + 1i, zeros(0, 1)};
for k = 1:numel(in)
  assert_error(@() nbt_fir_bandpass(in{k}, 250, ...
    [8 13], 0.25), bad{k});
  assert_error(@() nbt_amplitude_envelope(in{k}, 250, ...
    [8 13], 0.25), bad{k});
end
end

% The id and message of the warning w raised by f, ''
% if none: w is turned into an error, the other two
% warnings off, and the states are restored after.
function [id, msg] = fir_warning(w, f)
s = silence_fir();
old = warning('query', w);
c = onCleanup(@() warning(old.state, w));
warning('error', w);
id = '';
msg = '';
try
  f();
catch err
  id = err.identifier;
  msg = err.message;
end
end

function expect(w, f, want, what)
id = fir_warning(w, f);
if want
  ok = strcmp(id, w);
else
  ok = isempty(id);
end
assert_true(ok, sprintf('%s: want %d of %s, got "%s"', ...
  what, want, w, id));
end

% 2/8 = 0.25 is not > 0.25; 0.25 > 0.2; a low-pass
% (band(1) = 0) never warns.
function short_filter_warning()
w = 'nbt:fir:shortFilter';
x = noise(2000);
expect(w, @() nbt_fir_bandpass(x, 250, [8 13], 0.25), ...
  false, '[8 13] 0.25 s');
expect(w, @() nbt_fir_bandpass(x, 250, [8 13], 0.2), ...
  true, '[8 13] 0.2 s');
expect(w, @() nbt_fir_bandpass(x, 250, [0 4], 0.25), ...
  false, 'low-pass');
expect(w, @() nbt_fir_bandpass(x, 250, [0 4], 10), ...
  false, 'low-pass, long duration');
expect(w, @() nbt_amplitude_envelope(x, 250, [8 13], ...
  0.2), true, 'envelope [8 13] 0.2 s');
end

% [8 13] Hz, 0.25 s, 250 Hz: 63 taps.
function short_signal_warning()
w = 'nbt:fir:shortSignal';
expect(w, @() nbt_fir_bandpass(noise(63), 250, ...
  [8 13], 0.25), true, '63 samples, 63 taps');
expect(w, @() nbt_fir_bandpass(noise(64), 250, ...
  [8 13], 0.25), false, '64 samples, 63 taps');
expect(w, @() nbt_fir_bandpass(noise(10), 250, ...
  [8 13], 0.25), true, '10 samples');
expect(w, @() nbt_amplitude_envelope(noise(63), 250, ...
  [8 13], 0.25), true, 'envelope, 63 samples');
end

function x = with_zeros(n, len, nch)
x = repmat(noise(n), 1, nch);
x(1001:1000 + len, nch) = 0;
end

% 63 taps < fs = 250, so the limit is 250 samples (1 s);
% the run is in the second channel.
function zero_run_short_filter()
w = 'nbt:fir:zeroRun';
f = @(len) @() nbt_fir_bandpass(with_zeros(3000, ...
  len, 2), 250, [8 13], 0.25);
expect(w, f(249), false, 'run of 249, limit 250');
expect(w, f(250), true, 'run of 250, limit 250');
g = @(len) @() nbt_amplitude_envelope(with_zeros( ...
  3000, len, 1), 250, [8 13], 0.25);
expect(w, g(250), true, 'envelope, run of 250');
end

% Duration 2 s at 250 Hz: 501 taps > fs, so the limit is
% 501 samples.
function zero_run_long_filter()
w = 'nbt:fir:zeroRun';
f = @(len) @() nbt_fir_bandpass(with_zeros(3000, ...
  len, 1), 250, [8 13], 2);
expect(w, f(500), false, 'run of 500, limit 501');
expect(w, f(501), true, 'run of 501, limit 501');
end

% 0.5 s of zeros at 250 Hz with a 0.25 s filter: shorter
% than 1 s, so no warning.
function zero_run_half_second()
expect('nbt:fir:zeroRun', @() nbt_fir_bandpass( ...
  with_zeros(3000, 125, 2), 250, [8 13], 0.25), ...
  false, '0.5 s of zeros');
end

% 2 s of zeros in channel 2: the warning names the
% channel and the run length in seconds.
function zero_run_names_channel()
w = 'nbt:fir:zeroRun';
[id, msg] = fir_warning(w, @() nbt_fir_bandpass( ...
  with_zeros(3000, 500, 2), 250, [8 13], 0.25));
assert_true(strcmp(id, w), ['2 s of zeros: got "' ...
  id '"']);
assert_true(~isempty(strfind(msg, 'channel 2')), ...
  ['names channel 2: ' msg]);
assert_true(~isempty(strfind(msg, '2 s')), ...
  ['gives 2 s: ' msg]);
assert_true(isempty(strfind(msg, 'flat')), ...
  ['not flat: ' msg]);
end

% Quiet int16 data (sd 0.3 LSB) has many short runs of
% zeros, none near 1 s.
function zero_run_quiet_int16()
x = int16(round(0.3 * noise(5000) / std(noise(5000))));
assert_true(mean(x == 0) > 0.8, 'mostly zeros');
expect('nbt:fir:zeroRun', @() nbt_fir_bandpass(x, ...
  250, [8 13], 0.25), false, 'int16, sd 0.3 LSB');
end

% An all-zero channel is reported as flat.
function zero_run_flat_channel()
w = 'nbt:fir:zeroRun';
x = [noise(3000), zeros(3000, 1)];
[id, msg] = fir_warning(w, @() nbt_fir_bandpass(x, ...
  250, [8 13], 0.25));
assert_true(strcmp(id, w), ['flat: got "' id '"']);
assert_true(~isempty(strfind(msg, 'channel 2')), ...
  ['names channel 2: ' msg]);
assert_true(~isempty(strfind(msg, 'flat')), ...
  ['says flat: ' msg]);
assert_true(isempty(strfind(msg, 'DFA')), ...
  ['no blame when flat: ' msg]);
end

function clean_signal_silent()
x = repmat(noise(3000), 1, 2);
w = {'nbt:fir:shortFilter', 'nbt:fir:shortSignal', ...
  'nbt:fir:zeroRun'};
for k = 1:numel(w)
  expect(w{k}, @() nbt_amplitude_envelope(x, 250, ...
    [8 13], 0.25), false, 'clean signal');
end
end

% Run with all three warnings in the given state, their
% display captured.
function [a, y, b] = run_state(state, x, band, dur)
w = {'nbt:fir:shortFilter', 'nbt:fir:shortSignal', ...
  'nbt:fir:zeroRun'};
s = silence_fir();
for k = 1:numel(w)
  warning(state, w{k});
end
a = [];
y = [];
b = [];
evalc(['[a, y, b] = nbt_amplitude_envelope(x, 250, ' ...
  'band, dur);']);
end

function warnings_leave_output()
x = with_zeros(3000, 300, 1);
cases = {x, [0 4], 0.25; x(1:40), [8 13], 0.2; ...
  x, [8 13], 2};
for k = 1:size(cases, 1)
  [xk, band, dur] = cases{k, :};
  [a1, y1, b1] = run_state('off', xk, band, dur);
  [a2, y2, b2] = run_state('on', xk, band, dur);
  assert_true(isequal(a1, a2) && isequal(y1, y2) && ...
    isequal(b1, b2), sprintf('case %d unchanged', k));
end
end
