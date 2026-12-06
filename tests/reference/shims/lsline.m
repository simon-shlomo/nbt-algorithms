function h = lsline()
% Test shim for the Statistics Toolbox's lsline. In
% nbt_doDFA it draws the fit line of the plot only; the
% exponent is the plain least-squares fit X\Y. The harness
% runs without a plot, so this must never be called.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

error('nbt:tests:lsline', 'lsline called: plot is on');
end
