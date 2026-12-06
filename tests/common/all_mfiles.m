function f = all_mfiles(d)
% Every .m file under folder d, in every subfolder
% (private, +package and @class folders included; hidden
% folders such as .git skipped), as a cell of full paths.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

f = {};
e = dir(d);
for k = 1:numel(e)
  n = e(k).name;
  if n(1) == '.'
    continue
  end
  p = fullfile(d, n);
  if e(k).isdir
    f = [f all_mfiles(p)];
  elseif numel(n) > 2 && strcmp(n(end - 1:end), '.m')
    f{end + 1} = p;
  end
end
end
