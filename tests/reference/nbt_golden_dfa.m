function g = nbt_golden_dfa(X, fs, fitr, calcr)
% Run the vendored nbt_doDFA (NBTpublic 3d5f8eb) on X with
% the shims in shims/, no plot. Returns a struct with
% windows (samples, column), F (windows x channels) and
% alpha (1 x channels).
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

here = fileparts(mfilename('fullpath'));
old = path();
addpath(fullfile(here, 'shims'));
addpath(here);
cleanup = onCleanup(@() path(old));
info = struct('converted_sample_frequency', fs, ...
  'condition', '', 'researcherID', '', ...
  'projectID', '', 'subjectID', '', 'channelID', 0);

% nbt_doDFA prints channel numbers; keep the log quiet.
% The assignment sits inside evalc, because Octave 8 has
% no evalc with several outputs.
obj = [];
evalc(['obj = nbt_doDFA(X, info, fitr, ' ...
  'calcr, 0.5, 0, 1, 10);']);
g.windows = obj.DFA_x(:);
g.F = cell2mat(obj.DFA_y');
g.alpha = obj.MarkerValues(:)';
end
