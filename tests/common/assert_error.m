function assert_error(f, id)
% Error unless calling f() errors with identifier id.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

try
  f();
catch err
  if ~strcmp(err.identifier, id)
    error('nbt:tests:wrongError', ...
      'want %s, got %s (%s)', id, err.identifier, ...
      err.message);
  end
  return
end
error('nbt:tests:noError', 'want %s, got none', id);
end
