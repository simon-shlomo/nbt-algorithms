function assert_true(ok, what)
% Error with the message what unless ok.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

if ~ok
  error('nbt:tests:false', '%s', what);
end
end
