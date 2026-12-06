function cleanup = silence_fir()
% SILENCE_FIR  Turn the warnings nbt:fir:shortFilter,
% nbt:fir:shortSignal and nbt:fir:zeroRun off until the
% caller's variable holding the result is cleared, then
% restore their states. For tests where they are not the
% subject.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

w = {'nbt:fir:shortFilter', 'nbt:fir:shortSignal', ...
  'nbt:fir:zeroRun'};
old = cell(size(w));
for k = 1:numel(w)
  old{k} = warning('query', w{k});
  warning('off', w{k});
end
cleanup = onCleanup(@() restore(w, old));
end

function restore(w, old)
for k = 1:numel(w)
  warning(old{k}.state, w{k});
end
end
