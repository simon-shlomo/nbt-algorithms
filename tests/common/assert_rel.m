function assert_rel(got, want, tol, what)
% Error unless got equals want to a relative tolerance
% tol, elementwise, with the same size.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

if ~isequal(size(got), size(want))
  error('nbt:tests:size', '%s: size %s, want %s', ...
    what, mat2str(size(got)), mat2str(size(want)));
end
d = abs(got - want) ./ max(abs(want), realmin);
if ~all(isfinite(got(:))) || max(d(:)) > tol
  error('nbt:tests:value', '%s: rel diff %g > %g', ...
    what, max(d(:)), tol);
end
end
