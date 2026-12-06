function make_golden()
% Write tests/golden/nbt_doDFA_ac.txt and its sidecar: the
% vendored nbt_doDFA on [signal_a signal_c], fs 100 Hz,
% FitInterval [1 10] s, CalcInterval [0.1 30] s, overlap
% 0.5, res_logbin 10. Run in GNU Octave from tests/:
%   octave-cli --eval "addpath('reference'); make_golden"
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

here = fileparts(mfilename('fullpath'));
tdir = fileparts(here);
fx = fullfile(tdir, 'fixtures');
a = rd(fullfile(fx, 'signal_a.f64'));
c = rd(fullfile(fx, 'signal_c.f64'));
fitr = [1 10];
calcr = [0.1 30];
g = nbt_golden_dfa([a c], 100, fitr, calcr);
out = fullfile(tdir, 'golden', 'nbt_doDFA_ac.txt');
fid = fopen(out, 'w');
put(fid, 'fs', 100);
put(fid, 'fitinterval', fitr);
put(fid, 'calcinterval', calcr);
put(fid, 'windows', g.windows);
put(fid, 'F_a', g.F(:, 1));
put(fid, 'F_c', g.F(:, 2));
put(fid, 'alpha', g.alpha);
fclose(fid);
fid = fopen([out '.meta'], 'w');
fprintf(fid, 'file: nbt_doDFA_ac.txt\n');
fprintf(fid, ['what: nbt_doDFA on [signal_a ' ...
  'signal_c], defaults of the old NBT\n']);
fprintf(fid, ['generator: tests/reference/' ...
  'make_golden.m, nbt_golden_dfa.m, shims/\n']);
fprintf(fid, ['source: NBTpublic 3d5f8eb4b0336926cf2e' ...
  '2bd3b1bc8b3e1a378f98 Biomarkers/nbt_DFA/' ...
  'nbt_doDFA.m\n']);
if exist('OCTAVE_VERSION', 'builtin')
  fprintf(fid, 'tool: GNU Octave %s\n', OCTAVE_VERSION);
else
  fprintf(fid, 'tool: MATLAB %s\n', version);
end
fprintf(fid, 'arch: %s\n', computer);
fprintf(fid, 'date: %s\n', datestr(now, 'yyyy-mm-dd'));
fclose(fid);
end

function x = rd(f)
fid = fopen(f, 'r', 'ieee-le');
x = fread(fid, Inf, 'double');
fclose(fid);
end

function put(fid, name, v)
fprintf(fid, '%s:', name);
fprintf(fid, ' %.17g', v);
fprintf(fid, '\n');
end
