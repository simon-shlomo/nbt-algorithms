function [out, msg, id] = capture_warning(fn)
% CAPTURE_WARNING  Call fn() with warnings on but not
% printed (inside evalc) and return its result and the last
% warning's message and identifier ('' if none). Works in
% MATLAB and in Octave 8, which leaves lastwarn unset for a
% warning that is turned off.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

lastwarn('');
out = [];
evalc('out = fn();');
[msg, id] = lastwarn();
end
