function cleanup = silence_few_windows()
% SILENCE_FEW_WINDOWS  Turn nbt:dfa:fewWindows off until the
% caller's variable holding the result is cleared (at the
% end of the test function), then restore the warning state.
% For tests where the warning is not the subject.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

w = 'nbt:dfa:fewWindows';
old = warning('query', w);
warning('off', w);
cleanup = onCleanup(@() warning(old.state, w));
end
