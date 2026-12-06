function assert_close(got, want, tol, what)
% ASSERT_CLOSE  got equals want to tol relative to the
% largest magnitude of want: max|got - want| <=
% tol * max|want|, sizes equal, got finite. Element-wise
% relative error is meaningless near zero crossings.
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
d = max(abs(got(:) - want(:)));
s = max(abs(want(:)));
if ~all(isfinite(got(:))) || d > tol * s
  error('nbt:tests:value', '%s: diff %g > %g x %g', ...
    what, d, tol, s);
end
end
