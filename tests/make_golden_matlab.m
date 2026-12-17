function ok = make_golden_matlab(outdir)
% MAKE_GOLDEN_MATLAB  Regenerate the stored references
% with the vendored NBT code in the running MATLAB (or
% Octave) and compare them with the committed files.
%
% ok = make_golden_matlab(outdir) writes into outdir,
% which must lie outside tests/ (the committed references
% are never overwritten):
%   report.txt      one line per quantity: name, max
%                   abs difference, max relative difference
%                   (to the largest reference value), the
%                   tolerance, ok or FAIL
%   provenance.txt  tool and version, toolbox, arch, date,
%                   commit (GITHUB_SHA when set)
%   *.f64           the regenerated values (little-endian
%                   float64; same layout as the committed)
% It errors with nbt:golden:mismatch when a quantity is
% outside its tolerance, nbt:golden:provenance when a
% committed .meta lacks a field, and nbt:golden:toolbox
% when fir1 or hilbert is missing (the vendored filter and
% envelope need the Signal Processing Toolbox).
%
% Regenerated: the DFA golden (nbt_doDFA, windows exact,
% F and alpha 1e-12 relative), every envelope case (taps,
% filtered, envelope; nbt_filter_fir and
% nbt_GetAmplitudeEnvelope, 1e-10), the analytic signals
% (hilbert, 1e-10), the low-pass roundoff taps (1e-10),
% the DC step envelope (1e-10) and fixtures/envelope.f64
% (|hilbert| of bandpassed.f64, 1e-10). The tolerances are
% those of the test suite. Not regenerated: the random
% signals, the crosci and Python DFA expectations and the
% LRTC alphas (NumPy and crosci only).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tdir = fileparts(mfilename('fullpath'));
if nargin < 1
  error('nbt:golden:outdir', 'give an output folder');
end
if ~exist(outdir, 'dir')
  mkdir(outdir);
end
full = canon(outdir);
if strncmp([full filesep], [canon(tdir) filesep], ...
    numel(canon(tdir)) + 1)
  error('nbt:golden:outdir', ...
    'output folder %s is inside tests/', full);
end
if ~exist('fir1') || ~exist('hilbert')
  error('nbt:golden:toolbox', ...
    'fir1 and hilbert are needed');
end
old = path();
cleanup = onCleanup(@() path(old));
addpath(fileparts(tdir));
addpath(fullfile(tdir, 'reference'));
rep = fopen(fullfile(outdir, 'report.txt'), 'w');
fprintf(rep, '%-28s %-12s %-12s %-8s %s\n', 'quantity', ...
  'max abs', 'max rel', 'tol', 'result');
nbad = 0;
names = {};

% DFA golden: the vendored nbt_doDFA through its shims.
fx = fullfile(tdir, 'fixtures');
ev = fullfile(tdir, 'reference', 'envelope');
g = kv(fullfile(tdir, 'golden', 'nbt_doDFA_ac.txt'));
X = [f64(fullfile(fx, 'signal_a.f64')) ...
  f64(fullfile(fx, 'signal_c.f64'))];
r = nbt_golden_dfa(X, g.fs, g.fitinterval, ...
  g.calcinterval);
same = isequal(r.windows(:), g.windows(:));
fprintf(rep, '%-28s %-12s %-12s %-8s %s\n', ...
  'dfa windows', '-', '-', 'exact', okstr(same));
nbad = nbad + ~same;
names{end + 1} = 'dfa windows';
nbad = nbad + cmp(rep, 'dfa F', r.F, ...
  [g.F_a(:) g.F_c(:)], 1e-12);
nbad = nbad + cmp(rep, 'dfa alpha', r.alpha, ...
  g.alpha, 1e-12);
names = [names {'dfa F', 'dfa alpha'}];
put(fullfile(outdir, 'nbt_doDFA_ac.f64'), ...
  [r.windows(:); r.F(:); r.alpha(:)]);

% Filter and envelope cases.
idx = kv(fullfile(ev, 'cases.txt'));
cases = fieldnames(idx);
for k = 1:numel(cases)
  v = idx.(cases{k});
  fs = v(1);
  hp = v(2);
  lp = v(3);
  dur = v(4);
  nch = v(5);
  n = v(6);
  nb = v(7);
  d = f64(fullfile(ev, [cases{k} '.f64']));
  m = n * nch;
  b0 = d(1:nb);
  x = reshape(d(nb + (1:m)), n, nch);
  y0 = reshape(d(nb + m + (1:m)), n, nch);
  a0 = reshape(d(nb + 2 * m + (1:m)), n, nch);
  b = taps(fs, hp, lp, dur);
  [y, a] = envelope(x, fs, hp, lp, dur);
  nbad = nbad + cmp(rep, [cases{k} ' taps'], b(:), ...
    b0, 1e-10);
  nbad = nbad + cmp(rep, [cases{k} ' filtered'], y, ...
    y0, 1e-10);
  nbad = nbad + cmp(rep, [cases{k} ' envelope'], a, ...
    a0, 1e-10);
  names = [names {[cases{k} ' taps'], ...
    [cases{k} ' filtered'], [cases{k} ' envelope']}];
  put(fullfile(outdir, [cases{k} '.f64']), ...
    [b(:); x(:); y(:); a(:)]);
end

% Analytic signals of odd and even length.
for s = {'odd', 'even'}
  d = f64(fullfile(ev, ['analytic_' s{1} '.f64']));
  n = numel(d) / 3;
  h = hilbert(d(1:n));
  nbad = nbad + cmp(rep, ['analytic ' s{1}], ...
    [real(h) imag(h)], ...
    [d(n + 1:2 * n) d(2 * n + 1:end)], 1e-10);
  names{end + 1} = ['analytic ' s{1}];
  put(fullfile(outdir, ['analytic_' s{1} '.f64']), ...
    [d(1:n); real(h); imag(h)]);
end

% Low-pass taps where NBT's order rounds down.
ro = kv(fullfile(ev, 'roundoff.txt'));
b = taps(ro.fs, 0, ro.lp, 0.25);
nbad = nbad + cmp(rep, 'roundoff taps', b(:), ...
  f64(fullfile(ev, 'roundoff.f64')), 1e-10);
names{end + 1} = 'roundoff taps';
put(fullfile(outdir, 'roundoff.f64'), b(:));

% The envelope of a 10 Hz sine with a DC step.
dc = kv(fullfile(ev, 'dcstep.txt'));
d = f64(fullfile(ev, 'dcstep.f64'));
x = d(1:dc.N);
[~, a] = envelope(x, dc.fs, 8, 13, 0.25);
nbad = nbad + cmp(rep, 'dcstep envelope', a, ...
  d(dc.N + 1:end), 1e-10);
names{end + 1} = 'dcstep envelope';
put(fullfile(outdir, 'dcstep.f64'), [x; a]);

% The fixture envelope: |hilbert| of bandpassed.
a = abs(hilbert(f64(fullfile(fx, 'bandpassed.f64'))));
nbad = nbad + cmp(rep, 'fixture envelope', a, ...
  f64(fullfile(fx, 'envelope.f64')), 1e-10);
names{end + 1} = 'fixture envelope';
put(fullfile(outdir, 'envelope.f64'), a);

% Every committed reference names its generator, its
% tools and its date (L09).
miss = provenance(tdir);
for k = 1:numel(miss)
  fprintf(rep, 'provenance missing: %s\n', miss{k});
end
fprintf(rep, '%d quantities, %d outside tolerance\n', ...
  numel(names), nbad);
fclose(rep);
writeprov(fullfile(outdir, 'provenance.txt'));
fprintf('%s', fileread(fullfile(outdir, 'report.txt')));
if ~isempty(miss)
  error('nbt:golden:provenance', ...
    '%d sidecars lack a field', numel(miss));
end
if nbad > 0
  error('nbt:golden:mismatch', ...
    '%d of %d quantities outside tolerance', nbad, ...
    numel(names));
end
ok = true;
end

function b = taps(fs, hp, lp, dur)

% The taps nbt_filter_fir designs.
if hp == 0
  b = fir1(floor((2 / lp) * fs), lp / (fs / 2));
else
  b = fir1(floor(dur * fs), [hp lp] / (fs / 2));
end
end

function [y, a] = envelope(x, fs, hp, lp, dur)
w = warning('off', 'all');
restore = onCleanup(@() warning(w));
info = struct('converted_sample_frequency', fs);
y = [];
a = [];
evalc('y = nbt_filter_fir(x, hp, lp, fs, dur);');
evalc(['a = nbt_GetAmplitudeEnvelope(x, info, ' ...
  'hp, lp, dur);']);
end

function bad = cmp(rep, name, got, want, tol)
dabs = max(abs(got(:) - want(:)));
scale = max(abs(want(:)));
drel = dabs / scale;
ok = isequal(size(got(:)), size(want(:))) && ...
  drel <= tol;
fprintf(rep, '%-28s %-12.3g %-12.3g %-8.0e %s\n', ...
  name, dabs, drel, tol, okstr(ok));
bad = ~ok;
end

function s = okstr(ok)
if ok
  s = 'ok';
else
  s = 'FAIL';
end
end

function miss = provenance(tdir)
miss = {};
dirs = {'golden', 'fixtures', ...
  fullfile('reference', 'envelope')};
for i = 1:numel(dirs)
  m = dir(fullfile(tdir, dirs{i}, '*.meta'));
  for k = 1:numel(m)
    txt = fileread(fullfile(tdir, dirs{i}, m(k).name));
    keys = {'file:', 'generator:', 'date:'};
    for j = 1:numel(keys)
      if isempty(strfind(txt, keys{j}))
        miss{end + 1} = [m(k).name ' ' keys{j}];
      end
    end
    if isempty(strfind(txt, 'tool:')) && ...
        isempty(strfind(txt, 'python:'))
      miss{end + 1} = [m(k).name ' tool or python:'];
    end
  end
end
end

function writeprov(f)
fid = fopen(f, 'w');
fprintf(fid, 'generator: tests/make_golden_matlab.m\n');
if exist('OCTAVE_VERSION', 'builtin')
  fprintf(fid, 'tool: GNU Octave %s\n', OCTAVE_VERSION);
else
  fprintf(fid, 'tool: MATLAB %s\n', version);
  v = ver('signal');
  if ~isempty(v)
    fprintf(fid, 'toolbox: %s %s\n', v(1).Name, ...
      v(1).Version);
  end
end
fprintf(fid, 'arch: %s\n', computer);
fprintf(fid, 'date: %s\n', datestr(now, 'yyyy-mm-dd'));
fprintf(fid, 'commit: %s\n', getenv('GITHUB_SHA'));
fclose(fid);
end

function p = canon(d)
old = pwd();
cd(d);
p = pwd();
cd(old);
end

function x = f64(f)
fid = fopen(f, 'r', 'ieee-le');
if fid < 0
  error('nbt:golden:missing', 'missing %s', f);
end
x = fread(fid, Inf, 'double');
fclose(fid);
end

function put(f, x)
fid = fopen(f, 'w', 'ieee-le');
fwrite(fid, x, 'double');
fclose(fid);
end

function s = kv(f)
fid = fopen(f, 'r');
if fid < 0
  error('nbt:golden:missing', 'missing %s', f);
end
s = struct();
line = fgetl(fid);
while ischar(line)
  k = strfind(line, ':');
  if ~isempty(k)
    key = strtrim(line(1:k(1) - 1));
    s.(key) = sscanf(line(k(1) + 1:end), '%f')';
  end
  line = fgetl(fid);
end
fclose(fid);
end
