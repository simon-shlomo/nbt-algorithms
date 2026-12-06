function n = env_ncases()
% ENV_NCASES  The number of cases in the stored filter and
% envelope reference.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

idx = read_kv(fullfile('reference', 'envelope', ...
  'cases.txt'));
n = numel(fieldnames(idx));
end
